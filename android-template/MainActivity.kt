package com.mahmudjon.consist

import android.content.ComponentName
import android.content.ContentValues
import android.content.Intent
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.media.AudioAttributes
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import java.io.File
import android.content.pm.PackageManager
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.media.Ringtone
import android.media.RingtoneManager
import android.util.Log
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.mahmudjon.consist/app_icon"
    private val jsonPickerRequestCode = 9401
    private val focusSoundPickerRequestCode = 9402
    private val notificationSoundPickerRequestCode = 9406
    private var pendingFocusSoundResult: MethodChannel.Result? = null
    private var pendingNotificationSoundResult: MethodChannel.Result? = null
    private var pendingJsonPickerResult: MethodChannel.Result? = null
    private var focusRingtone: Ringtone? = null
    private var notificationPreviewRingtone: Ringtone? = null

    private val aliases = linkedMapOf(
        "default" to "com.mahmudjon.consist.MainActivityDefault",
        "aura" to "com.mahmudjon.consist.MainActivityAura",
        "cube" to "com.mahmudjon.consist.MainActivityCube",
        "lunar" to "com.mahmudjon.consist.MainActivityLunar",
        "crystal" to "com.mahmudjon.consist.MainActivityCrystal",
        "nova" to "com.mahmudjon.consist.MainActivityNova",
        "eclipse" to "com.mahmudjon.consist.MainActivityEclipse"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mahmudjon.consist/backup"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickJsonBackup" -> {
                    if (pendingJsonPickerResult != null) {
                        result.error("PICKER_BUSY", "A file picker is already open.", null)
                    } else {
                        pendingJsonPickerResult = result
                        try {
                            val english = call.argument<Boolean>("english") ?: false
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                putExtra(Intent.EXTRA_TITLE, if (english) "Select Consist backup" else "Выбрать резервную копию Consist")
                                type = "application/json"
                                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/json"))
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivityForResult(intent, jsonPickerRequestCode)
                        } catch (error: Exception) {
                            pendingJsonPickerResult = null
                            result.error("JSON_PICKER_FAILED", error.message, null)
                        }
                    }
                }
                "ensureJsonExtension" -> {
                    val location = call.argument<String>("uri")
                    if (location.isNullOrBlank()) {
                        result.error("INVALID_URI", "Backup location is missing.", null)
                    } else {
                        try {
                            result.success(ensureJsonExtension(location))
                        } catch (error: Exception) {
                            result.error("JSON_EXTENSION_FAILED", error.message ?: "Could not append .json.", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCurrentIcon" -> result.success(getCurrentIcon())

                "startFocusAlarm" -> {
                    val sound = call.argument<String>("sound") ?: "alarm"
                    val customUri = call.argument<String>("customUri")
                    val english = call.argument<Boolean>("english") ?: false
                    startFocusAlarm(sound, customUri, showNotification = true, english = english)
                    result.success(true)
                }

                "startFocusCountdown" -> {
                    val seconds = (call.argument<Int>("seconds") ?: 0).coerceAtLeast(0)
                    val taskId = call.argument<String>("taskId") ?: ""
                    val taskTitle = call.argument<String>("taskTitle") ?: ""
                    val english = call.argument<Boolean>("english") ?: false
                    val serviceIntent = Intent(this, FocusTimerService::class.java).apply {
                        action = FocusTimerService.ACTION_START
                        putExtra(FocusTimerService.EXTRA_SECONDS, seconds)
                        putExtra(FocusTimerService.EXTRA_DURATION, call.argument<Int>("duration") ?: seconds)
                        putExtra(FocusTimerService.EXTRA_TASK_ID, taskId)
                        putExtra(FocusTimerService.EXTRA_TASK_TITLE, taskTitle)
                        putExtra(FocusTimerService.EXTRA_ENGLISH, english)
                    }
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                        startForegroundService(serviceIntent)
                    } else {
                        startService(serviceIntent)
                    }
                    result.success(true)
                }

                "startFocusStopwatch" -> {
                    val elapsed = (call.argument<Int>("elapsed") ?: 0).coerceAtLeast(0)
                    val taskId = call.argument<String>("taskId") ?: ""
                    val taskTitle = call.argument<String>("taskTitle") ?: ""
                    val english = call.argument<Boolean>("english") ?: false
                    val serviceIntent = Intent(this, FocusTimerService::class.java).apply {
                        action = FocusTimerService.ACTION_START_STOPWATCH
                        putExtra(FocusTimerService.EXTRA_ELAPSED, elapsed)
                        putExtra(FocusTimerService.EXTRA_TASK_ID, taskId)
                        putExtra(FocusTimerService.EXTRA_TASK_TITLE, taskTitle)
                        putExtra(FocusTimerService.EXTRA_ENGLISH, english)
                    }
                    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                        startForegroundService(serviceIntent)
                    } else {
                        startService(serviceIntent)
                    }
                    result.success(true)
                }

                "getFocusTimerState" -> {
                    val prefs = getSharedPreferences("consist_focus_timer", MODE_PRIVATE)
                    val requestedTaskId = call.argument<String>("taskId").orEmpty()
                    val activeTaskId = prefs.getString("task_id", "").orEmpty()
                    val activeMode = prefs.getString("mode", "").orEmpty()
                    val now = System.currentTimeMillis()

                    if (requestedTaskId.isNotBlank() && requestedTaskId == activeTaskId && activeMode.isNotBlank()) {
                        val endAt = prefs.getLong("end_at", 0L)
                        val startedAt = prefs.getLong("started_at", 0L)
                        val running = when (activeMode) {
                            "countdown" -> endAt > now
                            "stopwatch" -> startedAt > 0L
                            else -> false
                        }
                        val elapsed = if (activeMode == "stopwatch") {
                            (prefs.getInt("elapsed", 0) +
                                if (running) ((now - startedAt) / 1000L).toInt() else 0).coerceAtLeast(0)
                        } else 0
                        val remaining = if (activeMode == "countdown") {
                            if (running) ((endAt - now + 999L) / 1000L).toInt().coerceAtLeast(0)
                            else prefs.getInt("remaining", 0).coerceAtLeast(0)
                        } else 0
                        result.success(mapOf(
                            "exists" to true,
                            "running" to running,
                            "mode" to activeMode,
                            "remaining" to remaining,
                            "elapsed" to elapsed,
                            "duration" to prefs.getInt("duration", remaining + elapsed),
                            "taskId" to activeTaskId
                        ))
                    } else if (requestedTaskId.isNotBlank()) {
                        val encoded = android.util.Base64.encodeToString(
                            requestedTaskId.toByteArray(Charsets.UTF_8),
                            android.util.Base64.NO_WRAP or android.util.Base64.URL_SAFE
                        )
                        val prefix = "session_" + encoded + "_"
                        val mode = prefs.getString(prefix + "mode", "").orEmpty()
                        val exists = mode == "stopwatch" || mode == "countdown"
                        result.success(mapOf(
                            "exists" to exists,
                            "running" to false,
                            "mode" to mode,
                            "elapsed" to prefs.getInt(prefix + "elapsed", 0),
                            "remaining" to prefs.getInt(prefix + "remaining", 0),
                            "duration" to prefs.getInt(prefix + "duration", 0),
                            "taskId" to requestedTaskId
                        ))
                    } else {
                        result.success(mapOf("exists" to false, "running" to false))
                    }
                }

                "pauseFocusTimer" -> {
                    val taskId = call.argument<String>("taskId").orEmpty()
                    val serviceIntent = Intent(this, FocusTimerService::class.java).apply {
                        action = FocusTimerService.ACTION_PAUSE
                        putExtra(FocusTimerService.EXTRA_TASK_ID, taskId)
                    }
                    startService(serviceIntent)
                    result.success(true)
                }

                "clearFocusTimer" -> {
                    val taskId = call.argument<String>("taskId").orEmpty()
                    val prefs = getSharedPreferences("consist_focus_timer", MODE_PRIVATE)
                    val encoded = android.util.Base64.encodeToString(
                        taskId.toByteArray(Charsets.UTF_8),
                        android.util.Base64.NO_WRAP or android.util.Base64.URL_SAFE
                    )
                    val prefix = "session_" + encoded + "_"
                    prefs.edit()
                        .remove(prefix + "mode")
                        .remove(prefix + "elapsed")
                        .remove(prefix + "remaining")
                        .remove(prefix + "duration")
                        .remove(prefix + "title")
                        .remove(prefix + "english")
                        .apply()
                    if (prefs.getString("task_id", "").orEmpty() == taskId) {
                        val serviceIntent = Intent(this, FocusTimerService::class.java).apply {
                            action = FocusTimerService.ACTION_STOP
                            putExtra(FocusTimerService.EXTRA_TASK_ID, taskId)
                        }
                        startService(serviceIntent)
                    }
                    result.success(true)
                }

                "previewFocusAlarm" -> {
                    val sound = call.argument<String>("sound") ?: "alarm"
                    val customUri = call.argument<String>("customUri")
                    startFocusAlarm(sound, customUri, showNotification = false)
                    result.success(true)
                }

                "pickFocusSound" -> {
                    if (pendingFocusSoundResult != null) {
                        result.error("PICKER_BUSY", "An audio picker is already open.", null)
                    } else {
                        pendingFocusSoundResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "audio/*"
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                                )
                            }
                            startActivityForResult(intent, focusSoundPickerRequestCode)
                        } catch (error: Exception) {
                            pendingFocusSoundResult = null
                            result.error("AUDIO_PICKER_FAILED", error.message, null)
                        }
                    }
                }

                "pickNotificationSound" -> {
                    if (pendingNotificationSoundResult != null) {
                        result.error("PICKER_BUSY", "An audio picker is already open.", null)
                    } else {
                        pendingNotificationSoundResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "audio/*"
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                                )
                            }
                            startActivityForResult(intent, notificationSoundPickerRequestCode)
                        } catch (error: Exception) {
                            pendingNotificationSoundResult = null
                            result.error("AUDIO_PICKER_FAILED", error.message, null)
                        }
                    }
                }

                "canReadNotificationSound" -> {
                    val location = call.argument<String>("uri")
                    if (location.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        try {
                            val readable = contentResolver.openFileDescriptor(
                                Uri.parse(location), "r"
                            )?.use { true } ?: false
                            result.success(readable)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }

                "ensureNotificationChannel" -> {
                    val channelId = call.argument<String>("channelId")
                    val name = call.argument<String>("name") ?: "Consist reminders"
                    val description = call.argument<String>("description") ?: ""
                    val resourceName = call.argument<String>("resourceName") ?: "consist_sound_calm"
                    val customUri = call.argument<String>("customUri")
                    if (channelId.isNullOrBlank()) {
                        result.error("INVALID_CHANNEL", "Notification channel ID is missing.", null)
                    } else {
                        try {
                            val soundUri = if (!customUri.isNullOrBlank()) {
                                Uri.parse(customUri)
                            } else {
                                Uri.parse("android.resource://$packageName/raw/$resourceName")
                            }
                            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                                val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                                if (manager.getNotificationChannel(channelId) == null) {
                                    val attributes = AudioAttributes.Builder()
                                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                        .build()
                                    val channel = NotificationChannel(
                                        channelId,
                                        name,
                                        NotificationManager.IMPORTANCE_HIGH
                                    ).apply {
                                        this.description = description
                                        setSound(soundUri, attributes)
                                        enableVibration(true)
                                        lockscreenVisibility = Notification.VISIBILITY_PRIVATE
                                    }
                                    manager.createNotificationChannel(channel)
                                }
                            }
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("CHANNEL_CREATE_FAILED", error.message, null)
                        }
                    }
                }

                "previewNotificationSound" -> {
                    val soundId = call.argument<String>("soundId") ?: "calm"
                    val customUri = call.argument<String>("customUri")
                    try {
                        stopNotificationSoundPreview()
                        val soundUri = resolveNotificationPreviewUri(soundId, customUri)
                            ?: throw IllegalStateException("Notification sound is unavailable.")
                        notificationPreviewRingtone = RingtoneManager.getRingtone(this, soundUri)
                            ?: throw IllegalStateException("Android could not load this audio file.")
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
                            notificationPreviewRingtone?.isLooping = false
                        }
                        notificationPreviewRingtone?.play()
                        result.success(true)
                    } catch (error: Exception) {
                        stopNotificationSoundPreview()
                        result.error("NOTIFICATION_PREVIEW_FAILED", error.message, null)
                    }
                }

                "stopNotificationSoundPreview" -> {
                    stopNotificationSoundPreview()
                    result.success(true)
                }

                "openNotificationSettings" -> {
                    try {
                        val intent = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                            putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("NOTIFICATION_SETTINGS_FAILED", error.message, null)
                    }
                }

                "stopFocusAlarm" -> {
                    stopFocusAlarm()
                    result.success(true)
                }

                "setAppIcon" -> {
                    val iconId = call.argument<String>("iconId")
                    if (iconId == null || !aliases.containsKey(iconId)) {
                        result.success("Invalid iconId")
                    } else {
                        val switchResult = setAppIcon(iconId)
                        result.success(switchResult)

                        // Let Flutter receive the result and show its confirmation
                        // before closing the app. Returning to the launcher prompts
                        // it to reload the package's launcher activity and icon.
                        if (switchResult == "OK") {
                            Handler(Looper.getMainLooper()).postDelayed({
                                finish()
                                Process.killProcess(Process.myPid())
                            }, 700)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun importNotificationSound(sourceUri: Uri): Uri {
        val mimeType = contentResolver.getType(sourceUri) ?: "audio/mpeg"
        if (!mimeType.startsWith("audio/")) {
            throw IllegalArgumentException("The selected file is not audio.")
        }

        var originalName = "notification_audio"
        contentResolver.query(
            sourceUri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) originalName = cursor.getString(index) ?: originalName
            }
        }

        val originalExtension = originalName.substringAfterLast('.', "")
            .lowercase()
            .takeIf { it.matches(Regex("[a-z0-9]{1,8}")) }
        val extension = originalExtension
            ?: MimeTypeMap.getSingleton().getExtensionFromMimeType(mimeType)
            ?: "audio"
        val displayName = "consist_notification_${System.currentTimeMillis()}.$extension"

        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, displayName)
            put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q) {
                put(
                    MediaStore.Audio.Media.RELATIVE_PATH,
                    "${Environment.DIRECTORY_NOTIFICATIONS}/Consist"
                )
            }
        }

        val destinationUri = contentResolver.insert(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            values
        ) ?: throw IllegalStateException("Android could not create the notification audio file.")

        try {
            val input = contentResolver.openInputStream(sourceUri)
                ?: throw IllegalStateException("Could not read the selected audio file.")
            val output = contentResolver.openOutputStream(destinationUri, "w")
                ?: throw IllegalStateException("Could not save the notification audio file.")
            input.use { source ->
                output.use { destination -> source.copyTo(destination) }
            }
            return destinationUri
        } catch (error: Exception) {
            contentResolver.delete(destinationUri, null, null)
            throw error
        }
    }

    private fun resolveNotificationPreviewUri(
        soundId: String,
        customUri: String?
    ): Uri? {
        if (soundId == "custom" && !customUri.isNullOrBlank()) {
            return Uri.parse(customUri)
        }
        val resourceName = when (soundId) {
            "pulse" -> "consist_sound_pulse"
            "focus" -> "consist_sound_focus"
            "orbit" -> "consist_sound_orbit"
            "rise" -> "consist_sound_rise"
            else -> "consist_sound_calm"
        }
        return Uri.parse("android.resource://$packageName/raw/$resourceName")
    }

    private fun stopNotificationSoundPreview() {
        try {
            notificationPreviewRingtone?.stop()
        } catch (error: Exception) {
            Log.e("ConsistNotificationSound", "Unable to stop preview", error)
        } finally {
            notificationPreviewRingtone = null
        }
    }

    private fun ensureJsonExtension(location: String): String {
        val uri = Uri.parse(location)
        if (uri.scheme == "content") {
            var name = ""
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val column = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (column >= 0) name = cursor.getString(column) ?: ""
                }
            }
            if (name.isBlank()) throw IllegalStateException("Could not read the saved file name.")
            if (name.lowercase().endsWith(".json")) return uri.toString()
            val renamed = DocumentsContract.renameDocument(contentResolver, uri, "$name.json")
                ?: throw IllegalStateException("Storage provider could not add the .json extension.")
            return renamed.toString()
        }
        val file = if (uri.scheme == "file") File(uri.path ?: location) else File(location)
        if (file.name.lowercase().endsWith(".json")) return file.absolutePath
        val target = File(file.parentFile, file.name + ".json")
        if (!file.renameTo(target)) throw IllegalStateException("Could not rename the backup to .json.")
        return target.absolutePath
    }
    private fun resolveFocusSound(sound: String, customUri: String?): Uri? {
        if (sound == "custom" && !customUri.isNullOrBlank()) {
            return Uri.parse(customUri)
        }
        val type = when (sound) {
            "notification" -> RingtoneManager.TYPE_NOTIFICATION
            "ringtone" -> RingtoneManager.TYPE_RINGTONE
            else -> RingtoneManager.TYPE_ALARM
        }
        return RingtoneManager.getDefaultUri(type)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
    }

    private fun startFocusAlarm(
        sound: String,
        customUri: String?,
        showNotification: Boolean,
        english: Boolean = false
    ) {
        try {
            stopFocusAlarm()
            val soundUri = resolveFocusSound(sound, customUri)
            if (soundUri != null) {
                focusRingtone = RingtoneManager.getRingtone(this, soundUri)
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
                    focusRingtone?.isLooping = true
                }
                focusRingtone?.play()
                if (showNotification) showFocusFinishedNotification(soundUri, english)
            }
        } catch (error: Exception) {
            Log.e("ConsistFocusAlarm", "Unable to start focus alarm", error)
        }
    }

    private val focusNotificationChannelId = "consist_focus_timer_silent_v2"

    private fun ensureFocusNotificationChannel(manager: NotificationManager) {
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O &&
            manager.getNotificationChannel(focusNotificationChannelId) == null
        ) {
            val channel = NotificationChannel(
                focusNotificationChannelId,
                "Consist focus timer",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Silent countdown status for Consist focus sessions"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun showFocusCountdownNotification(seconds: Int, taskTitle: String, english: Boolean) {
        try {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            ensureFocusNotificationChannel(manager)
            val pending = PendingIntent.getActivity(
                this, 9403,
                Intent(this, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val title = if (english) "FOCUS SESSION  ·  CONSIST" else "ФОКУС-СЕССИЯ  ·  CONSIST"
            val task = taskTitle.ifBlank {
                if (english) "Your focus session is in progress" else "Фокус-сессия выполняется"
            }
            val supportingText = if (english) {
                "Stay with one task. Your countdown is running."
            } else {
                "Сохраняй концентрацию. Обратный отсчёт уже идёт."
            }
            val builder = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                Notification.Builder(this, focusNotificationChannelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            builder
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(title)
                .setContentText(task)
                .setSubText(if (english) "DEEP WORK" else "ГЛУБОКАЯ РАБОТА")
                .setStyle(
                    Notification.BigTextStyle()
                        .setBigContentTitle(title)
                        .bigText("$task\n\n$supportingText")
                )
                .setContentIntent(pending)
                .setCategory(Notification.CATEGORY_STOPWATCH)
                .setPriority(Notification.PRIORITY_LOW)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setWhen(System.currentTimeMillis() + seconds * 1000L)
                .setUsesChronometer(true)
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
            manager.notify(9404, builder.build())
        } catch (error: Exception) {
            Log.e("ConsistFocusTimer", "Unable to show countdown notification", error)
        }
    }

    private fun stopFocusCountdownNotification() {
        try {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(9404)
        } catch (error: Exception) {
            Log.e("ConsistFocusTimer", "Unable to cancel countdown notification", error)
        }
    }

    private fun showFocusFinishedNotification(soundUri: Uri, english: Boolean) {
        try {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            ensureFocusNotificationChannel(manager)
            val pending = PendingIntent.getActivity(
                this, 9403,
                Intent(this, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val stopPending = PendingIntent.getActivity(
                this, 9405,
                Intent(this, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra("stopFocusAlarmFromNotification", true)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val builder = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                Notification.Builder(this, focusNotificationChannelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            builder
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle(if (english) "Consist · Focus" else "Consist · Фокусировка")
                .setContentText(if (english) "Focus session finished" else "Фокусировка завершена")
                .setContentIntent(pending)
                .setCategory(Notification.CATEGORY_ALARM)
                .setPriority(Notification.PRIORITY_HIGH)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .addAction(
                    android.R.drawable.ic_menu_close_clear_cancel,
                    if (english) "Stop" else "Остановить",
                    stopPending
                )
            manager.notify(9404, builder.build())
        } catch (error: Exception) {
            Log.e("ConsistFocusAlarm", "Unable to show focus alarm notification", error)
        }
    }

    private fun stopFocusAlarm() {
        try {
            focusRingtone?.stop()
        } catch (error: Exception) {
            Log.e("ConsistFocusAlarm", "Unable to stop focus alarm", error)
        } finally {
            focusRingtone = null
            try {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(9404)
            } catch (_: Exception) {
            }
        }
    }

    @Deprecated("Deprecated in Android API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == notificationSoundPickerRequestCode) {
            val pending = pendingNotificationSoundResult ?: return
            pendingNotificationSoundResult = null
            if (resultCode != RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            try {
                val importedUri = importNotificationSound(data.data!!)
                pending.success(importedUri.toString())
            } catch (error: Exception) {
                pending.error("AUDIO_IMPORT_FAILED", error.message, null)
            }
            return
        }

        if (requestCode == focusSoundPickerRequestCode) {
            val pending = pendingFocusSoundResult ?: return
            pendingFocusSoundResult = null
            if (resultCode != RESULT_OK || data?.data == null) {
                pending.success(null)
                return
            }
            try {
                val uri = data.data!!
                val flags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
                if (flags != 0) {
                    contentResolver.takePersistableUriPermission(uri, flags)
                }
                pending.success(uri.toString())
            } catch (error: Exception) {
                pending.error("AUDIO_URI_FAILED", error.message, null)
            }
            return
        }

        if (requestCode != jsonPickerRequestCode) return
        val pending = pendingJsonPickerResult ?: return
        pendingJsonPickerResult = null
        if (resultCode != RESULT_OK || data?.data == null) {
            pending.success(null)
            return
        }
        try {
            val uri = data.data!!
            val name = contentResolver.query(
                uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (index >= 0) cursor.getString(index) else null
                } else null
            } ?: uri.lastPathSegment ?: "backup.json"
            if (!name.lowercase().endsWith(".json")) {
                pending.error("INVALID_FILE_TYPE", "Please select a .json backup file.", null)
                return
            }
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw IllegalStateException("Could not read the selected JSON file.")
            pending.success(mapOf("name" to name, "bytes" to bytes))
        } catch (error: Exception) {
            pending.error("JSON_READ_FAILED", error.message, null)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleFocusNotificationAction(intent)
    }

    override fun onResume() {
        super.onResume()
        handleFocusNotificationAction(intent)
    }

    private fun handleFocusNotificationAction(intent: Intent?) {
        if (intent?.getBooleanExtra("stopFocusAlarmFromNotification", false) == true) {
            stopFocusAlarm()
            intent.removeExtra("stopFocusAlarmFromNotification")
        }
    }

    override fun onDestroy() {
        pendingJsonPickerResult?.error("ACTIVITY_DESTROYED", "The file picker was interrupted.", null)
        pendingJsonPickerResult = null
        pendingFocusSoundResult?.error("ACTIVITY_DESTROYED", "The audio picker was interrupted.", null)
        pendingFocusSoundResult = null
        pendingNotificationSoundResult?.error("ACTIVITY_DESTROYED", "The audio picker was interrupted.", null)
        pendingNotificationSoundResult = null
        stopNotificationSoundPreview()
        stopFocusAlarm()
        super.onDestroy()
    }

    private fun getCurrentIcon(): String {
        val manager = packageManager

        for ((id, className) in aliases) {
            val state = manager.getComponentEnabledSetting(
                ComponentName(this, className)
            )
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return id
            }
        }

        return "default"
    }

    private fun setAppIcon(iconId: String): String {
        return try {
            val manager = packageManager
            val selectedClass = aliases[iconId]
                ?: return "Invalid icon ID: $iconId"
            val selectedComponent = ComponentName(this, selectedClass)

            // Read the installed package's activity declarations, including disabled aliases.
            // This is more diagnostic than getActivityInfo(): it tells us whether the
            // alias is actually present in the installed APK's PackageManager view.
            val packageInfo = manager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(
                    (PackageManager.GET_ACTIVITIES or
                        PackageManager.MATCH_DISABLED_COMPONENTS).toLong()
                )
            )

            val declaredActivities = packageInfo.activities
                ?.mapNotNull { it.name }
                ?.toSet()
                ?: emptySet()

            if (!declaredActivities.contains(selectedClass)) {
                return "ALIAS_NOT_FOUND_IN_INSTALLED_PACKAGE: $selectedClass. " +
                    "Package: $packageName. " +
                    "Declared activities: ${declaredActivities.sorted().joinToString()}"
            }

            // Android 13+ can update all launcher aliases atomically.
            // This avoids an intermediate package state with multiple or zero
            // launcher entries, which can confuse some OEM launchers.
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                val changes = aliases.map { (id, className) ->
                    PackageManager.ComponentEnabledSetting(
                        ComponentName(this, className),
                        if (id == iconId) {
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        } else {
                            PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        },
                        PackageManager.DONT_KILL_APP
                    )
                }

                manager.setComponentEnabledSettings(changes)
            } else {
                // Compatibility path for Android 12 and older.
                manager.setComponentEnabledSetting(
                    selectedComponent,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP
                )

                for ((id, className) in aliases) {
                    if (id == iconId) continue

                    manager.setComponentEnabledSetting(
                        ComponentName(this, className),
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                        PackageManager.DONT_KILL_APP
                    )
                }
            }

            // Verify the persisted component states.
            val enabledAliases = aliases.filter { (_, className) ->
                manager.getComponentEnabledSetting(
                    ComponentName(this, className)
                ) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            }.keys

            if (enabledAliases != setOf(iconId)) {
                return "COMPONENT_STATE_VERIFY_FAILED: ${enabledAliases.joinToString()}"
            }

            // Verify the Android launcher resolves exactly the chosen alias.
            val launchIntent = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
                setPackage(packageName)
            }

            val launcherActivities = manager.queryIntentActivities(
                launchIntent,
                0
            ).mapNotNull { it.activityInfo?.name }.toSet()

            if (
                launcherActivities.size == 1 &&
                launcherActivities.contains(selectedClass)
            ) {
                "OK"
            } else {
                "LAUNCHER_VERIFY_FAILED: ${launcherActivities.joinToString()}"
            }
        } catch (error: Exception) {
            Log.e("ConsistAppIcon", "Icon switching failed", error)
            "${error.javaClass.simpleName}: ${error.message}"
        }
    }
}
