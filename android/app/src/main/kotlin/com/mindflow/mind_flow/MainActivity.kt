package com.mindflow.mind_flow

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.CalendarContract
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.Calendar
import java.util.UUID

class MainActivity : FlutterActivity() {
    private data class PendingBackgroundServiceResult(
        val result: MethodChannel.Result,
        val timeout: Runnable
    )

    private val calendarChannel = "mindflow/calendar_handoff"
    private val notificationsChannelName = "mindflow/ai_notifications"
    private val reminderChannelName = "mindflow/reminder_notifications"
    private val backgroundAiServiceChannelName = "mindflow/background_ai_service"
    private val shareChannelName = "mindflow/platform_share"
    private val notePhotoTextChannelName = "mindflow/note_photo_text_extractor"
    private val voiceRecognitionChannelName = "mindflow/voice_recognition"
    private val bundledModelAssetChannelName = "mindflow/bundled_model_assets"
    private val notificationChannelId = "mindflow_ai_reviews"
    private val reminderPreferencesName = "mindflow_reminder_prefs"
    private val reminderPreferencesKey = "scheduled_reminder_ids"
    private val notificationPermissionRequestCode = 4207
    private val notificationIntentType = "ai_review"
    private val notificationTypeKey = "mindflow_notification_type"
    private val notificationJobIdKey = "mindflow_job_id"
    private val notificationNoteIdKey = "mindflow_note_id"
    private val notificationRevisionKey = "mindflow_note_revision"
    private val backgroundServiceResultHandler = Handler(Looper.getMainLooper())
    private val pendingBackgroundServiceResults =
        mutableMapOf<String, PendingBackgroundServiceResult>()

    private var notificationsChannel: MethodChannel? = null
    private var reminderChannel: MethodChannel? = null
    private var backgroundAiServiceChannel: MethodChannel? = null
    private var initialNotificationPayload: Map<String, Any>? = null
    private var initialReminderPayload: Map<String, Any>? = null
    private var initialBackgroundDrainActionPayload: Map<String, Any>? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val thermalGuardBridge by lazy { ThermalGuardBridge(this) }
    private val managedModelDownloadBridge by lazy { ManagedModelDownloadBridge(this) }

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

        notificationsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notificationsChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "initializeNotifications" -> {
                        createNotificationChannel()
                        initialNotificationPayload = extractNotificationPayload(intent)
                        result.success(null)
                    }

                    "requestPermissionIfNeeded" -> requestNotificationPermissionIfNeeded(result)
                    "showAiReviewNotification" ->
                        showAiReviewNotification(call.arguments as? Map<*, *>, result)

                    "cancelAiReviewNotification" ->
                        cancelAiReviewNotification(call.arguments as? Map<*, *>, result)

                    "consumeInitialNotificationPayload" -> {
                        result.success(initialNotificationPayload)
                        initialNotificationPayload = null
                    }

