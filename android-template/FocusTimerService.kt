package com.mahmudjon.consist

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.widget.RemoteViews
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.util.Log
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.ScheduledFuture

class FocusTimerService : Service() {
    companion object {
        const val ACTION_START = "com.mahmudjon.consist.focus.START"
        const val ACTION_STOP = "com.mahmudjon.consist.focus.STOP"
        const val ACTION_START_STOPWATCH = "com.mahmudjon.consist.focus.START_STOPWATCH"
        const val EXTRA_SECONDS = "seconds"
        const val EXTRA_ELAPSED = "elapsed"
        const val EXTRA_TASK_TITLE = "taskTitle"
        const val EXTRA_TASK_ID = "taskId"
        const val EXTRA_ENGLISH = "english"

        private const val CHANNEL_ID = "consist_focus_running_v3"
        private const val NOTIFICATION_ID = 9404
        private const val PREFS = "consist_focus_timer"
        private const val KEY_END_AT = "end_at"
        private const val KEY_MODE = "mode"
        private const val KEY_ELAPSED = "elapsed"
        private const val KEY_STARTED_AT = "started_at"
        private const val KEY_TASK = "task_title"
        private const val KEY_TASK_ID = "task_id"
        private const val KEY_ENGLISH = "english"
    }

    private val scheduler = Executors.newSingleThreadScheduledExecutor()
    private var finished = false
    private var finishTask: ScheduledFuture<*>? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopTimer()
                return START_NOT_STICKY
            }
            ACTION_START_STOPWATCH -> {
                val elapsed = intent.getIntExtra(EXTRA_ELAPSED, 0).coerceAtLeast(0)
                val startedAt = System.currentTimeMillis() - elapsed * 1000L
                val task = intent.getStringExtra(EXTRA_TASK_TITLE).orEmpty()
                val taskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val english = intent.getBooleanExtra(EXTRA_ENGLISH, false)
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putString(KEY_MODE, "stopwatch")
                    .putInt(KEY_ELAPSED, elapsed)
                    .putLong(KEY_STARTED_AT, startedAt)
                    .putString(KEY_TASK, task)
                    .putString(KEY_TASK_ID, taskId)
                    .putBoolean(KEY_ENGLISH, english)
                    .remove(KEY_END_AT)
                    .apply()
                finished = false
                showStopwatchNotification(startedAt, task, english)
            }
            ACTION_START -> {
                val seconds = intent.getIntExtra(EXTRA_SECONDS, 0).coerceAtLeast(0)
                val task = intent.getStringExtra(EXTRA_TASK_TITLE).orEmpty()
                val taskId = intent.getStringExtra(EXTRA_TASK_ID).orEmpty()
                val english = intent.getBooleanExtra(EXTRA_ENGLISH, false)
                if (seconds <= 0) {
                    stopTimer()
                    return START_NOT_STICKY
                }
                val endAt = System.currentTimeMillis() + seconds * 1000L
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putLong(KEY_END_AT, endAt)
                    .putString(KEY_MODE, "countdown")
                    .putString(KEY_TASK, task)
                    .putString(KEY_TASK_ID, taskId)
                    .putBoolean(KEY_ENGLISH, english)
                    .apply()
                finished = false
                showRunningNotification(endAt, task, english)
                scheduleFinish(endAt)
            }
            else -> {
                val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                val mode = prefs.getString(KEY_MODE, "countdown")
                val task = prefs.getString(KEY_TASK, "").orEmpty()
                val english = prefs.getBoolean(KEY_ENGLISH, false)
                if (mode == "stopwatch") {
                    val startedAt = prefs.getLong(KEY_STARTED_AT, 0L)
                    if (startedAt <= 0L) {
                        stopTimer()
                        return START_NOT_STICKY
                    }
                    showStopwatchNotification(startedAt, task, english)
                } else {
                    val endAt = prefs.getLong(KEY_END_AT, 0L)
                    if (endAt <= System.currentTimeMillis()) {
                        stopTimer()
                        return START_NOT_STICKY
                    }
                    showRunningNotification(endAt, task, english)
                    scheduleFinish(endAt)
                }
            }
        }
        return START_STICKY
    }

    private fun createChannel() {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                if (getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(KEY_ENGLISH, false))
                    "Focus timer" else "Таймер фокусировки",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Ongoing focus countdown"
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
        views.setTextViewText(R.id.focus_notification_brand, "Consist")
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
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Consist")
            .setContentText(if (english) "Focus timer" else "Таймер фокусировки")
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
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    setChronometerCountDown(true)
                }
            }
            .build()
        startForeground(NOTIFICATION_ID, notification)
    }

    private fun showStopwatchNotification(startedAt: Long, task: String, english: Boolean) {
        val elapsed = (System.currentTimeMillis() - startedAt).coerceAtLeast(0L)
        val chronometerBase = (SystemClock.elapsedRealtime() - elapsed).coerceAtLeast(0L)
        val views = focusTimerRemoteViews(chronometerBase, countdown = false)
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Consist")
            .setContentText(if (english) "Focus stopwatch" else "Секундомер фокусировки")
            .setContentIntent(focusOpenIntent())
            .setCustomContentView(views)
            .setCustomBigContentView(views)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setPriority(Notification.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setWhen(startedAt)
            .setUsesChronometer(true)
            .build()
        startForeground(NOTIFICATION_ID, notification)
    }

    private fun scheduleFinish(endAt: Long) {
        finishTask?.cancel(false)
        val delay = (endAt - System.currentTimeMillis()).coerceAtLeast(0L)
        finishTask = scheduler.schedule({
            if (System.currentTimeMillis() >= endAt && !finished) {
                finished = true
                val english = getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(KEY_ENGLISH, false)
                val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                val completed = Notification.Builder(this, CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                    .setContentTitle(if (english) "Focus session finished" else "Фокусировка завершена")
                    .setContentText(if (english) "Your time is up." else "Время вышло.")
                    .setCategory(Notification.CATEGORY_ALARM)
                    .setOngoing(false)
                    .setAutoCancel(true)
                    .build()
                // Detach the completed notification before the service exits so Android
                // does not remove the completion state together with the foreground entry.
                @Suppress("DEPRECATION")
                stopForeground(false)
                manager.notify(NOTIFICATION_ID, completed)
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .remove(KEY_END_AT)
            .remove(KEY_MODE)
            .remove(KEY_ELAPSED)
            .remove(KEY_STARTED_AT)
            .apply()
                stopSelf()
            }
        }, delay, TimeUnit.MILLISECONDS)
    }

    private fun stopTimer() {
        finishTask?.cancel(false)
        finishTask = null
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
            .remove(KEY_END_AT)
            .remove(KEY_MODE)
            .remove(KEY_ELAPSED)
            .remove(KEY_STARTED_AT)
            .remove(KEY_TASK)
            .remove(KEY_TASK_ID)
            .apply()
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTIFICATION_ID)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        finishTask?.cancel(false)
        scheduler.shutdownNow()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
