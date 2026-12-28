package vn.smartcook.smartcook

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.job.JobParameters
import android.app.job.JobService
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONArray

/**
 * JobService chạy nền định kỳ (kể cả khi đóng ứng dụng) để đọc cache Tủ lạnh ngoại tuyến
 * (`flutter.sc_offline_fridge_v1`) và phát thông báo cảnh báo đồ ăn sắp hết hạn <= 2 ngày.
 */
class SmartCookBackgroundJobService : JobService() {
    override fun onStartJob(params: JobParameters?): Boolean {
        Thread {
            try {
                checkCachedFridgeExpiring()
            } catch (_: Exception) {
            } finally {
                jobFinished(params, false)
            }
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean = false

    private fun checkCachedFridgeExpiring() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this, Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.sc_offline_fridge_v1", null) ?: return
        if (raw.isBlank()) return

        val arr = JSONArray(raw)
        if (arr.length() == 0) return

        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val todayStr = fmt.format(Date())
        val todayMs = fmt.parse(todayStr)?.time ?: return
        val soonNames = mutableListOf<String>()

        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val name = obj.optString("name", "").trim()
            val expStr = obj.optString("expiryDate", "").trim()
            if (name.isEmpty() || expStr.length < 10) continue
            val expMs = fmt.parse(expStr.substring(0, 10))?.time ?: continue
            val diffDays = ((expMs - todayMs) / 86_400_000L).toInt()
            if (diffDays in 0..2) {
                soonNames.add(name)
            }
        }
        if (soonNames.isEmpty()) return

        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val channelId = "smartcook_reminders"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Nhắc tủ lạnh & Thực đơn",
                NotificationManager.IMPORTANCE_DEFAULT
            )
            mgr.createNotificationChannel(channel)
        }
        val preview = soonNames.take(3).joinToString(", ") +
            if (soonNames.size > 3) " (+${soonNames.size - 3} món)" else ""
        val body = "Có ${soonNames.size} nguyên liệu sắp hết hạn trong 48h: $preview. Vào SmartCook để gợi ý món nấu ngay!"
        val notif = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Nhắc tủ lạnh thông minh")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .build()
        mgr.notify(9401, notif)
    }
}