                    else -> result.notImplemented()
                }
            }
        }

        reminderChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            reminderChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "initializeReminders" -> {
                        createReminderNotificationChannel()
                        initialReminderPayload = extractReminderPayload(intent)
                        result.success(null)
                    }

                    "requestPermissionIfNeeded" -> requestNotificationPermissionIfNeeded(result)
                    "replaceReminderSchedules" ->
                        replaceReminderSchedules(call.arguments as? Map<*, *>, result)

                    "consumeInitialReminderPayload" -> {
                        result.success(initialReminderPayload)
                        initialReminderPayload = null
                    }

                    else -> result.notImplemented()
                }
            }
        }

        backgroundAiServiceChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            backgroundAiServiceChannelName
        ).also { channel ->
            AiBackgroundDrainService.serviceEventListener =
                { event, requestId, reason ->
                    runOnUiThread {
                        handleBackgroundDrainServiceEvent(
                            event,
                            requestId,
                            reason
                        )
                    }
                }
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "initializeBackgroundDrainService" -> {
                        initialBackgroundDrainActionPayload =
                            extractBackgroundDrainActionPayload(intent)
                        result.success(null)
                    }

                    "startBackgroundDrainNotification" -> {
                        val arguments = call.arguments as? Map<*, *>
                        if (arguments == null) {
                            result.error(
                                "invalid_args",
                                "Background drain notification payload is required.",
                                null
                            )
                            return@setMethodCallHandler
                        }
                        startBackgroundDrainService(
                            arguments,
                            AiBackgroundDrainService.ACTION_START,
                            result
                        )
                    }

                    "updateBackgroundDrainNotification" -> {
                        val arguments = call.arguments as? Map<*, *>
                        if (arguments == null) {
                            result.error(
                                "invalid_args",
                                "Background drain notification payload is required.",
                                null
                            )
                            return@setMethodCallHandler
                        }
                        startBackgroundDrainService(
                            arguments,
                            AiBackgroundDrainService.ACTION_UPDATE,
                            result
                        )
                    }

                    "stopBackgroundDrainNotification" -> {
                        AiBackgroundDrainService.stop(applicationContext)
                        result.success(true)
                    }

                    "consumeInitialBackgroundDrainAction" -> {
                        result.success(initialBackgroundDrainActionPayload)
                        initialBackgroundDrainActionPayload = null
                    }

                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            shareChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFile" -> shareFile(call.arguments as? Map<*, *>, result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notePhotoTextChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "extractTextFromImages" ->
                    extractTextFromImages(call.arguments as? Map<*, *>, result)

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            voiceRecognitionChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isOnDeviceRecognitionAvailable" -> {
                    val available = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        SpeechRecognizer.isOnDeviceRecognitionAvailable(applicationContext)
                    result.success(available)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            bundledModelAssetChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "copyBundledAssetToFile" ->
                    copyBundledAssetToFile(call.arguments as? Map<*, *>, result)

                else -> result.notImplemented()
            }
        }

        thermalGuardBridge.configure(flutterEngine)
        managedModelDownloadBridge.configure(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractNotificationPayload(intent)?.let { payload ->
            initialNotificationPayload = payload
            notificationsChannel?.invokeMethod("onNotificationTapped", payload)
        }
        extractReminderPayload(intent)?.let { payload ->
            initialReminderPayload = payload
            reminderChannel?.invokeMethod("onReminderTapped", payload)
        }
        extractBackgroundDrainActionPayload(intent)?.let { payload ->
            initialBackgroundDrainActionPayload = payload
            backgroundAiServiceChannel?.invokeMethod("onBackgroundDrainAction", payload)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == notificationPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.first() == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        AiBackgroundDrainService.serviceEventListener = null
        pendingBackgroundServiceResults.values.forEach { pending ->
            backgroundServiceResultHandler.removeCallbacks(pending.timeout)
            pending.result.error(
                "activity_destroyed",
                "Background service confirmation was interrupted.",
                null
            )
        }
        pendingBackgroundServiceResults.clear()
        thermalGuardBridge.dispose()
        super.onDestroy()
    }

    private fun startBackgroundDrainService(
        arguments: Map<*, *>,
        action: String,
        result: MethodChannel.Result
    ) {
        if (action == AiBackgroundDrainService.ACTION_START &&
            (!NotificationManagerCompat.from(this).areNotificationsEnabled() ||
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) != PackageManager.PERMISSION_GRANTED))
        ) {
            result.error(
                "notification_permission_denied",
                "Background note completion needs notification permission.",
                null
            )
            return
        }

        val requestId = UUID.randomUUID().toString()
        val timeout = Runnable {
            val pending = pendingBackgroundServiceResults.remove(requestId)
                ?: return@Runnable
            pending.result.error(
                "service_confirmation_timeout",
                "Android did not confirm the background service in time.",
                null
            )
            AiBackgroundDrainService.stop(applicationContext)
        }
        pendingBackgroundServiceResults[requestId] =
            PendingBackgroundServiceResult(result, timeout)
        backgroundServiceResultHandler.postDelayed(timeout, 5_000L)

        try {
            AiBackgroundDrainService.startOrUpdate(
                applicationContext,
                action,
                arguments,
                requestId
            )
        } catch (error: RuntimeException) {
            val pending = pendingBackgroundServiceResults.remove(requestId)
            if (pending != null) {
                backgroundServiceResultHandler.removeCallbacks(pending.timeout)
                pending.result.error(
                    when (error.javaClass.simpleName) {
                        "ForegroundServiceStartNotAllowedException" ->
                            "foreground_service_start_not_allowed"
                        "SecurityException" -> "foreground_service_security_error"
                        else -> "foreground_service_start_failed"
                    },
                    "Android refused background note completion.",
                    null
                )
            }
        }
    }

    private fun handleBackgroundDrainServiceEvent(
        event: String,
        requestId: String?,
        reason: String?
    ) {
        if (requestId != null) {
            val pending = pendingBackgroundServiceResults.remove(requestId)
            if (pending != null) {
                backgroundServiceResultHandler.removeCallbacks(pending.timeout)
                if (event == AiBackgroundDrainService.EVENT_STARTED ||
                    event == AiBackgroundDrainService.EVENT_UPDATED
                ) {
                    pending.result.success(
                        mapOf(
                            "confirmed" to true,
                            "code" to event
                        )
                    )
                } else {
                    pending.result.error(
                        "foreground_service_$event",
                        "Android could not keep background note completion active.",
                        null
                    )
                }
            }
        }

        if (event != AiBackgroundDrainService.EVENT_TIMEOUT &&
            event != AiBackgroundDrainService.EVENT_FAILED
        ) {
            return
        }
        val payload = mapOf<String, Any>(
            "action" to "timeout",
            "reason" to (reason ?: event)
        )
        initialBackgroundDrainActionPayload = payload
        backgroundAiServiceChannel?.invokeMethod(
            "onBackgroundDrainAction",
            payload
        )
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
        val isAllDay = arguments?.get("isAllDay") as? Boolean ?: false
        val resolvedStart = startAt ?: System.currentTimeMillis()
        val resolvedEnd = endAt ?: if (isAllDay) {
            resolvedStart + 24 * 60 * 60 * 1000
        } else {
            resolvedStart + 60 * 60 * 1000
        }

        val intent = Intent(Intent.ACTION_INSERT).apply {
            data = CalendarContract.Events.CONTENT_URI
            putExtra(CalendarContract.Events.TITLE, title)
            putExtra(CalendarContract.Events.DESCRIPTION, description)
            putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, resolvedStart)
            putExtra(CalendarContract.EXTRA_EVENT_END_TIME, resolvedEnd)
            putExtra(CalendarContract.EXTRA_EVENT_ALL_DAY, isAllDay)
        }

        if (intent.resolveActivity(packageManager) == null) {
            result.success(
                mapOf(
                    "editorOpened" to false,
                    "saveVerified" to false,
                    "reason" to "calendar_unavailable"
                )
            )
            return
        }

        try {
            startActivity(intent)
            result.success(
                mapOf(
                    "editorOpened" to true,
                    "saveVerified" to false,
                    "reason" to "editor_opened_save_unverified"
                )
            )
        } catch (error: ActivityNotFoundException) {
            result.success(
                mapOf(
                    "editorOpened" to false,
                    "saveVerified" to false,
                    "reason" to "calendar_unavailable"
                )
            )
        }
    }

    private fun requestNotificationPermissionIfNeeded(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        if (isNotificationPermissionGranted()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("busy", "A notification permission request is already pending.", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequestCode
        )
    }

    private fun showAiReviewNotification(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val jobId = (arguments?.get("jobId") as? Number)?.toInt() ?: -1
        val noteId = (arguments?.get("noteId") as? Number)?.toInt() ?: -1
        val noteRevision = (arguments?.get("noteRevision") as? Number)?.toInt() ?: -1
        val title = arguments?.get("title")?.toString()?.trim().orEmpty()
        val body = arguments?.get("body")?.toString()?.trim().orEmpty()

        if (jobId < 0 || noteId < 0 || noteRevision < 0 || title.isEmpty()) {
            result.error("invalid_args", "Notification payload is incomplete.", null)
            return
        }
        if (!isNotificationPermissionGranted()) {
            result.success(false)
            return
        }

        createNotificationChannel()

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(notificationTypeKey, notificationIntentType)
            putExtra(notificationJobIdKey, jobId)
            putExtra(notificationNoteIdKey, noteId)
            putExtra(notificationRevisionKey, noteRevision)
        }
        val pendingIntent = android.app.PendingIntent.getActivity(
            this,
            jobId,
            launchIntent,
            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, notificationChannelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        NotificationManagerCompat.from(this).notify(jobId, notification)
        result.success(true)
    }

    private fun cancelAiReviewNotification(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val jobId = (arguments?.get("jobId") as? Number)?.toInt() ?: -1
        if (jobId < 0) {
            result.error("invalid_args", "A valid jobId is required.", null)
            return
        }
        NotificationManagerCompat.from(this).cancel(jobId)
        result.success(true)
    }

    private fun replaceReminderSchedules(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val rawReminders = arguments?.get("reminders") as? List<*> ?: emptyList<Any>()
        cancelAllReminderSchedules()

        val scheduledIds = mutableSetOf<String>()
        for (rawReminder in rawReminders) {
            val reminder = rawReminder as? Map<*, *> ?: continue
            val reminderId = reminder["id"]?.toString()?.trim().orEmpty()
            if (reminderId.isEmpty()) {
                continue
            }
            if (scheduleReminder(reminder)) {
                scheduledIds.add(reminderId)
            }
        }

        reminderPreferences().edit()
            .putStringSet(reminderPreferencesKey, scheduledIds)
            .apply()
        result.success(true)
    }

    private fun scheduleReminder(reminder: Map<*, *>): Boolean {
        val reminderId = reminder["id"]?.toString()?.trim().orEmpty()
        val routeType = reminder["routeType"]?.toString()?.trim().orEmpty()
        val entityId = (reminder["entityId"] as? Number)?.toInt() ?: -1
        val title = reminder["title"]?.toString()?.trim().orEmpty()
        val body = reminder["body"]?.toString()?.trim().orEmpty()
        val mode = reminder["mode"]?.toString()?.trim().orEmpty()
        if (reminderId.isEmpty() || routeType.isEmpty() || entityId < 0 || title.isEmpty()) {
            return false
        }

        val pendingIntent = buildReminderPendingIntent(
            reminderId = reminderId,
            routeType = routeType,
            entityId = entityId,
            title = title,
            body = body.ifEmpty { "Reminder" }
        )
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return false

        when (mode) {
            "one_shot" -> {
                val triggerAtMillis = (reminder["scheduledAtMillis"] as? Number)?.toLong()
                    ?: return false
                if (triggerAtMillis <= System.currentTimeMillis()) {
                    return false
                }
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
                return true
            }

            "daily" -> {
                val hour = (reminder["hour"] as? Number)?.toInt() ?: return false
                val minute = (reminder["minute"] as? Number)?.toInt() ?: return false
                val triggerAtMillis = nextTriggerAtMillis(hour, minute)
                alarmManager.setRepeating(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    AlarmManager.INTERVAL_DAY,
                    pendingIntent
                )
                return true
            }

            "weekly" -> {
                val hour = (reminder["hour"] as? Number)?.toInt() ?: return false
                val minute = (reminder["minute"] as? Number)?.toInt() ?: return false
                val weekday = (reminder["weekday"] as? Number)?.toInt() ?: return false
                val triggerAtMillis = nextTriggerAtMillis(hour, minute, weekday)
                alarmManager.setRepeating(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    AlarmManager.INTERVAL_DAY * 7,
                    pendingIntent
                )
                return true
            }

            else -> return false
        }
    }

    private fun cancelAllReminderSchedules() {
        val scheduledIds = reminderPreferences()
            .getStringSet(reminderPreferencesKey, emptySet())
            .orEmpty()
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (reminderId in scheduledIds) {
            alarmManager?.cancel(buildReminderPendingIntent(reminderId))
            NotificationManagerCompat.from(this).cancel(reminderRequestCode(reminderId))
        }
        reminderPreferences().edit().remove(reminderPreferencesKey).apply()
    }

    private fun buildReminderPendingIntent(
        reminderId: String,
        routeType: String = "",
        entityId: Int = -1,
        title: String = "",
        body: String = ""
    ): PendingIntent {
        val broadcastIntent = Intent(this, ReminderReceiver::class.java).apply {
            putExtra(REMINDER_ID_KEY, reminderId)
            if (routeType.isNotEmpty()) {
                putExtra(REMINDER_ROUTE_TYPE_KEY, routeType)
            }
            if (entityId >= 0) {
                putExtra(REMINDER_ENTITY_ID_KEY, entityId)
            }
            if (title.isNotEmpty()) {
                putExtra(REMINDER_TITLE_KEY, title)
            }
            if (body.isNotEmpty()) {
                putExtra(REMINDER_BODY_KEY, body)
            }
        }
        return PendingIntent.getBroadcast(
            this,
            reminderRequestCode(reminderId),
            broadcastIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun nextTriggerAtMillis(
        hour: Int,
        minute: Int,
        weekday: Int? = null
    ): Long {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
        }

        if (weekday != null) {
            calendar.set(Calendar.DAY_OF_WEEK, toAndroidDayOfWeek(weekday))
            if (calendar.timeInMillis <= System.currentTimeMillis()) {
                calendar.add(Calendar.DAY_OF_YEAR, 7)
            }
            return calendar.timeInMillis
        }

        if (calendar.timeInMillis <= System.currentTimeMillis()) {
            calendar.add(Calendar.DAY_OF_YEAR, 1)
        }
        return calendar.timeInMillis
    }

    private fun toAndroidDayOfWeek(weekday: Int): Int {
        return when (weekday) {
            1 -> Calendar.MONDAY
            2 -> Calendar.TUESDAY
            3 -> Calendar.WEDNESDAY
            4 -> Calendar.THURSDAY
            5 -> Calendar.FRIDAY
            6 -> Calendar.SATURDAY
            7 -> Calendar.SUNDAY
            else -> Calendar.MONDAY
        }
    }

    private fun extractReminderPayload(intent: Intent?): Map<String, Any>? {
        if (intent?.getStringExtra(MIND_FLOW_NOTIFICATION_TYPE_KEY) != REMINDER_NOTIFICATION_TYPE) {
            return null
        }
        val routeType = intent.getStringExtra(REMINDER_ROUTE_TYPE_KEY)?.trim().orEmpty()
        val entityId = intent.getIntExtra(REMINDER_ENTITY_ID_KEY, -1)
        if (routeType.isEmpty() || entityId < 0) {
            return null
        }
        return mapOf(
            "routeType" to routeType,
            "entityId" to entityId
        )
    }

    private fun extractBackgroundDrainActionPayload(intent: Intent?): Map<String, Any>? {
        val action = intent?.getStringExtra(AiBackgroundDrainService.EXTRA_NOTIFICATION_ACTION)
            ?.trim()
            .orEmpty()
        if (action.isEmpty()) {
            return null
        }
        return mapOf("action" to action)
    }

    private fun reminderPreferences() = getSharedPreferences(
        reminderPreferencesName,
        Context.MODE_PRIVATE
    )

    private fun shareFile(arguments: Map<*, *>?, result: MethodChannel.Result) {
        val filePath = arguments?.get("filePath")?.toString()?.trim().orEmpty()
        if (filePath.isEmpty()) {
            result.error("invalid_path", "File path is required.", null)
            return
        }
        val file = File(filePath)
        if (!file.exists()) {
            result.error("missing_file", "The requested file does not exist.", null)
            return
        }

        val mimeType = arguments?.get("mimeType")?.toString()?.trim().orEmpty()
            .ifEmpty { "application/octet-stream" }
        val subject = arguments?.get("subject")?.toString()
        val text = arguments?.get("text")?.toString()
        val chooserTitle = arguments?.get("chooserTitle")?.toString()
            ?: "Share"

        try {
            val shareableFile = copyFileToShareCache(file)
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                shareableFile
            )
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, contentUri)
                clipData = ClipData.newUri(contentResolver, shareableFile.name, contentUri)
                if (!subject.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_SUBJECT, subject)
                }
                if (!text.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val resolvedActivities = packageManager.queryIntentActivities(
                shareIntent,
                PackageManager.MATCH_DEFAULT_ONLY
            )
            if (resolvedActivities.isEmpty()) {
                result.success(
                    mapOf(
                        "shared" to false,
                        "reason" to "no_share_targets"
                    )
                )
                return
            }
            for (activityInfo in resolvedActivities) {
                grantUriPermission(
                    activityInfo.activityInfo.packageName,
                    contentUri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            }
            startActivity(Intent.createChooser(shareIntent, chooserTitle))
            result.success(
                mapOf(
                    "shared" to true,
                    "reason" to "chooser_opened"
                )
            )
        } catch (error: ActivityNotFoundException) {
            result.success(
                mapOf(
                    "shared" to false,
                    "reason" to "activity_not_found",
                    "detail" to (error.localizedMessage ?: "No share activity found.")
                )
            )
        } catch (error: SecurityException) {
            result.success(
                mapOf(
                    "shared" to false,
                    "reason" to "security_exception",
                    "detail" to (error.localizedMessage ?: "URI permission grant failed.")
                )
            )
        } catch (error: IOException) {
            result.success(
                mapOf(
                    "shared" to false,
                    "reason" to "io_exception",
                    "detail" to (error.localizedMessage ?: "Share copy failed.")
                )
            )
        }
    }

    @Throws(IOException::class)
    private fun copyFileToShareCache(sourceFile: File): File {
        val sharedDirectory = File(cacheDir, "shared_exports")
        if (!sharedDirectory.exists()) {
            sharedDirectory.mkdirs()
        }
        val targetFile = File(sharedDirectory, sourceFile.name)
        sourceFile.copyTo(targetFile, overwrite = true)
        return targetFile
    }

    private fun extractTextFromImages(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val paths = (arguments?.get("paths") as? List<*>)
            .orEmpty()
            .mapNotNull { item ->
                item?.toString()?.trim()?.takeIf { it.isNotEmpty() }
            }
            .distinct()

        if (paths.isEmpty()) {
            result.success(emptyList<Map<String, String>>())
            return
        }

        Thread {
            val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            try {
                val extracted = mutableListOf<Map<String, String>>()
                for (path in paths) {
                    val file = File(path)
                    if (!file.exists()) {
                        continue
                    }

                    try {
                        val image = InputImage.fromFilePath(
                            applicationContext,
                            Uri.fromFile(file)
                        )
                        val visionText = Tasks.await(recognizer.process(image))
                        val text = visionText.text.trim()
                        if (text.isEmpty()) {
                            continue
                        }
                        extracted.add(
                            mapOf(
                                "filePath" to path,
                                "fileName" to file.name,
                                "text" to text
                            )
                        )
                    } catch (_: Exception) {
                        // Skip unreadable images so one bad attachment does not
                        // block OCR for the rest of the note.
                    }
                }

                runOnUiThread {
                    result.success(extracted)
                }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "ocr_failed",
                        error.localizedMessage ?: "Failed to extract text from note photos.",
                        null
                    )
                }
            } finally {
                recognizer.close()
            }
        }.start()
    }

    private fun copyBundledAssetToFile(
        arguments: Map<*, *>?,
        result: MethodChannel.Result
    ) {
        val assetPath = arguments?.get("assetPath")?.toString()?.trim().orEmpty()
        val targetPath = arguments?.get("targetPath")?.toString()?.trim().orEmpty()
        if (assetPath.isEmpty() || targetPath.isEmpty()) {
            result.error("invalid_args", "assetPath and targetPath are required.", null)
            return
        }

        Thread {
            try {
                val outputFile = File(targetPath)
                outputFile.parentFile?.mkdirs()
                val flutterAssetPath = "flutter_assets/$assetPath"
                assets.open(flutterAssetPath).use { input ->
                    outputFile.outputStream().use { output ->
                        input.copyTo(output, bufferSize = 1024 * 1024)
                    }
                }
                runOnUiThread {
                    result.success(outputFile.absolutePath)
                }
            } catch (error: IOException) {
                runOnUiThread {
                    result.error(
                        "asset_copy_failed",
                        error.localizedMessage ?: "Failed to copy bundled model asset.",
                        null
                    )
                }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error(
                        "asset_copy_failed",
                        error.localizedMessage ?: "Failed to prepare bundled model asset.",
                        null
                    )
                }
            }
        }.start()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val channel = NotificationChannel(
            notificationChannelId,
            "AI Review",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Local notifications for AI note reviews that need confirmation."
        }
        val manager = getSystemService(NotificationManager::class.java)
        manager?.createNotificationChannel(channel)
    }

    private fun createReminderNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val channel = NotificationChannel(
            REMINDER_NOTIFICATION_CHANNEL_ID,
            "Task and Routine Reminders",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Local reminders for scheduled tasks and routines."
        }
        val manager = getSystemService(NotificationManager::class.java)
        manager?.createNotificationChannel(channel)
    }

    private fun isNotificationPermissionGranted(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
    }

    private fun extractNotificationPayload(intent: Intent?): Map<String, Any>? {
        if (intent?.getStringExtra(notificationTypeKey) != notificationIntentType) {
            return null
        }
        val jobId = intent.getIntExtra(notificationJobIdKey, -1)
        val noteId = intent.getIntExtra(notificationNoteIdKey, -1)
        val noteRevision = intent.getIntExtra(notificationRevisionKey, -1)
        if (jobId < 0 || noteId < 0 || noteRevision < 0) {
            return null
        }
        return mapOf(
            "jobId" to jobId,
            "noteId" to noteId,
            "noteRevision" to noteRevision
        )
    }
}
