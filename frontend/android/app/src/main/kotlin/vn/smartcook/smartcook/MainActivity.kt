package vn.smartcook.smartcook

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val voiceChannelName = "vn.smartcook/voice"
    private val speechRequestCode = 9042

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeechResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            val res = tts?.setLanguage(Locale("vi", "VN"))
            ttsReady = res != TextToSpeech.LANG_MISSING_DATA && res != TextToSpeech.LANG_NOT_SUPPORTED
            if (!ttsReady) {
                tts?.setLanguage(Locale.getDefault())
                ttsReady = true
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, voiceChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> {
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                        val sttAvailable = intent.resolveActivity(packageManager) != null
                        result.success(
                            mapOf(
                                "stt" to sttAvailable,
                                "tts" to (tts != null)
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
                        result.success(true)
                    }
                    "listenOnce" -> {
                        if (pendingSpeechResult != null) {
                            result.error("BUSY", "Đang nghe giọng nói", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                            )
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
                            putExtra(
                                RecognizerIntent.EXTRA_PROMPT,
                                call.argument<String>("prompt") ?: "Nói yêu cầu của bạn với SmartCook AI..."
                            )
                        }
                        if (intent.resolveActivity(packageManager) == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        pendingSpeechResult = result
                        try {
                            startActivityForResult(intent, speechRequestCode)
                        } catch (e: Exception) {
                            pendingSpeechResult = null
                            result.error("STT_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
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
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }
}
