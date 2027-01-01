package com.mahmudjon.consist

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.util.Base64
import android.widget.RemoteViews
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

class FocusTimerService : Service() {
    companion object {
        const val ACTION_START = "com.mahmudjon.consist.focus.START"
        const val ACTION_STOP = "com.mahmudjon.consist.focus.STOP"
        const val ACTION_PAUSE = "com.mahmudjon.consist.focus.PAUSE"
        const val ACTION_START_STOPWATCH = "com.mahmudjon.consist.focus.START_STOPWATCH"
        const val EXTRA_SECONDS = "seconds"
        const val EXTRA_DURATION = "duration"
        const val EXTRA_ELAPSED = "elapsed"
        const val EXTRA_TASK_TITLE = "taskTitle"
        const val EXTRA_TASK_ID = "taskId"
        const val EXTRA_ENGLISH = "english"

        private const val CHANNEL_ID = "consist_focus_running_v4"
        private const val NOTIFICATION_ID = 9404
        private const val PREFS = "consist_focus_timer"
        private const val KEY_END_AT = "end_at"
        private const val KEY_MODE = "mode"
        private const val KEY_ELAPSED = "elapsed"
        private const val KEY_REMAINING = "remaining"
        private const val KEY_DURATION = "duration"
        private const val KEY_STARTED_AT = "started_at"
        private const val KEY_TASK = "task_title"
        private const val KEY_TASK_ID = "task_id"
        private const val KEY_ENGLISH = "english"
    }

    private val scheduler = Executors.newSingleThreadScheduledExecutor()
    private var finishTask: ScheduledFuture<*>? = null
    private var finished = false

