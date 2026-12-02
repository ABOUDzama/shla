package com.example.flutter_application_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/// كأس الشلة: cup progress and current leader.
class CupWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences
  ) {
    val active = widgetData.getBoolean("cup_active", false)
    for (widgetId in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.widget_cup)
      if (active) {
        val round = widgetData.getInt("cup_round", 1)
        val rounds = widgetData.getInt("cup_rounds", 0)
        views.setTextViewText(R.id.cup_round, "جولة $round من $rounds")
        val leader = widgetData.getString("cup_leader", null).orEmpty()
        if (leader.isEmpty()) {
          views.setTextViewText(R.id.cup_leader, "لسه مفيش نتائج")
          views.setTextViewText(R.id.cup_leader_pts, "")
          views.setTextViewText(R.id.cup_second, "")
          views.setTextViewText(R.id.cup_second_pts, "")
        } else {
          views.setTextViewText(R.id.cup_leader, "$leader متصدر")
          views.setTextViewText(
              R.id.cup_leader_pts, widgetData.getInt("cup_leader_pts", 0).toString())
          views.setTextViewText(
              R.id.cup_second, widgetData.getString("cup_second", null).orEmpty())
          views.setTextViewText(
              R.id.cup_second_pts, widgetData.getInt("cup_second_pts", 0).toString())
        }
      } else {
        views.setTextViewText(R.id.cup_round, "مفيش بطولة شغالة")
        views.setTextViewText(R.id.cup_leader, "ابدأ بطولة من التطبيق")
        views.setTextViewText(R.id.cup_leader_pts, "")
        views.setTextViewText(R.id.cup_second, "")
        views.setTextViewText(R.id.cup_second_pts, "")
        views.setViewVisibility(R.id.cup_play, View.GONE)
      }
      val pi = HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("shla://cup"))
      views.setOnClickPendingIntent(R.id.cup_root, pi)
      views.setOnClickPendingIntent(R.id.cup_play, pi)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
