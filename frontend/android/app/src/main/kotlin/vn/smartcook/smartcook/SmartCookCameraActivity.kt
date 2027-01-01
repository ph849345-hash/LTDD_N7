package vn.smartcook.smartcook

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.TimeUnit

/**
 * Màn hình CameraX chụp ảnh nội bộ SmartCook (cho Quét tủ lạnh AI, Quét món ăn, Quét hóa đơn):
 * - Chạy ngay trong tiến trình ứng dụng, không bật app Camera hệ thống nặng RAM nên tránh triệt để
 *   tình trạng hệ điều hành kill MainActivity / văng lại màn hình giới thiệu trên Android.
 * - Hỗ trợ bật đèn flash soi ngăn tủ tối, chạm lấy nét, tự xoay đúng chiều EXIF và giảm kích thước
 *   bằng inSampleSize trước khi decode để không bao giờ tràn RAM (OOM) trên camera 48MP–200MP.
 */
class SmartCookCameraActivity : ComponentActivity() {
    private lateinit var previewView: PreviewView
    private lateinit var statusView: TextView
    private lateinit var torchBtn: Button
    private lateinit var captureBtn: Button

    private var camera: Camera? = null
    private var imageCapture: ImageCapture? = null
    private var torchEnabled = false
    private var capturing = false

    private var maxDim: Int = 1920
    private var jpegQuality: Int = 90

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        maxDim = intent.getIntExtra("maxWidth", 1920).coerceIn(720, 2560)
        jpegQuality = intent.getIntExtra("imageQuality", 90).coerceIn(70, 96)

