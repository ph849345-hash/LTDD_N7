<#
.SYNOPSIS
  Dong bo anh mon an tu Serper.dev Google Images API ve backend/uploads/recipes va cap nhat cong_thuc.anh_url.
  Moi mon chi goi Serper 1 lan roi luu cache dung mai (0 token Gemini).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\tools\refresh-recipe-images.ps1 -DryRun
  powershell -ExecutionPolicy Bypass -File .\tools\refresh-recipe-images.ps1 -Mode broken
  powershell -ExecutionPolicy Bypass -File .\tools\refresh-recipe-images.ps1 -Mode all
  powershell -ExecutionPolicy Bypass -File .\tools\refresh-recipe-images.ps1 -Only "Che chuoi" -Force -CandidateIndex 1
#>
[CmdletBinding()]
param(
    [ValidateSet('broken', 'non-real', 'all')]
    [string]$Mode = 'broken',
    [string]$Only = '',
    [int]$CandidateIndex = 0,
    [switch]$Force,
    [switch]$DryRun,
    [int]$DelayMs = 250
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repoRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $repoRoot 'backend\.env'
$uploadDir = Join-Path $repoRoot 'backend\uploads\recipes'

if (-not (Test-Path $envFile)) {
    Write-Error "Khong tim thay file $envFile"
    exit 1
}

function Read-DotEnv {
    param([string]$Path)
    $map = @{}
    foreach ($raw in [System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8)) {
        $line = $raw.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#')) { continue }
        $eq = $line.IndexOf('=')
        if ($eq -le 0) { continue }
        $k = $line.Substring(0, $eq).Trim()
        $v = $line.Substring($eq + 1).Trim()
        $map[$k] = $v
    }
    return $map
}

function Strip-Accents {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $norm = $Text.Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $norm.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        if ($cat -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$sb.Append($ch)
        }
    }
    return $sb.ToString().Replace([char]0x0111, 'd').Replace([char]0x0110, 'D')
}

function Get-DishSlug {
    param([string]$Name)
    $ascii = (Strip-Accents ($Name.Trim())).ToLowerInvariant()
    $base = [regex]::Replace($ascii, '[^a-z0-9]+', '-').Trim('-')
    if ([string]::IsNullOrEmpty($base)) { $base = 'mon' }
    if ($base.Length -gt 60) { $base = $base.Substring(0, 60).TrimEnd('-') }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($ascii))
        $hash = ([System.BitConverter]::ToString($bytes[0..3])).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
    return "$base-$hash"
}

function Build-SqlConnectionString {
    param([hashtable]$EnvMap)
    $jdbc = $EnvMap['DB_URL']
    if ([string]::IsNullOrWhiteSpace($jdbc)) {
        $jdbc = 'jdbc:sqlserver://localhost:1433;databaseName=SmartCook;encrypt=true;trustServerCertificate=true'
    }
    $clean = $jdbc -replace '^jdbc:sqlserver://', ''
    $parts = $clean -split ';'
    $server = $parts[0] -replace ':', ','
    $db = 'SmartCook'
    $encrypt = 'True'
    $trust = 'True'
    foreach ($p in $parts[1..($parts.Length - 1)]) {
        if ($p -match '^databaseName=(.+)$') { $db = $Matches[1] }
        elseif ($p -match '^encrypt=(.+)$') { $encrypt = $Matches[1] }
        elseif ($p -match '^trustServerCertificate=(.+)$') { $trust = $Matches[1] }
    }
    $builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
    $builder['Data Source'] = $server
    $builder['Initial Catalog'] = $db
    $builder['User ID'] = $EnvMap['DB_USER']
    $builder['Password'] = $EnvMap['DB_PASSWORD']
    $builder['Encrypt'] = ($encrypt -ieq 'true')
    $builder['TrustServerCertificate'] = ($trust -ieq 'true')
    $builder['Connect Timeout'] = 15
    return $builder.ConnectionString
}

