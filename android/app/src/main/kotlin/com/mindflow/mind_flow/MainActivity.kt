package com.mindflow.mind_flow

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.CalendarContract
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val calendarChannel = "mindflow/calendar_handoff"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            calendarChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openCreateEvent" -> openCreateEvent(call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun openCreateEvent(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val title = arguments?.get("title")?.toString()?.trim().orEmpty()
        if (title.isEmpty()) {
            result.error("invalid_title", "Event title is required.", null)
            return
        }

        val description = arguments?.get("description")?.toString()
        val startAt = (arguments?.get("startAtMillis") as? Number)?.toLong()
        val endAt = (arguments?.get("endAtMillis") as? Number)?.toLong()
        val resolvedStart = startAt ?: System.currentTimeMillis()
        val resolvedEnd = endAt ?: (resolvedStart + 60 * 60 * 1000)

        val intent = Intent(Intent.ACTION_INSERT).apply {
            data = CalendarContract.Events.CONTENT_URI
            putExtra(CalendarContract.Events.TITLE, title)
            putExtra(CalendarContract.Events.DESCRIPTION, description)
            putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, resolvedStart)
            putExtra(CalendarContract.EXTRA_EVENT_END_TIME, resolvedEnd)
        }

        if (intent.resolveActivity(packageManager) == null) {
            result.success(
                mapOf(
                    "completed" to false,
                    "reason" to "calendar_unavailable"
                )
            )
            return
        }

        return try {
            startActivity(intent)
            result.success(
                mapOf(
                    "completed" to true,
                    "reason" to "launched"
                )
            )
        } catch (error: ActivityNotFoundException) {
            result.success(
                mapOf(
                    "completed" to false,
                    "reason" to "calendar_unavailable"
                )
            )
        }
    }
}
