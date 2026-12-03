package com.example.flutter_application_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

/// ستريك الشلة: time-of-day scene, today's rounds, streak, play button.
class StreakWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences
  ) {
    val streak = widgetData.getInt("streak_count", 0)
    val count = widgetData.getInt("today_count", 0)
    val goal = widgetData.getInt("today_goal", 3)
    val done = widgetData.getBoolean("today_done", false)
    val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)

    val scene = when {
      hour in 5..16 -> R.drawable.widget_morning
      hour in 17..21 -> R.drawable.widget_evening
      else -> R.drawable.widget_night
    }
    val title = when {
      done && (hour >= 22 || hour < 5) -> "تصبح على خير.. بكرة نكمّل"
      done -> "اليوم خلص ✅ شوفت بكرة؟"
      hour in 5..16 -> "صباح الفل! ابدأ يومك بجولة"
      hour in 17..21 -> "السلسلة هتقع! جولة واحدة تنقذها"
      else -> "لسه فاضل وقت.. جولة قبل النوم؟"
    }
    val flame = if (streak > 0) "   🔥 $streak" else ""
    val chip = if (done) "اليوم خلص ✅$flame" else "اليوم $count/$goal جولات$flame"

    for (widgetId in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.widget_streak)
      views.setImageViewResource(R.id.streak_bg, scene)
      views.setTextViewText(R.id.streak_title, title)
      views.setTextViewText(R.id.streak_chip, chip)
      views.setProgressBar(R.id.streak_progress, goal, count.coerceAtMost(goal), false)
      val pi = HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("shla://streak"))
      views.setOnClickPendingIntent(R.id.streak_root, pi)
      views.setOnClickPendingIntent(R.id.streak_play, pi)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
