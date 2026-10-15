package de.qtoapp.qto

import android.content.res.Configuration
import java.util.Locale

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat

class AiBackgroundDrainService : Service() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var deadlineAtMillis: Long? = null
    private var activeRequestId: String? = null
    private var stopping = false
    private val deadlineRunnable = Runnable {
        handleTimeout("app_deadline_elapsed")
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopNow()
            }

            ACTION_START,
            ACTION_UPDATE -> {
                activeRequestId = intent.getStringExtra(EXTRA_REQUEST_ID)
                val requestedDeadline = intent.getLongExtra(
                    EXTRA_DEADLINE_EPOCH_MILLIS,
                    0L
                )
                if (requestedDeadline > 0L) {
                    deadlineAtMillis = deadlineAtMillis?.let { current ->
                        minOf(current, requestedDeadline)
                    } ?: requestedDeadline
                }
                try {
                    val notification = buildNotification(intent)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        startForeground(
                            NOTIFICATION_ID,
                            notification,
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE
                        )
                    } else {
                        startForeground(NOTIFICATION_ID, notification)
                    }
                    scheduleDeadline()
                    emitServiceEvent(
                        if (intent.action == ACTION_START) EVENT_STARTED else EVENT_UPDATED,
                        activeRequestId,
                        null
                    )
                } catch (error: RuntimeException) {
                    emitServiceEvent(
                        EVENT_FAILED,
                        activeRequestId,
                        error.javaClass.simpleName
                    )
                    stopNow()
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int) {
        handleTimeout("android_short_service_timeout")
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        handleTimeout("android_foreground_service_timeout")
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(deadlineRunnable)
        super.onDestroy()
    }

    private fun scheduleDeadline() {
        mainHandler.removeCallbacks(deadlineRunnable)
        val deadline = deadlineAtMillis ?: return
        val delayMillis = (deadline - System.currentTimeMillis()).coerceAtLeast(0L)
        mainHandler.postDelayed(deadlineRunnable, delayMillis)
    }

    private fun handleTimeout(reason: String) {
        if (stopping) {
            return
        }
        emitServiceEvent(EVENT_TIMEOUT, activeRequestId, reason)
        stopNow()
    }

    private fun stopNow() {
        if (stopping) {
            return
        }
        stopping = true
        mainHandler.removeCallbacks(deadlineRunnable)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun buildNotification(intent: Intent): Notification {
        val maxTotalNotes = intent.getIntExtra(EXTRA_MAX_TOTAL_NOTES, 3)
        val queuedCount = intent.getIntExtra(EXTRA_QUEUED_COUNT, 0)
        val activeCount = intent.getIntExtra(EXTRA_ACTIVE_COUNT, 0)
        val queuePaused = intent.getBooleanExtra(EXTRA_QUEUE_PAUSED, false)
        val stopReason = intent.getStringExtra(EXTRA_STOP_REASON)?.trim().orEmpty()

        val configuration = Configuration(resources.configuration).apply {
            setLocale(Locale.forLanguageTag(intent.getStringExtra("locale") ?: "en"))
        }
        val text = createConfigurationContext(configuration)
        createNotificationChannel(text)
        val body = when {
            activeCount > 0 && queuedCount > 0 -> text.getString(R.string.qto_background_many_active, maxTotalNotes)
            activeCount > 0 -> text.getString(R.string.qto_background_active)
            queuePaused -> text.getString(R.string.qto_background_paused)
            stopReason.isNotEmpty() -> text.getString(R.string.qto_background_wrapping)
            queuedCount > 0 -> text.getString(R.string.qto_background_queued, maxTotalNotes)
            else -> text.getString(R.string.qto_background_default)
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
            .setContentTitle(text.getString(R.string.qto_background_title))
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
                text.getString(R.string.qto_background_pause),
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

    private fun createNotificationChannel(text: Context = this) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL_ID,
            text.getString(R.string.qto_background_channel),
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = text.getString(R.string.qto_background_channel_description)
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
        const val EXTRA_REQUEST_ID = "requestId"
        const val EXTRA_DEADLINE_EPOCH_MILLIS = "deadlineEpochMillis"
        const val EXTRA_NOTIFICATION_ACTION = "backgroundDrainAction"

        const val EVENT_STARTED = "started"
        const val EVENT_UPDATED = "updated"
        const val EVENT_FAILED = "failed"
        const val EVENT_TIMEOUT = "timeout"

        @Volatile
        var serviceEventListener: ((String, String?, String?) -> Unit)? = null

        private fun emitServiceEvent(
            event: String,
            requestId: String?,
            reason: String?
        ) {
            serviceEventListener?.invoke(event, requestId, reason)
        }

        fun startOrUpdate(
            context: Context,
            action: String,
            payload: Map<*, *>,
            requestId: String
        ) {
            val intent = Intent(context, AiBackgroundDrainService::class.java).apply {
                this.action = action
                putExtra(EXTRA_REQUEST_ID, requestId)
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
                putExtra("locale", payload["locale"]?.toString() ?: "en")
                putExtra(
                    EXTRA_DEADLINE_EPOCH_MILLIS,
                    (payload[EXTRA_DEADLINE_EPOCH_MILLIS] as? Number)?.toLong() ?: 0L
                )
            }
            if (action == ACTION_START && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AiBackgroundDrainService::class.java))
        }
    }
}
