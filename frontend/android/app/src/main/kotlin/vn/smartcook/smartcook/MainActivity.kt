package vn.smartcook.smartcook

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val voiceChannelName = "vn.smartcook/voice"
    private val kitchenChannelName = "vn.smartcook/kitchen"
    private val speechRequestCode = 9042
    private val micPermissionRequestCode = 9043
    private val notifPermissionRequestCode = 9044
    private val handsFreeMicRequestCode = 9045
    private val cameraPermissionRequestCode = 9046
    private val barcodeScanRequestCode = 9047
    private val capturePhotoRequestCode = 9048
    private val channelTimers = "smartcook_timers"
    private val channelReminders = "smartcook_reminders"
    private val backgroundJobId = 7102

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var viTtsReady = false
    @Volatile
    private var ttsSpeaking = false

    private var voiceChannel: MethodChannel? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var handsFreeActive = false
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingSpeechResult: MethodChannel.Result? = null
    private var pendingSpeechPrompt: String? = null
    private var pendingHandsFreeResult: MethodChannel.Result? = null
    private var pendingNotifResult: MethodChannel.Result? = null
    private var pendingBarcodeResult: MethodChannel.Result? = null
    private var pendingBarcodeIncludeImage: Boolean = false
    private var pendingPhotoResult: MethodChannel.Result? = null
    private var pendingPhotoMaxWidth: Int = 1920
    private var pendingPhotoQuality: Int = 90

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ensureNotificationChannels()
        tts = TextToSpeech(this, this).apply {
            setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {
                    ttsSpeaking = true
                    mainHandler.post {
                        if (handsFreeActive) {
                            try {
                                speechRecognizer?.stopListening()
                            } catch (_: Exception) {
                            }
                        }
                    }
                }

                override fun onDone(utteranceId: String?) {
                    ttsSpeaking = false
                    mainHandler.postDelayed({
                        if (handsFreeActive) {
                            startRecognizerCycle()
                        }
                    }, 350)
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    ttsSpeaking = false
                    mainHandler.postDelayed({
                        if (handsFreeActive) {
                            startRecognizerCycle()
                        }
                    }, 350)
                }
            })
        }
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            val res = tts?.setLanguage(Locale.forLanguageTag("vi-VN"))
            viTtsReady = res != TextToSpeech.LANG_MISSING_DATA && res != TextToSpeech.LANG_NOT_SUPPORTED
            ttsReady = viTtsReady
            if (!viTtsReady) {
                tts?.setLanguage(Locale.getDefault())
                ttsReady = true
            }
        }
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val timerChannel = NotificationChannel(
                channelTimers,
                "Hẹn giờ nấu ăn SmartCook",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Cảnh báo chuông & rung khi món ăn hoàn tất hẹn giờ"
                enableVibration(true)
            }
            val reminderChannel = NotificationChannel(
                channelReminders,
                "Nhắc tủ lạnh & Thực đơn",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Cảnh báo thực phẩm sắp hết hạn, giờ nấu ăn & chuỗi điểm danh"
            }
            mgr.createNotificationChannel(timerChannel)
            mgr.createNotificationChannel(reminderChannel)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voiceChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, voiceChannelName)
        voiceChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> {
                    val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                    val sttAvailable = intent.resolveActivity(packageManager) != null ||
                        SpeechRecognizer.isRecognitionAvailable(this)
                    result.success(
                        mapOf(
                            "stt" to sttAvailable,
                            "tts" to (tts != null)
                        )
                    )
                }
                "getDiagnostics" -> {
                    val sttAvailable = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                        .resolveActivity(packageManager) != null ||
                        SpeechRecognizer.isRecognitionAvailable(this)
                    val micGranted = ContextCompat.checkSelfPermission(
                        this, Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED
                    val guide = when {
                        !micGranted -> "Chưa cấp quyền Micro. Chạm lại để cấp quyền thu âm cho SmartCook."
                        !sttAvailable -> "Thiết bị chưa bật Google Speech Services để nhận giọng nói tiếng Việt."
                        !viTtsReady -> "TTS đang dùng giọng mặc định hệ thống (chưa có gói tiếng Việt offline)."
                        else -> "Micro & giọng nói tiếng Việt đã sẵn sàng (hỗ trợ Rảnh tay liên tục)."
                    }
                    result.success(
                        mapOf(
                            "stt" to sttAvailable,
                            "tts" to ttsReady,
                            "viTtsReady" to viTtsReady,
                            "micGranted" to micGranted,
                            "handsFree" to SpeechRecognizer.isRecognitionAvailable(this),
                            "guide" to guide
                        )
                    )
                }
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    if (text.isNotEmpty() && tts != null) {
                        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "smartcook_tts")
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                "stopSpeaking" -> {
                    tts?.stop()
                    ttsSpeaking = false
                    result.success(true)
                }
                "listenOnce" -> {
                    if (pendingSpeechResult != null) {
                        result.error("BUSY", "Đang nghe giọng nói, vui lòng đợi một chút.", null)
                        return@setMethodCallHandler
                    }
                    val prompt = call.argument<String>("prompt")
                        ?: "Nói yêu cầu của bạn với SmartCook AI..."
                    val micGranted = ContextCompat.checkSelfPermission(
                        this, Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!micGranted) {
                        pendingSpeechResult = result
                        pendingSpeechPrompt = prompt
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            micPermissionRequestCode
                        )
                        return@setMethodCallHandler
                    }
                    launchRecognizer(prompt, result)
                }
                "startHandsFree" -> {
                    if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                        result.error(
                            "STT_UNAVAILABLE",
                            "Thiết bị chưa bật Google Speech Recognition cho chế độ rảnh tay.",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    val micGranted = ContextCompat.checkSelfPermission(
                        this, Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!micGranted) {
                        pendingHandsFreeResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            handsFreeMicRequestCode
                        )
                        return@setMethodCallHandler
                    }
                    beginHandsFreeInternal()
                    result.success(true)
                }
                "stopHandsFree" -> {
                    stopHandsFreeInternal()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kitchenChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    "showTimerDoneAlert" -> {
                        val title = call.argument<String>("title") ?: "Hết giờ nấu!"
                        val body = call.argument<String>("body") ?: "Kiểm tra món ăn trên bếp ngay nhé."
                        triggerAlarmFeedback()
                        postSystemNotification(9100 + ((System.currentTimeMillis() % 800).toInt()), title, body, channelTimers)
                        result.success(true)
                    }
                    "showLocalNotification" -> {
                        val id = call.argument<Int>("id") ?: 8001
                        val title = call.argument<String>("title") ?: "SmartCook nhắc bạn"
                        val body = call.argument<String>("body") ?: ""
                        val isTimer = call.argument<Boolean>("isTimer") == true
                        val ok = postSystemNotification(
                            id,
                            title,
                            body,
                            if (isTimer) channelTimers else channelReminders
                        )
                        result.success(ok)
                    }
                    "ensureNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        val granted = ContextCompat.checkSelfPermission(
                            this, Manifest.permission.POST_NOTIFICATIONS
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success(true)
                        } else {
                            pendingNotifResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                notifPermissionRequestCode
                            )
                        }
                    }
                    "scheduleBackgroundSync" -> {
                        val intervalMin = call.argument<Int>("intervalMinutes") ?: 360
                        val ok = scheduleBackgroundDigestJob(intervalMin)
                        result.success(ok)
                    }
                    "scheduleReminderAfter" -> {
                        val id = call.argument<Int>("id") ?: 9301
                        val delaySec = call.argument<Int>("delaySeconds") ?: 60
                        val title = call.argument<String>("title") ?: "SmartCook nhắc bạn"
                        val body = call.argument<String>("body") ?: "Kiểm tra món ăn hoặc nguyên liệu ngay nhé!"
                        val ok = scheduleDelayedReminderAlarm(id, delaySec, title, body)
                        result.success(ok)
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val subject = call.argument<String>("subject") ?: "SmartCook"
                        if (text.isBlank()) {
                            result.success(false)
                        } else {
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(sendIntent, subject))
                            result.success(true)
                        }
                    }
                    "scanLiveBarcode", "scanLiveBarcodeCapture" -> {
                        if (pendingBarcodeResult != null || pendingPhotoResult != null) {
                            result.error("BUSY", "Đang mở camera quét mã vạch.", null)
                            return@setMethodCallHandler
                        }
                        pendingBarcodeIncludeImage = (call.method == "scanLiveBarcodeCapture")
                        val camGranted = ContextCompat.checkSelfPermission(
                            this, Manifest.permission.CAMERA
                        ) == PackageManager.PERMISSION_GRANTED
                        if (camGranted) {
                            pendingBarcodeResult = result
                            launchLiveBarcodeScanner()
                        } else {
                            pendingBarcodeResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                cameraPermissionRequestCode
                            )
                        }
                    }
                    "captureCameraPhoto" -> {
                        if (pendingPhotoResult != null || pendingBarcodeResult != null) {
                            result.error("BUSY", "Camera đang được mở.", null)
                            return@setMethodCallHandler
                        }
                        pendingPhotoMaxWidth = call.argument<Int>("maxWidth") ?: 1920
                        pendingPhotoQuality = call.argument<Int>("imageQuality") ?: 90
                        val camGranted = ContextCompat.checkSelfPermission(
                            this, Manifest.permission.CAMERA
                        ) == PackageManager.PERMISSION_GRANTED
                        if (camGranted) {
                            pendingPhotoResult = result
                            launchSmartCookCamera()
                        } else {
                            pendingPhotoResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                cameraPermissionRequestCode
                            )
                        }
                    }
                    "updateHomeWidget" -> {
                        val headline = call.argument<String>("mealHeadline") ?: "Mở SmartCook xem thực đơn hôm nay"
                        val subline = call.argument<String>("mealSubline") ?: "Sáng • Trưa • Tối cá nhân hóa"
                        val expiringCount = call.argument<Int>("expiringCount") ?: 0
                        val expiringPreview = call.argument<String>("expiringPreview") ?: "Chưa có thực phẩm nào sắp hết hạn"
                        val shoppingPending = call.argument<Int>("shoppingPendingCount") ?: 0
                        SmartCookHomeWidgetProvider.saveSnapshot(
                            this,
                            headline,
                            subline,
                            expiringCount,
                            expiringPreview,
                            shoppingPending
                        )
                        result.success(true)
                    }
                    "shareImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "smartcook_export.png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            try {
                                val outFile = File(cacheDir, fileName)
                                outFile.writeBytes(bytes)
                                val uri = FileProvider.getUriForFile(
                                    this,
                                    "${packageName}.fileprovider",
                                    outFile
                                )
                                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = "image/png"
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    if (caption.isNotBlank()) {
                                        putExtra(Intent.EXTRA_TEXT, caption)
                                    }
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                startActivity(Intent.createChooser(sendIntent, "Chia sẻ từ SmartCook"))
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchLiveBarcodeScanner() {
        try {
            val intent = Intent(this, LiveBarcodeScannerActivity::class.java)
            startActivityForResult(intent, barcodeScanRequestCode)
        } catch (e: Exception) {
            val pending = pendingBarcodeResult
            pendingBarcodeResult = null
            pending?.error("SCANNER_FAILED", e.message, null)
        }
    }

    private fun launchSmartCookCamera() {
        try {
            val intent = Intent(this, SmartCookCameraActivity::class.java).apply {
                putExtra("maxWidth", pendingPhotoMaxWidth)
                putExtra("imageQuality", pendingPhotoQuality)
            }
            startActivityForResult(intent, capturePhotoRequestCode)
        } catch (e: Exception) {
            val pending = pendingPhotoResult
            pendingPhotoResult = null
            pending?.error("CAMERA_UNAVAILABLE", e.message, null)
        }
    }

    private fun scheduleBackgroundDigestJob(intervalMinutes: Int): Boolean {
        return try {
            val js = getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler ?: return false
            val intervalMs = (intervalMinutes.coerceAtLeast(30) * 60_000L)
            val info = JobInfo.Builder(
                backgroundJobId,
                ComponentName(this, SmartCookBackgroundJobService::class.java)
            )
                .setPeriodic(intervalMs)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_NONE)
                .build()
            js.schedule(info) == JobScheduler.RESULT_SUCCESS
        } catch (_: Exception) {
            false
        }
    }

    private fun scheduleDelayedReminderAlarm(id: Int, delaySeconds: Int, title: String, body: String): Boolean {
        return try {
            val mgr = getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
            val intent = Intent(this, SmartCookReminderReceiver::class.java).apply {
                putExtra("id", id)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("channelId", channelReminders)
            }
            val pi = PendingIntent.getBroadcast(
                this,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = System.currentTimeMillis() + (delaySeconds.coerceAtLeast(5) * 1000L)
            mgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun beginHandsFreeInternal() {
        runOnUiThread {
            if (handsFreeActive) return@runOnUiThread
            handsFreeActive = true
            ensureSpeechRecognizer()
            emitHandsFreeState(true, "Đang lắng nghe lệnh rảnh tay...")
            startRecognizerCycle()
        }
    }

    private fun stopHandsFreeInternal() {
        runOnUiThread {
            handsFreeActive = false
            mainHandler.removeCallbacksAndMessages(null)
            try {
                speechRecognizer?.stopListening()
                speechRecognizer?.cancel()
                speechRecognizer?.destroy()
            } catch (_: Exception) {
            }
            speechRecognizer = null
            emitHandsFreeState(false, "Đã tắt chế độ rảnh tay")
        }
    }

    private fun ensureSpeechRecognizer() {
        if (speechRecognizer != null) return
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    emitHandsFreeState(handsFreeActive, "Sẵn sàng nghe lệnh...")
                }

                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}

                override fun onError(error: Int) {
                    if (!handsFreeActive) return
                    val delayMs = if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) 800L else 450L
                    mainHandler.postDelayed({
                        if (handsFreeActive && !ttsSpeaking) {
                            startRecognizerCycle()
                        }
                    }, delayMs)
                }

                override fun onResults(results: Bundle?) {
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim()
                    if (!text.isNullOrEmpty()) {
                        voiceChannel?.invokeMethod("onHandsFreeResult", mapOf("text" to text))
                    }
                    if (handsFreeActive) {
                        mainHandler.postDelayed({
                            if (handsFreeActive && !ttsSpeaking) {
                                startRecognizerCycle()
                            }
                        }, 350L)
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }
    }

    private fun startRecognizerCycle() {
        if (!handsFreeActive || ttsSpeaking) return
        ensureSpeechRecognizer()
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        try {
            speechRecognizer?.startListening(intent)
        } catch (_: Exception) {
        }
    }

    private fun emitHandsFreeState(active: Boolean, status: String) {
        voiceChannel?.invokeMethod("onHandsFreeState", mapOf("active" to active, "status" to status))
    }

    private fun launchRecognizer(prompt: String, result: MethodChannel.Result) {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
            putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
        }
        if (intent.resolveActivity(packageManager) == null) {
            result.error(
                "STT_UNAVAILABLE",
                "Thiết bị chưa cài đặt hoặc chưa bật dịch vụ nhận diện giọng nói Google.",
                null
            )
            return
        }
        pendingSpeechResult = result
        try {
            startActivityForResult(intent, speechRequestCode)
        } catch (e: Exception) {
            pendingSpeechResult = null
            result.error("STT_FAILED", e.message, null)
        }
    }

    private fun triggerAlarmFeedback() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator?.vibrate(
                    VibrationEffect.createWaveform(longArrayOf(0, 260, 120, 320, 120, 380), -1)
                )
            } else {
                @Suppress("DEPRECATION")
                val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 260, 120, 320, 120, 380), -1))
                } else {
                    @Suppress("DEPRECATION")
                    v?.vibrate(500)
                }
            }
        } catch (_: Exception) {
        }
        try {
            val tg = ToneGenerator(AudioManager.STREAM_ALARM, 80)
            tg.startTone(ToneGenerator.TONE_PROP_BEEP2, 650)
        } catch (_: Exception) {
        }
    }

    private fun postSystemNotification(id: Int, title: String, body: String, channelId: String): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this, Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        ensureNotificationChannels()
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
        val notif = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setPriority(
                if (channelId == channelTimers) NotificationCompat.PRIORITY_HIGH
                else NotificationCompat.PRIORITY_DEFAULT
            )
            .build()
        mgr.notify(id, notif)
        return true
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == micPermissionRequestCode) {
            val pending = pendingSpeechResult
            val prompt = pendingSpeechPrompt ?: "Nói yêu cầu của bạn với SmartCook AI..."
            pendingSpeechResult = null
            pendingSpeechPrompt = null
            if (pending != null) {
                val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    launchRecognizer(prompt, pending)
                } else {
                    pending.error(
                        "MIC_PERMISSION_DENIED",
                        "Bạn chưa cấp quyền Micro cho SmartCook. Hãy mở Cài đặt > Quyền ứng dụng để bật Micro.",
                        null
                    )
                }
            }
            return
        }
        if (requestCode == handsFreeMicRequestCode) {
            val pending = pendingHandsFreeResult
            pendingHandsFreeResult = null
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (granted) {
                beginHandsFreeInternal()
                pending?.success(true)
            } else {
                pending?.error(
                    "MIC_PERMISSION_DENIED",
                    "Chế độ rảnh tay cần quyền Micro.",
                    null
                )
            }
            return
        }
        if (requestCode == cameraPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val pendingBc = pendingBarcodeResult
            if (pendingBc != null) {
                if (granted) {
                    launchLiveBarcodeScanner()
                } else {
                    pendingBarcodeResult = null
                    pendingBc.error(
                        "CAMERA_PERMISSION_DENIED",
                        "Cần quyền Camera để quét mã vạch trực tiếp.",
                        null
                    )
                }
                return
            }
            val pendingPh = pendingPhotoResult
            if (pendingPh != null) {
                if (granted) {
                    launchSmartCookCamera()
                } else {
                    pendingPhotoResult = null
                    pendingPh.error(
                        "CAMERA_PERMISSION_DENIED",
                        "Cần quyền Camera để chụp ảnh thực phẩm trong tủ lạnh.",
                        null
                    )
                }
            }
            return
        }
        if (requestCode == notifPermissionRequestCode) {
            val pending = pendingNotifResult
            pendingNotifResult = null
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pending?.success(granted)
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == barcodeScanRequestCode) {
            val pending = pendingBarcodeResult
            val includeImage = pendingBarcodeIncludeImage
            pendingBarcodeResult = null
            pendingBarcodeIncludeImage = false
            if (pending != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val code = data.getStringExtra("barcode")
                    if (includeImage) {
                        val imagePath = data.getStringExtra("imagePath")
                        pending.success(
                            mapOf(
                                "barcode" to code,
                                "imagePath" to imagePath
                            )
                        )
                    } else {
                        pending.success(code)
                    }
                } else {
                    pending.success(null)
                }
            }
            return
        }
        if (requestCode == capturePhotoRequestCode) {
            val pending = pendingPhotoResult
            pendingPhotoResult = null
            if (pending != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    pending.success(data.getStringExtra("imagePath"))
                } else {
                    pending.success(null)
                }
            }
            return
        }
        if (requestCode == speechRequestCode) {
            val pending = pendingSpeechResult
            pendingSpeechResult = null
            if (pending != null) {
                if (resultCode == Activity.RESULT_OK && data != null) {
                    val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    pending.success(matches?.firstOrNull())
                } else {
                    pending.success(null)
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        stopHandsFreeInternal()
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }
}
