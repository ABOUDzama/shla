package com.example.flutter_application_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/// العب دلوقتي: featured game of the day, one tap opens it.
class PlayNowWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences
  ) {
    val index = widgetData.getInt("playnow_index", -1)
    val title = widgetData.getString("playnow_title", null) ?: "العب دلوقتي"
    // gt_<slug>.jpg of the featured game; empty until the app has synced once.
    val art = widgetData.getString("playnow_art", null).orEmpty()
    for (widgetId in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.widget_play_now)
      views.setTextViewText(R.id.playnow_title, title)
      if (art.isNotEmpty()) {
        val resId = context.resources.getIdentifier(art, "drawable", context.packageName)
        if (resId != 0) views.setImageViewResource(R.id.playnow_art, resId)
      }
      val pi = HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("shla://play?game=$index"))
      views.setOnClickPendingIntent(R.id.playnow_root, pi)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
