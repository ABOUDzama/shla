package com.example.flutter_application_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/// نرد الشلة: one tap opens a random game.
class DiceWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences
  ) {
    for (widgetId in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.widget_dice)
      val pi = HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("shla://random"))
      views.setOnClickPendingIntent(R.id.dice_root, pi)
      views.setOnClickPendingIntent(R.id.dice_roll, pi)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
