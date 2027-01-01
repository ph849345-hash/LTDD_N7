package vn.smartcook.smartcook

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Android Home Screen Widget "Hôm nay ăn gì & đồ sắp hết hạn":
 * Đọc snapshot mới nhất từ Flutter AppState và cập nhật trực tiếp lên màn hình chính.
 */
class SmartCookHomeWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, widgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "smartcook_widget_prefs"

        fun saveSnapshot(
            context: Context,
            mealHeadline: String,
            mealSubline: String,
            expiringCount: Int,
            expiringPreview: String,
            shoppingPendingCount: Int
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString("meal_headline", mealHeadline)
                .putString("meal_subline", mealSubline)
                .putInt("expiring_count", expiringCount)
                .putString("expiring_preview", expiringPreview)
                .putInt("shopping_pending", shoppingPendingCount)
                .apply()
            refreshAllWidgets(context)
        }

        fun refreshAllWidgets(context: Context) {
            val mgr = AppWidgetManager.getInstance(context) ?: return
            val comp = ComponentName(context, SmartCookHomeWidgetProvider::class.java)
            val ids = mgr.getAppWidgetIds(comp)
            for (id in ids) {
                updateAppWidget(context, mgr, id)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val mealHeadline = prefs.getString("meal_headline", null)
                ?.takeIf { it.isNotBlank() }
                ?: "Mở SmartCook xem thực đơn hôm nay"
            val mealSubline = prefs.getString("meal_subline", null)
                ?.takeIf { it.isNotBlank() }
                ?: "Gợi ý bữa sáng • trưa • tối cá nhân hóa"
            val expiringCount = prefs.getInt("expiring_count", 0)
            val expiringPreview = prefs.getString("expiring_preview", null)
                ?.takeIf { it.isNotBlank() }
                ?: "Chưa có thực phẩm nào sắp hết hạn"
            val shoppingPending = prefs.getInt("shopping_pending", 0)

            val views = RemoteViews(context.packageName, R.layout.smartcook_home_widget)
            views.setTextViewText(R.id.widget_meal_headline, mealHeadline)
            views.setTextViewText(R.id.widget_meal_subline, mealSubline)
            views.setTextViewText(
                R.id.widget_expiring_badge,
                if (expiringCount > 0) "Cảnh báo: $expiringCount món sắp hết hạn" else "Tủ lạnh ổn định"
            )
            views.setTextViewText(R.id.widget_expiring_preview, expiringPreview)
            views.setTextViewText(
                R.id.widget_shopping_pill,
                if (shoppingPending > 0) "Đi chợ: $shoppingPending món" else "Đã đủ nguyên liệu"
            )

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pi)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
