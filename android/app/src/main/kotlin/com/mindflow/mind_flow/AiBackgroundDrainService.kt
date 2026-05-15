package com.mindflow.mind_flow

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

class AiBackgroundDrainService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }

            ACTION_START,
            ACTION_UPDATE -> {
                val notification = buildNotification(intent)
                startForeground(NOTIFICATION_ID, notification)
            }
        }
        return START_NOT_STICKY
    }

    private fun buildNotification(intent: Intent): Notification {
        val maxTotalNotes = intent.getIntExtra(EXTRA_MAX_TOTAL_NOTES, 3)
        val queuedCount = intent.getIntExtra(EXTRA_QUEUED_COUNT, 0)
        val activeCount = intent.getIntExtra(EXTRA_ACTIVE_COUNT, 0)
        val queuePaused = intent.getBooleanExtra(EXTRA_QUEUE_PAUSED, false)
        val stopReason = intent.getStringExtra(EXTRA_STOP_REASON)?.trim().orEmpty()

        val body = when {
            activeCount > 0 && queuedCount > 0 ->
                "Finishing note AI in the background. Up to $maxTotalNotes notes may complete."

            activeCount > 0 ->
                "Finishing your current note AI in the background."

            queuePaused ->
                "Background note AI is paused and waiting to continue."

            stopReason.isNotEmpty() ->
                "Background note AI is wrapping up after $stopReason."

            queuedCount > 0 ->
                "Finishing up to $maxTotalNotes notes in the background."

            else ->
                "Finishing your notes in the background."
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            REQUEST_OPEN_APP,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("QtO is finishing your notes")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(contentIntent)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .addAction(
                0,
                "Pause",
                buildActionPendingIntent(ACTION_NOTIFICATION_PAUSE, REQUEST_PAUSE)
            )
            .addAction(
                0,
                "Stop",
                buildActionPendingIntent(ACTION_NOTIFICATION_STOP, REQUEST_STOP)
            )
            .build()
    }

    private fun buildActionPendingIntent(
        action: String,
        requestCode: Int
    ): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIFICATION_ACTION, action)
        }
        return PendingIntent.getActivity(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL_ID,
            "Background note completion",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Short-lived notification while QtO finishes note AI in the background."
        }
        val manager = getSystemService(NotificationManager::class.java)
        manager?.createNotificationChannel(channel)
    }

    companion object {
        const val NOTIFICATION_CHANNEL_ID = "mindflow_background_note_drain"
        private const val NOTIFICATION_ID = 42091
        private const val REQUEST_OPEN_APP = 42092
        private const val REQUEST_PAUSE = 42093
        private const val REQUEST_STOP = 42094

        const val ACTION_START = "mindflow.background_ai_service.START"
        const val ACTION_UPDATE = "mindflow.background_ai_service.UPDATE"
        const val ACTION_STOP = "mindflow.background_ai_service.STOP"
        const val ACTION_NOTIFICATION_PAUSE = "pause"
        const val ACTION_NOTIFICATION_STOP = "stop"

        const val EXTRA_REASON = "reason"
        const val EXTRA_MAX_TOTAL_NOTES = "maxTotalNotes"
        const val EXTRA_REMAINING_ADDITIONAL_STARTS = "remainingAdditionalStarts"
        const val EXTRA_QUEUED_COUNT = "queuedCount"
        const val EXTRA_ACTIVE_COUNT = "activeCount"
        const val EXTRA_QUEUE_PAUSED = "queuePaused"
        const val EXTRA_ACTIVE_NOTE_ID = "activeNoteId"
        const val EXTRA_STOP_REASON = "stopReason"
        const val EXTRA_NOTIFICATION_ACTION = "backgroundDrainAction"

        fun startOrUpdate(
            context: Context,
            action: String,
            payload: Map<*, *>
        ) {
            val intent = Intent(context, AiBackgroundDrainService::class.java).apply {
                this.action = action
                putExtra(EXTRA_REASON, payload[EXTRA_REASON]?.toString())
                putExtra(
                    EXTRA_MAX_TOTAL_NOTES,
                    (payload[EXTRA_MAX_TOTAL_NOTES] as? Number)?.toInt() ?: 3
                )
                putExtra(
                    EXTRA_REMAINING_ADDITIONAL_STARTS,
                    (payload[EXTRA_REMAINING_ADDITIONAL_STARTS] as? Number)?.toInt() ?: 0
                )
                putExtra(
                    EXTRA_QUEUED_COUNT,
                    (payload[EXTRA_QUEUED_COUNT] as? Number)?.toInt() ?: 0
                )
                putExtra(
                    EXTRA_ACTIVE_COUNT,
                    (payload[EXTRA_ACTIVE_COUNT] as? Number)?.toInt() ?: 0
                )
                putExtra(
                    EXTRA_QUEUE_PAUSED,
                    payload[EXTRA_QUEUE_PAUSED] as? Boolean ?: false
                )
                putExtra(
                    EXTRA_ACTIVE_NOTE_ID,
                    (payload[EXTRA_ACTIVE_NOTE_ID] as? Number)?.toInt() ?: -1
                )
                putExtra(EXTRA_STOP_REASON, payload[EXTRA_STOP_REASON]?.toString())
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, AiBackgroundDrainService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }
    }
}