        setContentView(buildCameraUi())
        startCamera()
    }

    private fun buildCameraUi(): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        previewView = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            setOnTouchListener { _, event ->
                if (event.action == MotionEvent.ACTION_UP) {
                    val factory = meteringPointFactory
                    val point = factory.createPoint(event.x, event.y)
                    val action = FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AF)
                        .setAutoCancelDuration(3, TimeUnit.SECONDS)
                        .build()
                    camera?.cameraControl?.startFocusAndMetering(action)
                }
                true
            }
        }
        root.addView(
            previewView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        val frameGuide = View(this).apply {
            background = GradientDrawable().apply {
                setColor(Color.TRANSPARENT)
                setStroke(3, Color.parseColor("#66FFFFFF"))
                cornerRadius = 32f
            }
        }
        val guideLp = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT
        ).apply {
            setMargins(44, 210, 44, 250)
        }
        root.addView(frameGuide, guideLp)

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(48, 88, 48, 28)
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.parseColor("#D9000000"), Color.TRANSPARENT)
            )
        }
        val title = TextView(this).apply {
            text = "Camera SmartCook AI"
            setTextColor(Color.WHITE)
            textSize = 18f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
        }
        statusView = TextView(this).apply {
            text = "Bật đèn flash nếu tủ tối • Chạm màn hình để lấy nét rõ thực phẩm"
            setTextColor(Color.parseColor("#D1FAE5"))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(0, 10, 0, 0)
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
            setPadding(28, 32, 28, 68)
            background = GradientDrawable(
                GradientDrawable.Orientation.BOTTOM_TOP,
                intArrayOf(Color.parseColor("#D9000000"), Color.TRANSPARENT)
            )
        }

        torchBtn = Button(this).apply {
            text = "Đèn: Tắt"
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#33FFFFFF"))
                setStroke(2, Color.parseColor("#66FFFFFF"))
                cornerRadius = 48f
            }
            setPadding(36, 20, 36, 20)
            setOnClickListener {
                torchEnabled = !torchEnabled
                camera?.cameraControl?.enableTorch(torchEnabled)
                text = if (torchEnabled) "Đèn: Bật" else "Đèn: Tắt"
            }
        }

        captureBtn = Button(this).apply {
            text = "Chụp ảnh"
            setTextColor(Color.WHITE)
            textSize = 15f
            setTypeface(null, Typeface.BOLD)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#1D8F5A"))
                setStroke(3, Color.parseColor("#86EFAC"))
                cornerRadius = 56f
            }
            setPadding(54, 24, 54, 24)
            setOnClickListener { takePhoto() }
        }

        val closeBtn = Button(this).apply {
            text = "Đóng"
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#AA1B2632"))
                setStroke(2, Color.parseColor("#66FFFFFF"))
                cornerRadius = 48f
            }
            setPadding(38, 20, 38, 20)
            setOnClickListener {
                if (!capturing) {
                    setResult(Activity.RESULT_CANCELED)
                    finish()
                }
            }
        }

        val btnLp = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            LinearLayout.LayoutParams.WRAP_CONTENT
        ).apply {
            marginStart = 12
            marginEnd = 12
        }
        footer.addView(torchBtn, btnLp)
        footer.addView(captureBtn, btnLp)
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
            val capture = ImageCapture.Builder()
                .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                .build()
            imageCapture = capture

            try {
                cameraProvider.unbindAll()
                camera = cameraProvider.bindToLifecycle(
                    this,
                    CameraSelector.DEFAULT_BACK_CAMERA,
                    preview,
                    capture
                )
            } catch (e: Exception) {
                runOnUiThread { statusView.text = "Lỗi khởi tạo camera: ${e.message}" }
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun takePhoto() {
        val capture = imageCapture ?: return
        if (capturing) return
        capturing = true
        captureBtn.isEnabled = false
        statusView.text = "Đang xử lý ảnh sắc nét..."

        capture.takePicture(
            ContextCompat.getMainExecutor(this),
            object : ImageCapture.OnImageCapturedCallback() {
                override fun onCaptureSuccess(image: ImageProxy) {
                    val savedPath = saveBoundedUprightJpeg(image)
                    image.close()
                    if (savedPath != null) {
                        val out = Intent().putExtra("imagePath", savedPath)
                        setResult(Activity.RESULT_OK, out)
                        finish()
                    } else {
                        capturing = false
                        captureBtn.isEnabled = true
                        statusView.text = "Không lưu được ảnh, hãy bấm chụp lại nhé."
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    capturing = false
                    captureBtn.isEnabled = true
                    statusView.text = "Lỗi chụp ảnh: ${exception.message ?: "Thử lại"}"
                }
            }
        )
    }

    private fun saveBoundedUprightJpeg(image: ImageProxy): String? {
        var decoded: Bitmap? = null
        var finalBitmap: Bitmap? = null
        return try {
            val plane = image.planes.firstOrNull() ?: return null
            val buffer = plane.buffer
            val bytes = ByteArray(buffer.remaining())
            buffer.get(bytes)

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            val srcMax = maxOf(bounds.outWidth, bounds.outHeight).coerceAtLeast(1)
            var sampleSize = 1
            while (srcMax / (sampleSize * 2) >= maxDim) {
                sampleSize *= 2
            }

            val opts = BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) ?: return null

            val rotation = image.imageInfo.rotationDegrees
            val curMax = maxOf(decoded.width, decoded.height).coerceAtLeast(1)
            val scale = minOf(1f, maxDim.toFloat() / curMax.toFloat())
            finalBitmap = if (rotation != 0 || scale < 0.99f) {
                val matrix = Matrix().apply {
                    if (scale < 0.99f) postScale(scale, scale)
                    if (rotation != 0) postRotate(rotation.toFloat())
                }
                Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
            } else {
                decoded
            }

            val outFile = File(cacheDir, "smartcook_cam_${System.currentTimeMillis()}.jpg")
            FileOutputStream(outFile).use { fos ->
                finalBitmap.compress(Bitmap.CompressFormat.JPEG, jpegQuality, fos)
            }
            outFile.absolutePath
        } catch (_: Exception) {
            null
        } finally {
            if (finalBitmap != null && finalBitmap !== decoded && !finalBitmap.isRecycled) {
                finalBitmap.recycle()
            }
            if (decoded != null && !decoded.isRecycled) {
                decoded.recycle()
            }
        }
    }
}
