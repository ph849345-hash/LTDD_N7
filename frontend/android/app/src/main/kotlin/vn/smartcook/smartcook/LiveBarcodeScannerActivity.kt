package vn.smartcook.smartcook

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Bundle
import android.util.Size
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Màn hình Camera Live Barcode Scanner (CameraX + Google ML Kit on-device):
 * Tự nhận diện mã vạch EAN-13 / EAN-8 / UPC / CODE-128 / QR ngay theo luồng camera
 * không cần bấm chụp và không tốn quota AI.
 */
class LiveBarcodeScannerActivity : ComponentActivity() {
    private lateinit var previewView: PreviewView
    private lateinit var statusView: TextView
    private lateinit var torchBtn: Button
    private lateinit var cameraExecutor: ExecutorService
    private lateinit var scanner: BarcodeScanner

    private var camera: Camera? = null
    private var torchEnabled = false

    @Volatile
    private var delivered = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        cameraExecutor = Executors.newSingleThreadExecutor()

        val options = BarcodeScannerOptions.Builder()
            .setBarcodeFormats(
                Barcode.FORMAT_EAN_13,
                Barcode.FORMAT_EAN_8,
                Barcode.FORMAT_UPC_A,
                Barcode.FORMAT_UPC_E,
                Barcode.FORMAT_CODE_128,
                Barcode.FORMAT_CODE_39,
                Barcode.FORMAT_QR_CODE
            )
            .build()
        scanner = BarcodeScanning.getClient(options)

