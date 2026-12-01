package dev.personal.personal_os

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject

class TasksTodayWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val rawJson = widgetData.getString("tasks_today_json", null)
        val rootObj = try {
            if (rawJson != null) JSONObject(rawJson) else null
        } catch (_: Exception) {
            null
        }

        val totalCount = rootObj?.optInt("totalCount", 0) ?: 0
        val items = rootObj?.optJSONArray("items") ?: JSONArray()

        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                options = appWidgetManager.getAppWidgetOptions(appWidgetId),
                totalCount = totalCount,
                items = items,
            )
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = context.getSharedPreferences(
            "HomeWidgetPreferences",
            Context.MODE_PRIVATE,
        )
        val rawJson = widgetData.getString("tasks_today_json", null)
        val rootObj = try {
            if (rawJson != null) JSONObject(rawJson) else null
        } catch (_: Exception) {
            null
        }
        val totalCount = rootObj?.optInt("totalCount", 0) ?: 0
        val items = rootObj?.optJSONArray("items") ?: JSONArray()

        updateSingleWidget(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetId = appWidgetId,
            options = newOptions,
            totalCount = totalCount,
            items = items,
        )
    }

    private fun updateSingleWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        options: Bundle,
        totalCount: Int,
        items: JSONArray,
    ) {
        val rowIds = intArrayOf(
            R.id.task_row_0,
            R.id.task_row_1,
            R.id.task_row_2,
            R.id.task_row_3,
            R.id.task_row_4,
            R.id.task_row_5,
            R.id.task_row_6,
            R.id.task_row_7,
        )
        val checkIds = intArrayOf(
            R.id.task_check_0,
            R.id.task_check_1,
            R.id.task_check_2,
            R.id.task_check_3,
            R.id.task_check_4,
            R.id.task_check_5,
            R.id.task_check_6,
            R.id.task_check_7,
        )
        val titleIds = intArrayOf(
            R.id.task_title_0,
            R.id.task_title_1,
            R.id.task_title_2,
            R.id.task_title_3,
            R.id.task_title_4,
            R.id.task_title_5,
            R.id.task_title_6,
            R.id.task_title_7,
        )
        val metaIds = intArrayOf(
            R.id.task_meta_0,
            R.id.task_meta_1,
            R.id.task_meta_2,
            R.id.task_meta_3,
            R.id.task_meta_4,
            R.id.task_meta_5,
            R.id.task_meta_6,
            R.id.task_meta_7,
        )

        val minHeightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 160)
        val maxRows = ((minHeightDp - 58) / 48).coerceIn(1, 8)

        val views = RemoteViews(context.packageName, R.layout.widget_tasks_today)
        views.setTextViewText(R.id.tasks_widget_counter, "$totalCount")

        val openTasksIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("personalos://open_tasks"),
        )
        views.setOnClickPendingIntent(R.id.tasks_widget_title, openTasksIntent)
        views.setOnClickPendingIntent(R.id.tasks_widget_counter, openTasksIntent)
        views.setOnClickPendingIntent(R.id.tasks_empty, openTasksIntent)

        val quickAddIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("personalos://quick_add"),
        )
        views.setOnClickPendingIntent(R.id.tasks_add_btn, quickAddIntent)

        if (items.length() == 0) {
            views.setViewVisibility(R.id.tasks_empty, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.tasks_empty, View.GONE)
        }

        val visibleCount = minOf(items.length(), maxRows)
        for (i in 0 until 8) {
            if (i < visibleCount) {
                val item = items.getJSONObject(i)
                val id = item.optString("id", "")
                val title = item.optString("title", "")
                val overdue = item.optBoolean("overdue", false)
                val urgent = item.optBoolean("urgent", false)
                val meta = item.optString("meta", "")

                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setImageViewResource(
                    checkIds[i],
                    if (overdue || urgent) {
                        R.drawable.ic_widget_task_box_urgent
                    } else {
                        R.drawable.ic_widget_task_box
                    },
                )
                views.setTextViewText(titleIds[i], title)
                views.setTextColor(titleIds[i], Color.parseColor("#FFF4F4F7"))
                views.setTextViewText(
                    metaIds[i],
                    if (overdue && meta.isEmpty()) "просрочено" else meta,
                )
                views.setTextColor(
                    metaIds[i],
                    Color.parseColor(if (overdue) "#FFE05A5A" else "#FF9898A4"),
                )

                if (id.isNotEmpty()) {
                    val toggleIntent = HomeWidgetBackgroundIntent.getBroadcast(
                        context,
                        Uri.parse("personalos://task/toggle?id=$id"),
                    )
                    views.setOnClickPendingIntent(rowIds[i], toggleIntent)
                }
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
