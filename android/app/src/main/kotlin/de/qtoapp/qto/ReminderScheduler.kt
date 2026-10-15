package de.qtoapp.qto

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object ReminderScheduler {
    private const val PREFS = "mindflow_reminder_prefs"
    private const val IDS = "scheduled_reminder_ids"
    private const val SCHEDULES = "reminder_schedules"
    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun stored(context: Context): List<Map<String, Any>> {
        val array = try { JSONArray(prefs(context).getString(SCHEDULES, "[]")) }
            catch (_: Exception) { JSONArray() }
        return (0 until array.length()).mapNotNull { index ->
            val row = array.optJSONObject(index) ?: return@mapNotNull null
            row.keys().asSequence().associateWith { row.get(it) }
        }
    }

    private fun save(context: Context, rows: List<Map<*, *>>) {
        prefs(context).edit().putString(SCHEDULES,
            JSONArray(rows.map { JSONObject(it) }).toString()).commit()
    }

    fun replace(context: Context, rows: List<Map<*, *>>) {
        val oldIds = stored(context).map { it["id"].toString() } +
            prefs(context).getStringSet(IDS, emptySet()).orEmpty()
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (id in oldIds) {
            alarms.cancel(pendingIntent(context, id))
            NotificationManagerCompat.from(context).cancel(reminderRequestCode(id))
        }
        val valid = rows.filter { valid(it) }
        // Persist first: boot/time-change recovery can repeat the scheduling safely.
        save(context, valid)
        prefs(context).edit().remove(IDS).apply()
        valid.forEach { schedule(context, it) }
    }

    private fun valid(row: Map<*, *>): Boolean {
        if ((row["id"] as? String).isNullOrBlank() ||
            row["routeType"] !in listOf("task", "routine") ||
            ((row["entityId"] as? Number)?.toInt() ?: -1) < 0 ||
            (row["title"] as? String).isNullOrBlank()) return false
        if (row["mode"] == "one_shot") return row["scheduledAtMillis"] is Number
        val hour = (row["hour"] as? Number)?.toInt() ?: return false
        val minute = (row["minute"] as? Number)?.toInt() ?: return false
        return hour in 0..23 && minute in 0..59 &&
            (row["mode"] == "daily" || (row["mode"] == "weekly" &&
                ((row["weekday"] as? Number)?.toInt() ?: 0) in 1..7))
    }

    fun restore(context: Context) { stored(context).filter { valid(it) }.forEach { schedule(context, it) } }

    fun onAlarm(context: Context, id: String): Map<String, Any>? {
        val rows = stored(context)
        val row = rows.firstOrNull { it["id"] == id } ?: return null
        if (row["mode"] == "one_shot") save(context, rows.filter { it["id"] != id })
        else schedule(context, row)
        return row
    }

    private fun schedule(context: Context, row: Map<*, *>) {
        val trigger = when (row["mode"]) {
            "one_shot" -> (row["scheduledAtMillis"] as Number).toLong()
            else -> nextTriggerAtMillis((row["hour"] as Number).toInt(),
                (row["minute"] as Number).toInt(),
                if (row["mode"] == "weekly") (row["weekday"] as Number).toInt() else null)
        }
        if (trigger <= System.currentTimeMillis()) return
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        // Each repeat is computed from the local calendar, including DST changes.
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger,
            pendingIntent(context, row["id"].toString()))
    }

    private fun pendingIntent(context: Context, id: String): PendingIntent =
        PendingIntent.getBroadcast(context, reminderRequestCode(id),
            Intent(context, ReminderReceiver::class.java).putExtra(REMINDER_ID_KEY, id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun nextTriggerAtMillis(hour: Int, minute: Int, weekday: Int? = null,
                           now: Long = System.currentTimeMillis()): Long {
        val calendar = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, hour); set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        if (weekday != null) {
            val currentWeekday = ((calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7) + 1
            calendar.add(Calendar.DAY_OF_YEAR, (weekday - currentWeekday + 7) % 7)
        }
        if (calendar.timeInMillis <= now) calendar.add(Calendar.DAY_OF_YEAR, if (weekday == null) 1 else 7)
        return calendar.timeInMillis
    }
}

class ReminderRestoreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
                Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED)) {
            ReminderScheduler.restore(context)
        }
    }
}