    private fun sessionPrefix(taskId: String): String =
        "session_" + Base64.encodeToString(
            taskId.toByteArray(Charsets.UTF_8),
            Base64.NO_WRAP or Base64.URL_SAFE
        ) + "_"

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val current = getSharedPreferences(PREFS, MODE_PRIVATE)
                    .getString(KEY_TASK_ID, "").orEmpty()
                if (taskId.isEmpty() || taskId == current) stopActiveService()
                return START_NOT_STICKY
            }
            ACTION_PAUSE -> {
                val requestedTaskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val currentTaskId = getSharedPreferences(PREFS, MODE_PRIVATE)
                    .getString(KEY_TASK_ID, "").orEmpty()
                if (requestedTaskId.isEmpty() || requestedTaskId == currentTaskId) {
                    snapshotActiveSession()
                    stopActiveService()
                } else if (currentTaskId.isBlank()) {
                    stopSelf()
                }
                return START_NOT_STICKY
            }
            ACTION_START_STOPWATCH -> {
                val elapsed = intent.getIntExtra(EXTRA_ELAPSED, 0).coerceAtLeast(0)
                val task = intent.getStringExtra(EXTRA_TASK_TITLE).orEmpty()
                val taskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val english = intent.getBooleanExtra(EXTRA_ENGLISH, false)
                if (taskId.isBlank()) return START_NOT_STICKY
                snapshotIfSwitchingTask(taskId)
                finishTask?.cancel(false)
                finishTask = null
                val startedAt = System.currentTimeMillis()
                val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                prefs.edit()
                    .putString(KEY_MODE, "stopwatch")
                    .putInt(KEY_ELAPSED, elapsed)
                    .putLong(KEY_STARTED_AT, startedAt)
                    .putString(KEY_TASK, task)
                    .putString(KEY_TASK_ID, taskId)
                    .putBoolean(KEY_ENGLISH, english)
                    .remove(KEY_END_AT)
                    .remove(KEY_REMAINING)
                    .remove(KEY_DURATION)
                    .apply()
                clearSavedSession(taskId)
                finished = false
                showStopwatchNotification(startedAt, elapsed, task, english)
            }
            ACTION_START -> {
                val seconds = intent.getIntExtra(EXTRA_SECONDS, 0).coerceAtLeast(0)
                val duration = intent.getIntExtra(EXTRA_DURATION, seconds).coerceAtLeast(seconds)
                val task = intent.getStringExtra(EXTRA_TASK_TITLE).orEmpty()
                val taskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val english = intent.getBooleanExtra(EXTRA_ENGLISH, false)
                if (seconds <= 0 || taskId.isBlank()) {
                    stopActiveService()
                    return START_NOT_STICKY
                }
                snapshotIfSwitchingTask(taskId)
                val endAt = System.currentTimeMillis() + seconds * 1000L
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putLong(KEY_END_AT, endAt)
                    .putInt(KEY_DURATION, duration)
                    .putString(KEY_MODE, "countdown")
                    .putString(KEY_TASK, task)
                    .putString(KEY_TASK_ID, taskId)
                    .putBoolean(KEY_ENGLISH, english)
                    .remove(KEY_ELAPSED)
                    .remove(KEY_STARTED_AT)
                    .remove(KEY_REMAINING)
                    .apply()
                clearSavedSession(taskId)
                finished = false
                showRunningNotification(endAt, task, english)
                scheduleFinish(endAt, taskId)
            }
            else -> restoreActiveService()
        }
        return START_STICKY
    }

    private fun snapshotIfSwitchingTask(nextTaskId: String) {
        val currentTaskId = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getString(KEY_TASK_ID, "").orEmpty()
        if (currentTaskId.isNotBlank() && currentTaskId != nextTaskId) {
            snapshotActiveSession()
        }
    }

    private fun snapshotActiveSession() {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val taskId = prefs.getString(KEY_TASK_ID, "").orEmpty()
        val mode = prefs.getString(KEY_MODE, "").orEmpty()
        if (taskId.isBlank() || mode.isBlank()) return

        val now = System.currentTimeMillis()
        val startedAt = prefs.getLong(KEY_STARTED_AT, 0L)
        val endAt = prefs.getLong(KEY_END_AT, 0L)
        val duration = prefs.getInt(KEY_DURATION, 0)
        val elapsed: Int
        val remaining: Int

        if (mode == "stopwatch") {
            val base = prefs.getInt(KEY_ELAPSED, 0)
            elapsed = (base + if (startedAt > 0L) ((now - startedAt) / 1000L).toInt() else 0)
                .coerceAtLeast(0)
            remaining = 0
        } else if (mode == "countdown") {
            remaining = if (endAt > 0L) {
                ((endAt - now + 999L) / 1000L).toInt().coerceAtLeast(0)
            } else {
                prefs.getInt(KEY_REMAINING, duration).coerceAtLeast(0)
            }
            elapsed = (duration - remaining).coerceAtLeast(0)
        } else return

        saveSession(
            taskId = taskId,
            mode = mode,
            elapsed = elapsed,
            remaining = remaining,
            duration = duration,
            title = prefs.getString(KEY_TASK, "").orEmpty(),
            english = prefs.getBoolean(KEY_ENGLISH, false)
        )
    }

    private fun saveSession(
        taskId: String,
        mode: String,
        elapsed: Int,
        remaining: Int,
        duration: Int,
        title: String,
        english: Boolean
    ) {
        val prefix = sessionPrefix(taskId)
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .putString(prefix + "mode", mode)
            .putInt(prefix + "elapsed", elapsed.coerceAtLeast(0))
            .putInt(prefix + "remaining", remaining.coerceAtLeast(0))
            .putInt(prefix + "duration", duration.coerceAtLeast(0))
            .putString(prefix + "title", title)
            .putBoolean(prefix + "english", english)
            .apply()
    }

    private fun clearSavedSession(taskId: String) {
        if (taskId.isBlank()) return
        val prefix = sessionPrefix(taskId)
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .remove(prefix + "mode")
            .remove(prefix + "elapsed")
            .remove(prefix + "remaining")
            .remove(prefix + "duration")
            .remove(prefix + "title")
            .remove(prefix + "english")
            .apply()
    }

    private fun clearActiveState() {
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .remove(KEY_END_AT)
            .remove(KEY_MODE)
            .remove(KEY_ELAPSED)
            .remove(KEY_REMAINING)
            .remove(KEY_DURATION)
            .remove(KEY_STARTED_AT)
            .remove(KEY_TASK)
            .remove(KEY_TASK_ID)
            .remove(KEY_ENGLISH)
            .apply()
    }

    private fun stopActiveService() {
        finishTask?.cancel(false)
        finishTask = null
        clearActiveState()
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTIFICATION_ID)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun restoreActiveService() {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val mode = prefs.getString(KEY_MODE, "").orEmpty()
        val task = prefs.getString(KEY_TASK, "").orEmpty()
        val english = prefs.getBoolean(KEY_ENGLISH, false)
        if (mode == "stopwatch") {
            val startedAt = prefs.getLong(KEY_STARTED_AT, 0L)
            if (startedAt <= 0L) {
                stopSelf()
                return
            }
            val elapsed = prefs.getInt(KEY_ELAPSED, 0)
            showStopwatchNotification(startedAt, elapsed, task, english)
        } else if (mode == "countdown") {
            val endAt = prefs.getLong(KEY_END_AT, 0L)
            if (endAt <= System.currentTimeMillis()) {
                finishCompletedCountdown(english)
                return
            }
            showRunningNotification(endAt, task, english)
            scheduleFinish(endAt, prefs.getString(KEY_TASK_ID, "").orEmpty())
        } else {
            stopSelf()
        }
    }

    private fun createChannel() {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val english = getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(KEY_ENGLISH, false)
            val channel = NotificationChannel(
                CHANNEL_ID,
                if (english) "Focus timer" else "Таймер фокусировки",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Live focus session timer for Consist"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun focusTimerRemoteViews(base: Long, countdown: Boolean): RemoteViews {
        val views = RemoteViews(packageName, R.layout.notification_focus_timer)
        views.setTextViewText(R.id.focus_notification_brand, "CONST  •  Consist")
        views.setChronometer(R.id.focus_notification_clock, base, null, true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setChronometerCountDown(R.id.focus_notification_clock, countdown)
        }
        return views
    }

    private fun focusOpenIntent(): PendingIntent = PendingIntent.getActivity(
        this, 9403, Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            action = "com.mahmudjon.consist.OPEN_FOCUS_TIMER"
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun showRunningNotification(endAt: Long, task: String, english: Boolean) {
        val remaining = (endAt - System.currentTimeMillis()).coerceAtLeast(0L)
        val chronometerBase = SystemClock.elapsedRealtime() + remaining
        val views = focusTimerRemoteViews(chronometerBase, countdown = true)
        val title = if (english) "Focus: $task" else "Фокус: $task"
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("CONST  •  Consist")
            .setContentText(title.take(64))
            .setContentIntent(focusOpenIntent())
            .setCustomContentView(views)
            .setCustomBigContentView(views)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setPriority(Notification.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setWhen(endAt)
            .setUsesChronometer(true)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) setChronometerCountDown(true)
            }
            .build()
        startForeground(NOTIFICATION_ID, notification)
    }

    private fun showStopwatchNotification(
        startedAt: Long,
        elapsedBase: Int,
        task: String,
        english: Boolean
    ) {
        val elapsed = (elapsedBase + (System.currentTimeMillis() - startedAt) / 1000L)
            .toInt().coerceAtLeast(0)
        val chronometerBase = (SystemClock.elapsedRealtime() - elapsed * 1000L).coerceAtLeast(0L)
        val views = focusTimerRemoteViews(chronometerBase, countdown = false)
        val title = if (english) "Focus: $task" else "Фокус: $task"
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("CONST  •  Consist")
            .setContentText(title.take(64))
            .setContentIntent(focusOpenIntent())
            .setCustomContentView(views)
            .setCustomBigContentView(views)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setPriority(Notification.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setWhen(startedAt - elapsedBase * 1000L)
            .setUsesChronometer(true)
            .build()
        startForeground(NOTIFICATION_ID, notification)
    }

    private fun finishCompletedCountdown(english: Boolean) {
        finishTask?.cancel(false)
        finishTask = null
        clearActiveState()
        stopForeground(STOP_FOREGROUND_REMOVE)
        postCompletedNotification(english)
        stopSelf()
    }

    private fun postCompletedNotification(english: Boolean) {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        val completed = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(if (english) "Focus session finished" else "Фокусировка завершена")
            .setContentText(if (english) "Your time is up." else "Время вышло.")
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(false)
            .setAutoCancel(true)
            .build()
        manager.notify(NOTIFICATION_ID, completed)
    }

    private fun scheduleFinish(endAt: Long, taskId: String) {
        finishTask?.cancel(false)
        val delay = (endAt - System.currentTimeMillis()).coerceAtLeast(0L)
        finishTask = scheduler.schedule({
            if (System.currentTimeMillis() >= endAt && !finished) {
                finished = true
                val english = getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(KEY_ENGLISH, false)
                clearSavedSession(taskId)
                finishCompletedCountdown(english)
            }
        }, delay, TimeUnit.MILLISECONDS)
    }

    override fun onDestroy() {
        finishTask?.cancel(false)
        scheduler.shutdownNow()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
