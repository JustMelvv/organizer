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

class HabitsTodayWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val rawJson = widgetData.getString("habits_today_json", null)
        val rootObj = try {
            if (rawJson != null) JSONObject(rawJson) else null
        } catch (_: Exception) {
            null
        }

        val doneCount = rootObj?.optInt("doneCount", 0) ?: 0
        val totalCount = rootObj?.optInt("totalCount", 0) ?: 0
        val items = rootObj?.optJSONArray("items") ?: JSONArray()

        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                options = appWidgetManager.getAppWidgetOptions(appWidgetId),
                doneCount = doneCount,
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
        val rawJson = widgetData.getString("habits_today_json", null)
        val rootObj = try {
            if (rawJson != null) JSONObject(rawJson) else null
        } catch (_: Exception) {
            null
        }
        val doneCount = rootObj?.optInt("doneCount", 0) ?: 0
        val totalCount = rootObj?.optInt("totalCount", 0) ?: 0
        val items = rootObj?.optJSONArray("items") ?: JSONArray()

        updateSingleWidget(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetId = appWidgetId,
            options = newOptions,
            doneCount = doneCount,
            totalCount = totalCount,
            items = items,
        )
    }

    private fun updateSingleWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        options: Bundle,
        doneCount: Int,
        totalCount: Int,
        items: JSONArray,
    ) {
        val rowIds = intArrayOf(
            R.id.habit_row_0,
            R.id.habit_row_1,
            R.id.habit_row_2,
            R.id.habit_row_3,
            R.id.habit_row_4,
            R.id.habit_row_5,
            R.id.habit_row_6,
            R.id.habit_row_7,
        )
        val checkIds = intArrayOf(
            R.id.habit_check_0,
            R.id.habit_check_1,
            R.id.habit_check_2,
            R.id.habit_check_3,
            R.id.habit_check_4,
            R.id.habit_check_5,
            R.id.habit_check_6,
            R.id.habit_check_7,
        )
        val nameIds = intArrayOf(
            R.id.habit_name_0,
            R.id.habit_name_1,
            R.id.habit_name_2,
            R.id.habit_name_3,
            R.id.habit_name_4,
            R.id.habit_name_5,
            R.id.habit_name_6,
            R.id.habit_name_7,
        )
        val metaIds = intArrayOf(
            R.id.habit_meta_0,
            R.id.habit_meta_1,
            R.id.habit_meta_2,
            R.id.habit_meta_3,
            R.id.habit_meta_4,
            R.id.habit_meta_5,
            R.id.habit_meta_6,
            R.id.habit_meta_7,
        )

        val minHeightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 160)
        val maxRows = ((minHeightDp - 52) / 48).coerceIn(1, 8)

        val views = RemoteViews(context.packageName, R.layout.widget_habits_today)
        views.setTextViewText(R.id.habits_widget_counter, "$doneCount/$totalCount")

        val openHabitsIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("personalos://open_habits"),
        )
        views.setOnClickPendingIntent(R.id.habits_widget_header, openHabitsIntent)
        views.setOnClickPendingIntent(R.id.habits_empty, openHabitsIntent)

        if (items.length() == 0) {
            views.setViewVisibility(R.id.habits_empty, View.VISIBLE)
        } else {
            views.setViewVisibility(R.id.habits_empty, View.GONE)
        }

        val visibleCount = minOf(items.length(), maxRows)
        for (i in 0 until 8) {
            if (i < visibleCount) {
                val item = items.getJSONObject(i)
                val id = item.optString("id", "")
                val name = item.optString("name", "")
                val done = item.optBoolean("done", false)
                val atRisk = item.optBoolean("atRisk", false)
                val meta = item.optString("meta", "")

                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setImageViewResource(
                    checkIds[i],
                    when {
                        done -> R.drawable.ic_widget_check_done
                        atRisk -> R.drawable.ic_widget_check_at_risk
                        else -> R.drawable.ic_widget_check_empty
                    },
                )
                views.setTextViewText(nameIds[i], name)
                views.setTextColor(
                    nameIds[i],
                    Color.parseColor(if (done) "#FF9898A4" else "#FFF4F4F7"),
                )
                views.setTextViewText(metaIds[i], meta)
                views.setTextColor(
                    metaIds[i],
                    Color.parseColor(if (atRisk && !done) "#FFE5A93C" else "#FF9898A4"),
                )
                views.setInt(
                    rowIds[i],
                    "setBackgroundResource",
                    if (atRisk && !done) {
                        R.drawable.widget_item_at_risk_bg
                    } else {
                        R.drawable.widget_item_bg
                    },
                )

                if (id.isNotEmpty()) {
                    val toggleIntent = HomeWidgetBackgroundIntent.getBroadcast(
                        context,
                        Uri.parse("personalos://habit/toggle?id=$id"),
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
