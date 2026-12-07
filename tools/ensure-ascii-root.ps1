param(
    [switch]$FromFrontend
)

$ErrorActionPreference = 'Stop'

$currentPath = (Get-Location).Path
$projectRoot = if ($FromFrontend) {
    (Resolve-Path -LiteralPath (Join-Path $currentPath '..')).Path
} else {
    $currentPath
}
$projectRoot = $projectRoot.TrimEnd('\')

# Return directly if the project path already uses ASCII characters only.
if ($projectRoot -notmatch '[^\x00-\x7F]') {
    Write-Output $projectRoot
    exit 0
}

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class SmartCookDosDevice {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern uint QueryDosDeviceW(string lpDeviceName, StringBuilder lpTargetPath, uint ucchMax);
}
"@

function Get-DosDeviceTarget([string]$driveColon) {
    $sb = New-Object System.Text.StringBuilder 2048
    $len = [SmartCookDosDevice]::QueryDosDeviceW($driveColon, $sb, $sb.Capacity)
    if ($len -gt 0) {
        return $sb.ToString()
    }
    return $null
}

$expectedTarget = "\??\$projectRoot"
$candidateLetters = @('S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', 'R', 'Q', 'P', 'N', 'M')

# Reuse an existing subst drive already pointing to this exact project directory.
foreach ($letter in [char[]]([char]'A'..[char]'Z')) {
    $drive = "${letter}:"
    $target = Get-DosDeviceTarget $drive
    if ($target -and $target.TrimEnd('\').Equals($expectedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-Output $drive
        exit 0
    }
}

$usedDrives = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
    [void]$usedDrives.Add($d.Name.Substring(0, 2))
}

foreach ($letter in $candidateLetters) {
    $drive = "${letter}:"
    if ($usedDrives.Contains($drive)) { continue }
    if (Get-DosDeviceTarget $drive) { continue }

    & subst.exe $drive $projectRoot | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $verified = Get-DosDeviceTarget $drive
        if ($verified -and $verified.TrimEnd('\').Equals($expectedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            Write-Output $drive
            exit 0
        }
    }
}

throw "Khong the tao o dia ao ASCII cho duong dan: $projectRoot"
