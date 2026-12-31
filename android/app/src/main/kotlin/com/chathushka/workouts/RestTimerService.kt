package com.chathushka.workouts

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.graphics.drawable.IconCompat
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Foreground service that displays the active workout rest timer in the system
 * live notification (Android 16+ Promoted Ongoing Live Updates / status chip with
 * standard ongoing progress notification fallback) and syncs +15s / Skip
 * actions back to Flutter.
 */
class RestTimerService : Service() {

    companion object {
        const val CHANNEL_ID = "live_rest_timer_channel"
        const val NOTIFICATION_ID = 4103
        private const val REMAINING_BAR_COLOR = 0xFF3A3A3C.toInt()

        const val ACTION_START_REST = "com.chathushka.workouts.action.START_REST_TIMER"
        const val ACTION_ADD_15S = "com.chathushka.workouts.action.ADD_REST_15S"
        const val ACTION_ADD_SECONDS = "com.chathushka.workouts.action.ADD_REST_SECONDS"
        const val ACTION_STOP = "com.chathushka.workouts.action.STOP_REST_TIMER"

        const val EXTRA_DURATION_SECONDS = "duration_seconds"
        const val EXTRA_EXERCISE_NAME = "exercise_name"
        const val EXTRA_DAY_ID = "day_id"
        const val EXTRA_DAY_NAME = "day_name"
        const val EXTRA_PROGRESS_COLOR = "progress_color"
        const val EXTRA_GENERATION = "generation"

        @Volatile
        var stateListener: ((Map<String, Any?>) -> Unit)? = null

        @Volatile
        var currentInstance: RestTimerService? = null
            private set

        @Volatile
        var lastSnapshot: Map<String, Any?>? = null

        @Volatile
        var activeGeneration: Long = 0L

        /**
         * Synchronously dismisses any active or pending rest notification/service from UI actions
         * so queued startForegroundService intents cannot keep counting down after app cancellation.
         */
        fun stopFromApp(context: Context) {
            activeGeneration++
            lastSnapshot = null
            val instance = currentInstance
            if (instance != null) {
                instance.stopRest(completed = false, clearLastSnapshot = true)
            } else {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(NOTIFICATION_ID)
                context.stopService(Intent(context, RestTimerService::class.java))
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())

    private var isResting = false
    private var totalSeconds = 60
    private var endElapsedMs = 0L
    private var exerciseName = ""
    private var dayId = ""
    private var dayName = ""
    private var progressColorArgb: Int = Color.WHITE
    private var cachedOpenPi: PendingIntent? = null
    private var cachedAdd15Pi: PendingIntent? = null
    private var cachedSkipPi: PendingIntent? = null
    private var cachedTrackerIcon: IconCompat? = null

    private val tickRunnable = object : Runnable {
        override fun run() {
            if (!isResting) return
            val remainingMs = (endElapsedMs - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
            if (remainingMs <= 0L) {
                stopRest(completed = true)
                return
            }
            emitState(completed = false)
            updateNotification()
            val delayMs = (remainingMs % 1000L).let { if (it in 50L..999L) it else 1000L }
            handler.postDelayed(this, delayMs)
        }
    }

    override fun onCreate() {
        super.onCreate()
        currentInstance = this
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START_REST -> {
                val intentGen = intent.getLongExtra(EXTRA_GENERATION, activeGeneration)
                if (intentGen != activeGeneration) {
                    // Already stopped from the app while startForegroundService was queued;
                    // satisfy Android O+ startForeground contract then remove immediately.
                    exerciseName = intent.getStringExtra(EXTRA_EXERCISE_NAME) ?: ""
                    dayName = intent.getStringExtra(EXTRA_DAY_NAME) ?: ""
                    promoteForeground()
                    stopRest(completed = false, clearLastSnapshot = true)
                    return START_NOT_STICKY
                }
                val durationSec = intent.getIntExtra(EXTRA_DURATION_SECONDS, 60).coerceIn(1, 3600)
                exerciseName = intent.getStringExtra(EXTRA_EXERCISE_NAME) ?: ""
                dayId = intent.getStringExtra(EXTRA_DAY_ID) ?: ""
                dayName = intent.getStringExtra(EXTRA_DAY_NAME) ?: ""
                progressColorArgb = intent.getIntExtra(EXTRA_PROGRESS_COLOR, Color.WHITE)
                startRest(durationSec)
            }
            ACTION_ADD_15S -> addSeconds(15)
            ACTION_ADD_SECONDS -> {
                val delta = intent.getIntExtra(EXTRA_DURATION_SECONDS, 15).coerceIn(1, 600)
                addSeconds(delta)
            }
            ACTION_STOP -> stopRest(completed = false, clearLastSnapshot = true)
            else -> {
                if (!isResting) {
                    ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(NOTIFICATION_ID)
                    stopSelf()
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        isResting = false
        endElapsedMs = 0L
        if (currentInstance === this) {
            currentInstance = null
        }
        super.onDestroy()
    }

    private fun startRest(durationSec: Int) {
        isResting = true
        totalSeconds = durationSec.coerceAtLeast(1)
        endElapsedMs = SystemClock.elapsedRealtime() + (totalSeconds * 1000L)

        promoteForeground()
        emitState(completed = false)

        handler.removeCallbacks(tickRunnable)
        handler.postDelayed(tickRunnable, 1000L)
    }

    private fun addSeconds(deltaSec: Int) {
        if (!isResting) {
            stopSelf()
            return
        }
        val now = SystemClock.elapsedRealtime()
        val currentRemMs = (endElapsedMs - now).coerceAtLeast(0L)
        val newRemMs = currentRemMs + (deltaSec * 1000L)
        endElapsedMs = now + newRemMs
        val newRemSec = ((newRemMs + 999L) / 1000L).toInt().coerceAtLeast(1)
        if (newRemSec > totalSeconds) {
            totalSeconds = newRemSec
        }

        emitState(completed = false)
        updateNotification()
        handler.removeCallbacks(tickRunnable)
        handler.postDelayed(tickRunnable, 1000L)
    }

    private fun stopRest(completed: Boolean, clearLastSnapshot: Boolean = false) {
        handler.removeCallbacksAndMessages(null)
        val wasResting = isResting
        isResting = false
        endElapsedMs = 0L

        if (completed && wasResting) {
            triggerCompletionHaptic()
        }

        val finishedSnapshot = mapOf(
            "isResting" to false,
            "remainingSeconds" to 0,
            "totalSeconds" to totalSeconds,
            "exerciseName" to exerciseName,
            "dayId" to dayId,
            "dayName" to dayName,
            "completed" to completed
        )
        lastSnapshot = if (clearLastSnapshot || stateListener != null) null else finishedSnapshot
        stateListener?.invoke(finishedSnapshot)

        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIFICATION_ID)
        stopSelf()
    }

    fun getCurrentSnapshot(): Map<String, Any?> {
        val remSec = computeRemainingSeconds()
        return mapOf(
            "isResting" to (isResting && remSec > 0),
            "remainingSeconds" to remSec,
            "totalSeconds" to totalSeconds,
            "exerciseName" to exerciseName,
            "dayId" to dayId,
            "dayName" to dayName,
            "completed" to false
        )
    }

    private fun computeRemainingMs(): Long {
        if (!isResting) return 0L
        return (endElapsedMs - SystemClock.elapsedRealtime()).coerceAtLeast(0L)
    }

    private fun computeRemainingSeconds(): Int {
        val remMs = computeRemainingMs()
        if (remMs <= 0L) return 0
        return ((remMs + 999L) / 1000L).toInt()
    }

    private fun emitState(completed: Boolean) {
        val snapshot = getCurrentSnapshot().toMutableMap().apply {
            put("completed", completed)
        }
        lastSnapshot = if (stateListener != null) null else snapshot
        stateListener?.invoke(snapshot)
    }

    private fun promoteForeground() {
        val notification = buildNotification()
        val fgsType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, fgsType)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Live Rest Timer",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Shows the active rest countdown between sets on your lock screen and live notification bar"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun updateNotification() {
        if (!isResting) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: SecurityException) {
        }
    }

    private fun buildNotification(): Notification {
        val remainingMs = computeRemainingMs()
        val remainingSec = if (remainingMs <= 0L) 0 else ((remainingMs + 999L) / 1000L).toInt()
        val safeTotal = totalSeconds.coerceAtLeast(1)
        val elapsedSec = (safeTotal - remainingSec).coerceIn(0, safeTotal)
        val progressPercent = ((elapsedSec.toDouble() / safeTotal.toDouble()) * 100.0)
            .roundToInt()
            .coerceIn(0, 100)

        val shortChipText = formatShortCountdown(remainingSec)

        val title = if (exerciseName.isNotBlank()) {
            "Active Rest • ${exerciseName.trim()}"
        } else {
            "Active Rest"
        }

        val subtitle = if (dayName.isNotBlank()) {
            "Next set • ${dayName.trim()}"
        } else {
            "Resting between sets"
        }

        val openPendingIntent = cachedOpenPi ?: PendingIntent.getActivity(
            this,
            10,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ).also { cachedOpenPi = it }

        val add15PendingIntent = cachedAdd15Pi ?: PendingIntent.getService(
            this,
            11,
            Intent(this, RestTimerService::class.java).apply {
                action = ACTION_ADD_15S
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ).also { cachedAdd15Pi = it }

        val skipPendingIntent = cachedSkipPi ?: PendingIntent.getService(
            this,
            12,
            Intent(this, RestTimerService::class.java).apply {
                action = ACTION_STOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ).also { cachedSkipPi = it }

        val targetWallClockMs = System.currentTimeMillis() + remainingMs

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_rest_timer_notification)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(openPendingIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setColor(progressColorArgb)
            .setShowWhen(true)
            .setWhen(targetWallClockMs)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setRequestPromotedOngoing(true)
            .setShortCriticalText(shortChipText.take(7))
            .addAction(0, "+15s", add15PendingIntent)
            .addAction(0, "Skip", skipPendingIntent)

        val progressStyle = NotificationCompat.ProgressStyle()
        progressStyle.setProgress(progressPercent)
        progressStyle.setProgressTrackerIcon(
            cachedTrackerIcon ?: IconCompat.createWithResource(
                this@RestTimerService,
                R.drawable.ic_rest_timer_notification
            ).also { cachedTrackerIcon = it }
        )
        val completedColor = progressColorArgb
        val remainingColor = REMAINING_BAR_COLOR
        val completedLen = progressPercent.coerceAtLeast(1)
        val remainingLen = (100 - progressPercent).coerceAtLeast(1)

        if (progressPercent <= 0) {
            progressStyle.setProgressSegments(
                listOf(NotificationCompat.ProgressStyle.Segment(100).setColor(remainingColor))
            )
        } else if (progressPercent >= 100) {
            progressStyle.setProgressSegments(
                listOf(NotificationCompat.ProgressStyle.Segment(100).setColor(completedColor))
            )
        } else {
            progressStyle.setProgressSegments(
                listOf(
                    NotificationCompat.ProgressStyle.Segment(completedLen).setColor(completedColor),
                    NotificationCompat.ProgressStyle.Segment(remainingLen).setColor(remainingColor)
                )
            )
        }
        builder.setStyle(progressStyle)

        return builder.build()
    }

    private fun triggerCompletionHaptic() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.vibrate(
                    VibrationEffect.createOneShot(180L, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(
                        VibrationEffect.createOneShot(180L, VibrationEffect.DEFAULT_AMPLITUDE)
                    )
                }
            }
        } catch (_: Exception) {
            // Silently ignore if vibration is unavailable or disallowed.
        }
    }

    private fun formatShortCountdown(totalSeconds: Int): String {
        return if (totalSeconds < 60) {
            "${totalSeconds}s"
        } else {
            val m = totalSeconds / 60
            val s = totalSeconds % 60
            String.format(Locale.US, "%d:%02d", m, s)
        }
    }
}
