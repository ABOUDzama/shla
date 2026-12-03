package com.example.flutter_application_2

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/// لوحة الشلة: all-time top 3 with avatars.
class BoardWidgetProvider : HomeWidgetProvider() {

  private val avatarIds = listOf(R.id.board_avatar_0, R.id.board_avatar_1, R.id.board_avatar_2)
  private val nameIds = listOf(R.id.board_name_0, R.id.board_name_1, R.id.board_name_2)
  private val ptsIds = listOf(R.id.board_pts_0, R.id.board_pts_1, R.id.board_pts_2)
  private val rowIds = listOf(R.id.board_row_0, R.id.board_row_1, R.id.board_row_2)

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences
  ) {
    val anyNames = (0..2).any { !widgetData.getString("board_name_$it", null).isNullOrEmpty() }
    for (widgetId in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.widget_board)
      views.setViewVisibility(R.id.board_empty, if (anyNames) View.GONE else View.VISIBLE)
      for (i in 0..2) {
        val name = widgetData.getString("board_name_$i", null).orEmpty()
        if (name.isEmpty()) {
          views.setViewVisibility(rowIds[i], View.GONE)
          continue
        }
        views.setTextViewText(nameIds[i], name)
        views.setTextViewText(ptsIds[i], widgetData.getInt("board_pts_$i", 0).toString())
        val avatar = widgetData.getString("board_avatar_$i", null).orEmpty()
        val resId = if (avatar.isEmpty()) 0
          else context.resources.getIdentifier(avatar, "drawable", context.packageName)
        if (resId != 0) {
          views.setImageViewResource(avatarIds[i], resId)
          views.setViewVisibility(avatarIds[i], View.VISIBLE)
        } else {
          views.setViewVisibility(avatarIds[i], View.GONE)
        }
      }
      val pi = HomeWidgetLaunchIntent.getActivity(
          context, MainActivity::class.java, Uri.parse("shla://board"))
      views.setOnClickPendingIntent(R.id.board_root, pi)
      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
