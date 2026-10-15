package de.qtoapp.qto

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

const val MIND_FLOW_NOTIFICATION_TYPE_KEY = "mindflow_notification_type"
const val REMINDER_NOTIFICATION_TYPE = "reminder"
const val REMINDER_ID_KEY = "mindflow_reminder_id"
const val REMINDER_ROUTE_TYPE_KEY = "mindflow_route_type"
const val REMINDER_ENTITY_ID_KEY = "mindflow_entity_id"
const val REMINDER_TITLE_KEY = "mindflow_reminder_title"
const val REMINDER_BODY_KEY = "mindflow_reminder_body"
const val REMINDER_NOTIFICATION_CHANNEL_ID = "mindflow_reminders"

fun reminderRequestCode(reminderId: String): Int {
    return reminderId.hashCode() and Int.MAX_VALUE
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminderId = intent.getStringExtra(REMINDER_ID_KEY)?.trim().orEmpty()
        val reminder = ReminderScheduler.onAlarm(context, reminderId) ?: return
        val routeType = reminder["routeType"].toString()
        val entityId = (reminder["entityId"] as Number).toInt()
        val title = reminder["title"].toString()
        val body = reminder["body"] as? String ?: ""
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(MIND_FLOW_NOTIFICATION_TYPE_KEY, REMINDER_NOTIFICATION_TYPE)
            putExtra(REMINDER_ROUTE_TYPE_KEY, routeType)
            putExtra(REMINDER_ENTITY_ID_KEY, entityId)
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            reminderRequestCode(reminderId),
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, REMINDER_NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(reminderRequestCode(reminderId), notification)
        } catch (_: SecurityException) {
            // Revoked notification permission must not crash alarm delivery.
        }
    }
}