function Test-PublicHttpUrl {
    param([string]$Url)
    try {
        $uri = [System.Uri]$Url
        if ($uri.Scheme -ne 'http' -and $uri.Scheme -ne 'https') { return $false }
        $hostLower = $uri.Host.ToLowerInvariant()
        if ($hostLower -eq 'localhost' -or $hostLower.EndsWith('.local')) { return $false }
        $addrs = [System.Net.Dns]::GetHostAddresses($uri.Host)
        if ($addrs.Length -eq 0) { return $false }
        foreach ($a in $addrs) {
            if ([System.Net.IPAddress]::IsLoopback($a) -or $a.IsIPv6LinkLocal -or $a.IsIPv6SiteLocal -or $a.IsIPv6Multicast) { return $false }
            if ($a.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
                $b = $a.GetAddressBytes()
                if ($b[0] -eq 0 -or $b[0] -eq 10 -or $b[0] -eq 127) { return $false }
                if ($b[0] -eq 169 -and $b[1] -eq 254) { return $false }
                if ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) { return $false }
                if ($b[0] -eq 192 -and $b[1] -eq 168) { return $false }
                if ($b[0] -ge 224) { return $false }
            }
        }
        return $true
    } catch {
        return $false
    }
}

function Get-ImageExtension {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -lt 12) { return $null }
    if ($Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xD8 -and $Bytes[2] -eq 0xFF) { return '.jpg' }
    if ($Bytes[0] -eq 0x89 -and $Bytes[1] -eq 0x50 -and $Bytes[2] -eq 0x4E -and $Bytes[3] -eq 0x47) { return '.png' }
    if ($Bytes[0] -eq 0x52 -and $Bytes[1] -eq 0x49 -and $Bytes[2] -eq 0x46 -and $Bytes[3] -eq 0x46 `
        -and $Bytes[8] -eq 0x57 -and $Bytes[9] -eq 0x45 -and $Bytes[10] -eq 0x42 -and $Bytes[11] -eq 0x50) { return '.webp' }
    return $null
}

$blockedDomains = @(
    'shutterstock.com', 'gettyimages.com', 'alamy.com', 'istockphoto.com',
    'dreamstime.com', '123rf.com', 'depositphotos.com', 'vecteezy.com',
    'tiktok.com', 'facebook.com', 'instagram.com', 'fbcdn.net', 'fbsbx.com',
    'youtube.com', 'youtu.be', 'shopee.vn', 'susercontent.com', 'lazada.vn',
    'tiki.vn', 'sendo.vn'
)
$badTitles = @(
    'logo', 'banner', 'menu', 'vector', 'icon', 'clipart', 'cartoon',
    'drawing', 'sticker', 'infographic', 'bang gia', 'tuyen dung',
    'khai truong', 'dia chi', 'ban do', 'voucher', 'giam gia',
    'freeship', 'meme', 'avatar', 'hinh nen'
)

function Find-CachedFile {
    param([string]$Slug)
    if (-not (Test-Path $uploadDir)) { return $null }
    $found = @(Get-ChildItem -Path $uploadDir -File | Where-Object {
        $n = $_.Name.ToLowerInvariant()
        ($n -like "dish-$Slug.*" -or $n -like "dish-$Slug-*.*") `
            -and ($n.EndsWith('.jpg') -or $n.EndsWith('.webp') -or $n.EndsWith('.png')) `
            -and $_.Length -ge 2048
    } | Sort-Object Name -Descending)
    if ($found.Count -gt 0) { return $found[0].Name }
    return $null
}

function Download-ValidatedImage {
    param([string]$Url, [int]$MinBytes)
    if (-not (Test-PublicHttpUrl $Url)) { return $null }
    $current = [System.Uri]$Url
    for ($hop = 0; $hop -le 2; $hop++) {
        $req = [System.Net.HttpWebRequest]::Create($current)
        $req.Method = 'GET'
        $req.Timeout = 5000
        $req.ReadWriteTimeout = 5000
        $req.AllowAutoRedirect = $false
        $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36'
        $req.Accept = 'image/jpeg,image/png,image/webp,image/*;q=0.8'
        $req.Referer = "$($current.Scheme)://$($current.Host)/"
        $resp = $null
        try {
            $resp = [System.Net.HttpWebResponse]$req.GetResponse()
        } catch [System.Net.WebException] {
            return $null
        }
        try {
            $code = [int]$resp.StatusCode
            if ($code -ge 300 -and $code -lt 400) {
                $loc = $resp.Headers['Location']
                if ([string]::IsNullOrWhiteSpace($loc) -or $hop -eq 2) { return $null }
                $next = New-Object System.Uri($current, $loc.Trim())
                if (-not (Test-PublicHttpUrl $next.AbsoluteUri)) { return $null }
                $current = $next
                continue
            }
            if ($code -lt 200 -or $code -ge 300) { return $null }
            $ct = ($resp.ContentType + '').ToLowerInvariant()
            if ($ct.Contains('text/html') -or $ct.Contains('svg') -or $ct.Contains('gif')) { return $null }
            $stream = $resp.GetResponseStream()
            $ms = New-Object System.IO.MemoryStream
            try {
                $buf = New-Object byte[] 8192
                $total = 0
                while (($read = $stream.Read($buf, 0, $buf.Length)) -gt 0) {
                    $total += $read
                    if ($total -gt 6291456) { return $null }
                    $ms.Write($buf, 0, $read)
                }
                $bytes = $ms.ToArray()
                if ($bytes.Length -lt $MinBytes) { return $null }
                $ext = Get-ImageExtension $bytes
                if (-not $ext) { return $null }
                return @{ Bytes = $bytes; Ext = $ext }
            } finally {
                $ms.Dispose()
                $stream.Dispose()
            }
        } finally {
            $resp.Dispose()
        }
    }
    return $null
}

$envMap = Read-DotEnv $envFile
$serperKey = if ($envMap.ContainsKey('SERPER_API_KEY')) { $envMap['SERPER_API_KEY'] } else { '' }
$serperUrl = if ($envMap.ContainsKey('SERPER_IMAGES_URL') -and $envMap['SERPER_IMAGES_URL']) { $envMap['SERPER_IMAGES_URL'] } else { 'https://google.serper.dev/images' }

if (-not $DryRun -and [string]::IsNullOrWhiteSpace($serperKey)) {
    Write-Host "[THIEU KEY] Chua co SERPER_API_KEY trong backend\.env (dong 50)." -ForegroundColor Yellow
    Write-Host "Hay dang ky mien phi tai https://serper.dev (2.500 luot), dan key vao backend\.env roi chay lai script."
    exit 2
}

$connStr = Build-SqlConnectionString $envMap
$conn = New-Object System.Data.SqlClient.SqlConnection($connStr)
$conn.Open()

$recipes = New-Object System.Collections.Generic.List[object]
try {
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = 'SELECT id, ten_mon, danh_muc, anh_url FROM cong_thuc ORDER BY ngay_tao ASC'
    $reader = $cmd.ExecuteReader()
    while ($reader.Read()) {
        $recipes.Add([pscustomobject]@{
            Id       = $reader.GetGuid(0).ToString()
            Name     = $reader.GetString(1)
            Category = if ($reader.IsDBNull(2)) { '' } else { $reader.GetString(2) }
            ImageUrl = if ($reader.IsDBNull(3)) { '' } else { $reader.GetString(3).Trim() }
        })
    }
    $reader.Close()

    $urlCounts = @{}
    foreach ($r in $recipes) {
        if (-not [string]::IsNullOrWhiteSpace($r.ImageUrl)) {
            $k = $r.ImageUrl.ToLowerInvariant()
            if ($urlCounts.ContainsKey($k)) { $urlCounts[$k]++ } else { $urlCounts[$k] = 1 }
        }
    }

    $onlyNorm = (Strip-Accents $Only.Trim()).ToLowerInvariant()
    $targets = New-Object System.Collections.Generic.List[object]
    foreach ($r in $recipes) {
        if (-not [string]::IsNullOrEmpty($onlyNorm)) {
            $nameNorm = (Strip-Accents $r.Name).ToLowerInvariant()
            if (-not $nameNorm.Contains($onlyNorm)) { continue }
            $targets.Add($r)
            continue
        }
        $u = $r.ImageUrl
        $uLower = $u.ToLowerInvariant()
        $isEmptyOrHero = [string]::IsNullOrWhiteSpace($u) -or $uLower -eq 'assets/images/food_hero.png' -or $uLower -eq 'assets/images/banners/home_hero.png'
        $isDup = (-not [string]::IsNullOrWhiteSpace($u)) -and ($urlCounts[$uLower] -gt 1)
        $isRealLocal = $uLower -like 'assets/images/recipes/real_*'
        $isSyncedDish = $uLower -like '/api/recipes/images/dish-*'

        switch ($Mode) {
            'broken' {
                if ($isEmptyOrHero -or $isDup -or ($Force -and -not $isSyncedDish)) { $targets.Add($r) }
            }
            'non-real' {
                if (($isEmptyOrHero -or $isDup -or -not $isRealLocal) -and ($Force -or -not $isSyncedDish)) { $targets.Add($r) }
            }
            'all' {
                if ($Force -or -not $isSyncedDish) { $targets.Add($r) }
            }
        }
    }

    Write-Host "Tong so mon trong DB: $($recipes.Count) | Mode: $Mode | Can xu ly: $($targets.Count)"
    if ($DryRun) {
        $i = 0
        $needApi = 0
        foreach ($t in $targets) {
            $i++
            $slug = Get-DishSlug $t.Name
            $cached = if (-not $Force) { Find-CachedFile $slug } else { $null }
            $tag = if ($cached) { "[CACHE: $cached]" } else { $needApi++; "[SERPER]" }
            Write-Host ("{0,2}. {1} {2} (hien tai: {3})" -f $i, $tag, $t.Name, $(if ($t.ImageUrl) { $t.ImageUrl } else { '<null>' }))
        }
        Write-Host "DryRun xong: du kien ton $needApi luot Serper (0 luot da dung, 0 dong DB bi sua)."
        exit 0
    }

    if (-not (Test-Path $uploadDir)) {
        New-Item -ItemType Directory -Path $uploadDir -Force | Out-Null
    }

    $updated = 0
    $fromCache = 0
    $failed = 0
    $queriesUsed = 0
    $idx = 0

    foreach ($t in $targets) {
        $idx++
        $slug = Get-DishSlug $t.Name
        if (-not $Force) {
            $cachedName = Find-CachedFile $slug
            if ($cachedName) {
                $newUrl = "/api/recipes/images/$cachedName"
                if ($t.ImageUrl -ne $newUrl) {
                    $up = $conn.CreateCommand()
                    $up.CommandText = 'UPDATE cong_thuc SET anh_url = @url WHERE id = @id'
                    [void]$up.Parameters.AddWithValue('@url', $newUrl)
                    [void]$up.Parameters.AddWithValue('@id', [guid]$t.Id)
                    [void]$up.ExecuteNonQuery()
                }
                $fromCache++
                Write-Host ("[{0}/{1}] CACHE  {2} -> {3}" -f $idx, $targets.Count, $t.Name, $cachedName)
                continue
            }
        }

        $qText = $t.Name.Trim()
        if (-not (Strip-Accents $qText).ToLowerInvariant().Contains('mon an')) {
            $qText = "$($t.Name.Trim()) m" + [char]0x00F3 + "n " + [char]0x0103 + "n"
        }
        $bodyObj = @{ q = $qText; gl = 'vn'; hl = 'vi'; num = 10 }
        $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes(($bodyObj | ConvertTo-Json -Compress))

        $serperResp = $null
        try {
            $queriesUsed++
            $sReq = [System.Net.HttpWebRequest]::Create($serperUrl)
            $sReq.Method = 'POST'
            $sReq.Timeout = 8000
            $sReq.ContentType = 'application/json; charset=utf-8'
            $sReq.Headers['X-API-KEY'] = $serperKey
            $sReq.ContentLength = $bodyBytes.Length
            $rs = $sReq.GetRequestStream()
            $rs.Write($bodyBytes, 0, $bodyBytes.Length)
            $rs.Dispose()
            $sResp = [System.Net.HttpWebResponse]$sReq.GetResponse()
            try {
                $sr = New-Object System.IO.StreamReader($sResp.GetResponseStream(), [System.Text.Encoding]::UTF8)
                $rawJson = $sr.ReadToEnd()
                $sr.Dispose()
                $serperResp = $rawJson | ConvertFrom-Json
            } finally {
                $sResp.Dispose()
            }
        } catch [System.Net.WebException] {
            $status = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
            Write-Host ("[{0}/{1}] FAIL   {2} (Serper HTTP {3})" -f $idx, $targets.Count, $t.Name, $status) -ForegroundColor Red
            $failed++
            if ($status -eq 401 -or $status -eq 403) {
                Write-Host "Dung som vi SERPER_API_KEY khong hop le (HTTP $status)." -ForegroundColor Red
                break
            }
            continue
        }

        $fullList = New-Object System.Collections.Generic.List[string]
        $thumbList = New-Object System.Collections.Generic.List[string]
        if ($serperResp -and $serperResp.images) {
            foreach ($item in $serperResp.images) {
                $iu = if ($item.imageUrl) { $item.imageUrl.ToString().Trim() } else { '' }
                $tu = if ($item.thumbnailUrl) { $item.thumbnailUrl.ToString().Trim() } else { '' }
                $dom = if ($item.domain) { $item.domain.ToString().Trim().ToLowerInvariant() } else { '' }
                $iuLow = $iu.ToLowerInvariant()
                if ($iuLow.EndsWith('.svg') -or $iuLow.Contains('.svg?') -or $iuLow.EndsWith('.gif') -or $iuLow.Contains('.gif?')) { continue }
                $skip = $false
                foreach ($bd in $blockedDomains) {
                    if ($dom.Contains($bd) -or $iuLow.Contains($bd)) { $skip = $true; break }
                }
                if ($skip) { continue }
                $rawTitle = if ($item.title) { $item.title.ToString() } else { '' }
                $titleNorm = (Strip-Accents $rawTitle).ToLowerInvariant()
                foreach ($bt in $badTitles) {
                    if ($titleNorm.Contains($bt)) { $skip = $true; break }
                }
                if ($skip) { continue }
                $w = if ($item.imageWidth) { [int]$item.imageWidth } else { 0 }
                $h = if ($item.imageHeight) { [int]$item.imageHeight } else { 0 }
                if ($w -gt 0 -and $h -gt 0) {
                    if ($w -lt 260 -or $h -lt 180) { continue }
                    $ratio = [double]$w / [double]$h
                    if ($ratio -gt 2.8 -or $ratio -lt 0.42) { continue }
                }
                if ($iu) { $fullList.Add($iu) }
                if ($tu) { $thumbList.Add($tu) }
            }
        }

        $dl = $null
        $startAt = [Math]::Max(0, [Math]::Min($CandidateIndex, [Math]::Max(0, $fullList.Count - 1)))
        for ($c = $startAt; $c -lt $fullList.Count; $c++) {
            $dl = Download-ValidatedImage -Url $fullList[$c] -MinBytes 4096
            if ($dl) { break }
        }
        if (-not $dl -and $startAt -gt 0) {
            for ($c = 0; $c -lt $startAt; $c++) {
                $dl = Download-ValidatedImage -Url $fullList[$c] -MinBytes 4096
                if ($dl) { break }
            }
        }
        if (-not $dl) {
            $tStart = [Math]::Max(0, [Math]::Min($CandidateIndex, [Math]::Max(0, $thumbList.Count - 1)))
            for ($c = $tStart; $c -lt [Math]::Min($thumbList.Count, $tStart + 2); $c++) {
                $dl = Download-ValidatedImage -Url $thumbList[$c] -MinBytes 2048
                if ($dl) { break }
            }
        }

        if (-not $dl) {
            Write-Host ("[{0}/{1}] FAIL   {2} (khong tai duoc anh hop le)" -f $idx, $targets.Count, $t.Name) -ForegroundColor Yellow
            $failed++
            continue
        }

        $ts = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        $fileName = if ($Force) { "dish-$slug-$ts$($dl.Ext)" } else { "dish-$slug$($dl.Ext)" }
        $destPath = Join-Path $uploadDir $fileName
        [System.IO.File]::WriteAllBytes($destPath, $dl.Bytes)
        if ($Force) {
            Get-ChildItem -Path $uploadDir -File | Where-Object {
                $_.Name -ne $fileName -and ($_.Name -like "dish-$slug.*" -or $_.Name -like "dish-$slug-*.*")
            } | Remove-Item -Force -ErrorAction SilentlyContinue
        }

        $newUrl = "/api/recipes/images/$fileName"
        $up = $conn.CreateCommand()
        $up.CommandText = 'UPDATE cong_thuc SET anh_url = @url WHERE id = @id'
        [void]$up.Parameters.AddWithValue('@url', $newUrl)
        [void]$up.Parameters.AddWithValue('@id', [guid]$t.Id)
        [void]$up.ExecuteNonQuery()

        $updated++
        Write-Host ("[{0}/{1}] OK     {2} -> {3} ({4} KB)" -f $idx, $targets.Count, $t.Name, $fileName, [Math]::Round($dl.Bytes.Length / 1024.0, 1))
        if ($DelayMs -gt 0 -and $idx -lt $targets.Count) { Start-Sleep -Milliseconds $DelayMs }
    }

    Write-Host ""
    Write-Host "=== TONG KET ==="
    Write-Host "Updated: $updated | ReusedCache: $fromCache | Failed: $failed | SerperQueriesUsed: $queriesUsed"
} finally {
    $conn.Close()
    $conn.Dispose()
}