        setContentView(buildScannerUi())
        startCamera()
    }

    private fun buildScannerUi(): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        previewView = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        }
        root.addView(
            previewView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        val reticle = View(this).apply {
            background = GradientDrawable().apply {
                setColor(Color.TRANSPARENT)
                setStroke(6, Color.parseColor("#2DD481"))
                cornerRadius = 36f
            }
        }
        val dm = resources.displayMetrics
        val boxWidth = (dm.widthPixels * 0.78).toInt().coerceAtMost(840)
        val boxHeight = (boxWidth * 0.52).toInt().coerceAtLeast(320)
        root.addView(
            reticle,
            FrameLayout.LayoutParams(boxWidth, boxHeight, Gravity.CENTER)
        )

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(48, 96, 48, 32)
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#CC000000"), Color.TRANSPARENT)
            )
        }
        val title = TextView(this).apply {
            text = "Quét mã vạch SmartCook"
            setTextColor(Color.WHITE)
            textSize = 18f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
        }
        statusView = TextView(this).apply {
            text = "Đưa dãy vạch sản phẩm vào khung xanh..."
            setTextColor(Color.parseColor("#D1FAE5"))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(0, 12, 0, 0)
        }
        header.addView(title)
        header.addView(statusView)
        root.addView(
            header,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP
            )
        )

        val footer = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(36, 36, 36, 72)
            background = GradientDrawable(
                GradientDrawable.Orientation.BOTTOM_TOP,
                intArrayOf(Color.parseColor("#CC000000"), Color.TRANSPARENT)
            )
        }

        torchBtn = Button(this).apply {
            text = "Đèn pin: Tắt"
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#33FFFFFF"))
                setStroke(2, Color.parseColor("#66FFFFFF"))
                cornerRadius = 48f
            }
            setPadding(42, 20, 42, 20)
            setOnClickListener {
                torchEnabled = !torchEnabled
                camera?.cameraControl?.enableTorch(torchEnabled)
                text = if (torchEnabled) "Đèn pin: Bật" else "Đèn pin: Tắt"
            }
        }

        val closeBtn = Button(this).apply {
            text = "Đóng"
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#AA1B2632"))
                setStroke(2, Color.parseColor("#66FFFFFF"))
                cornerRadius = 48f
            }
            setPadding(48, 20, 48, 20)
            setOnClickListener {
                setResult(Activity.RESULT_CANCELED)
                finish()
            }
        }

        val btnLp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            marginStart = 18
            marginEnd = 18
        }
        footer.addView(torchBtn, btnLp)
        footer.addView(closeBtn, btnLp)

        root.addView(
            footer,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM
            )
        )

        return root
    }

    private fun startCamera() {
        val providerFuture = ProcessCameraProvider.getInstance(this)
        providerFuture.addListener({
            val cameraProvider = try {
                providerFuture.get()
            } catch (e: Exception) {
                runOnUiThread { statusView.text = "Không mở được camera: ${e.message}" }
                return@addListener
            }

            val preview = Preview.Builder().build().also {
                it.surfaceProvider = previewView.surfaceProvider
            }

            @Suppress("DEPRECATION")
            val analysis = ImageAnalysis.Builder()
                .setTargetResolution(Size(1280, 720))
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()

            analysis.setAnalyzer(cameraExecutor) { proxy ->
                processImageProxy(proxy)
            }

            try {
                cameraProvider.unbindAll()
                camera = cameraProvider.bindToLifecycle(
                    this,
                    CameraSelector.DEFAULT_BACK_CAMERA,
                    preview,
                    analysis
                )
            } catch (e: Exception) {
                runOnUiThread { statusView.text = "Lỗi khởi tạo camera: ${e.message}" }
            }
        }, ContextCompat.getMainExecutor(this))
    }

    @androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
    private fun processImageProxy(imageProxy: ImageProxy) {
        if (delivered) {
            imageProxy.close()
            return
        }
        val mediaImage = imageProxy.image
        if (mediaImage == null) {
            imageProxy.close()
            return
        }
        val input = InputImage.fromMediaImage(mediaImage, imageProxy.imageInfo.rotationDegrees)
        scanner.process(input)
            .addOnSuccessListener { barcodes ->
                if (delivered) return@addOnSuccessListener
                for (b in barcodes) {
                    val raw = b.rawValue?.trim().orEmpty()
                    val digits = raw.replace(Regex("[^0-9]"), "")
                    val candidate = if (digits.length >= 6) digits else raw
                    if (candidate.length >= 6) {
                        delivered = true
                        val snapshotPath = saveSnapshotFrame(
                            imageProxy,
                            imageProxy.imageInfo.rotationDegrees
                        )
                        playScanBeep()
                        runOnUiThread {
                            val out = Intent().putExtra("barcode", candidate)
                            if (snapshotPath != null) {
                                out.putExtra("imagePath", snapshotPath)
                            }
                            setResult(Activity.RESULT_OK, out)
                            finish()
                        }
                        break
                    }
                }
            }
            .addOnCompleteListener {
                imageProxy.close()
            }
    }

    private fun saveSnapshotFrame(imageProxy: ImageProxy, rotationDegrees: Int): String? {
        var rawBitmap: Bitmap? = null
        var finalBitmap: Bitmap? = null
        return try {
            rawBitmap = imageProxy.toBitmap()
            val maxDim = 1080f
            val scale = minOf(
                1f,
                maxDim / maxOf(rawBitmap.width, rawBitmap.height).coerceAtLeast(1)
            )
            if (rotationDegrees != 0 || scale < 0.99f) {
                val matrix = Matrix().apply {
                    if (scale < 0.99f) postScale(scale, scale)
                    if (rotationDegrees != 0) postRotate(rotationDegrees.toFloat())
                }
                finalBitmap = Bitmap.createBitmap(
                    rawBitmap,
                    0,
                    0,
                    rawBitmap.width,
                    rawBitmap.height,
                    matrix,
                    true
                )
            } else {
                finalBitmap = rawBitmap
            }
            val outFile = File(cacheDir, "barcode_live_${System.currentTimeMillis()}.jpg")
            FileOutputStream(outFile).use { fos ->
                finalBitmap.compress(Bitmap.CompressFormat.JPEG, 88, fos)
            }
            outFile.absolutePath
        } catch (_: Exception) {
            null
        } finally {
            if (finalBitmap != null && finalBitmap !== rawBitmap && !finalBitmap.isRecycled) {
                finalBitmap.recycle()
            }
            if (rawBitmap != null && !rawBitmap.isRecycled) {
                rawBitmap.recycle()
            }
        }
    }

    private fun playScanBeep() {
        try {
            val tg = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 75)
            tg.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        try {
            scanner.close()
        } catch (_: Exception) {
        }
        cameraExecutor.shutdown()
        super.onDestroy()
    }
}
