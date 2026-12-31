package com.chathushka.workouts

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.graphics.drawable.IconCompat
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Foreground service that tracks running workouts even when the screen is off,
 * and posts Android 16+ Live Updates (Promoted Ongoing Notification / Samsung Now Bar)
 * with fallback to standard ongoing notifications on earlier Android versions.
 */
class RunTrackingService : Service(), LocationListener {

    companion object {
        const val CHANNEL_ID = "live_run_tracking_channel"
        const val NOTIFICATION_ID = 4102
        private const val MAX_ROUTE_POINTS = 50_000
        private const val REMAINING_BAR_COLOR = 0xFF3A3A3C.toInt()
        private const val MIN_NOTIFICATION_UPDATE_INTERVAL_MS = 900L

        const val ACTION_START = "com.chathushka.workouts.action.START_RUN"
        const val ACTION_PAUSE = "com.chathushka.workouts.action.PAUSE_RUN"
        const val ACTION_RESUME = "com.chathushka.workouts.action.RESUME_RUN"
        const val ACTION_STOP = "com.chathushka.workouts.action.STOP_RUN"
        const val ACTION_SET_USE_LOCATION = "com.chathushka.workouts.action.SET_USE_LOCATION"
        const val ACTION_UPDATE_CONFIG = "com.chathushka.workouts.action.UPDATE_CONFIG"

        const val EXTRA_USE_LOCATION = "use_location"
        const val EXTRA_TARGET_DISTANCE_M = "target_distance_m"
        const val EXTRA_USE_MILES = "use_miles"
        const val EXTRA_WEIGHT_KG = "weight_kg"
        const val EXTRA_HEIGHT_CM = "height_cm"
        const val EXTRA_AGE = "age"
        const val EXTRA_SEX = "sex"
        const val EXTRA_PROGRESS_COLOR = "progress_color"

        @Volatile
        var stateListener: ((Map<String, Any?>) -> Unit)? = null

        @Volatile
        var currentInstance: RunTrackingService? = null
            private set

        @Volatile
        var lastSnapshot: Map<String, Any?>? = null

        fun hasLocationPermission(context: Context): Boolean {
            val fine = ActivityCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            val coarse = ActivityCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_COARSE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            return fine || coarse
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var locationManager: LocationManager? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var isRunning = false
    private var isPaused = false
    private var useLocation = false
    private var useMiles = false
    private var targetDistanceMeters = 0.0

    // Athlete body profile for ACSM + Mifflin-St Jeor active calorie burn
    private var weightKg = 70.0
    private var heightCm = 170.0
    private var ageYears = 28
    private var sex = "unspecified"
    private var progressColorArgb: Int = Color.WHITE

    private var startEpochMs: Long = 0L
    private var activeSegmentStartElapsedMs: Long = 0L
    private var accumulatedElapsedMs: Long = 0L

    private var totalDistanceMeters: Double = 0.0
    private var accumulatedCalories: Double = 0.0
    private var currentSpeedMps: Double = 0.0
    private var lastLocation: Location? = null
    private var lastAccuracyMeters: Float? = null

    private val routePoints = mutableListOf<Map<String, Any>>()
    private var lastEmittedPointCount = 0
    private var lastNotificationUpdateElapsedMs = 0L
    private var cachedOpenPi: PendingIntent? = null
    private var cachedPausePi: PendingIntent? = null
    private var cachedResumePi: PendingIntent? = null
    private var cachedStopPi: PendingIntent? = null
    private var cachedTrackerIcon: IconCompat? = null

    private val tickRunnable = object : Runnable {
        override fun run() {
            if (!isRunning) return
            emitState()
            updateNotification()
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        currentInstance = this
        locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                useLocation = intent.getBooleanExtra(EXTRA_USE_LOCATION, false)
                useMiles = intent.getBooleanExtra(EXTRA_USE_MILES, false)
                val rawTarget = intent.getDoubleExtra(EXTRA_TARGET_DISTANCE_M, 0.0)
                targetDistanceMeters = if (rawTarget.isFinite()) rawTarget.coerceIn(0.0, 500_000.0) else 0.0
                applyBodyAndStyleExtras(intent)
                startRun()
            }
            ACTION_UPDATE_CONFIG -> {
                useMiles = intent.getBooleanExtra(EXTRA_USE_MILES, useMiles)
                val rawTarget = intent.getDoubleExtra(EXTRA_TARGET_DISTANCE_M, targetDistanceMeters)
                targetDistanceMeters = if (rawTarget.isFinite()) rawTarget.coerceIn(0.0, 500_000.0) else targetDistanceMeters
                applyBodyAndStyleExtras(intent)
                if (isRunning) {
                    emitState()
                    updateNotification(force = true)
                }
            }
            ACTION_PAUSE -> pauseRun()
            ACTION_RESUME -> resumeRun()
            ACTION_STOP -> stopRun(cancelledBySystem = false)
            ACTION_SET_USE_LOCATION -> {
                val enabled = intent.getBooleanExtra(EXTRA_USE_LOCATION, false)
                setLocationEnabledDuringRun(enabled)
            }
        }
        return START_STICKY
    }

    private fun applyBodyAndStyleExtras(intent: Intent) {
        weightKg = intent.getDoubleExtra(EXTRA_WEIGHT_KG, 70.0).coerceIn(25.0, 250.0)
        heightCm = intent.getDoubleExtra(EXTRA_HEIGHT_CM, 170.0).coerceIn(100.0, 250.0)
        ageYears = intent.getIntExtra(EXTRA_AGE, 28).coerceIn(10, 100)
        sex = intent.getStringExtra(EXTRA_SEX) ?: "unspecified"
        progressColorArgb = intent.getIntExtra(EXTRA_PROGRESS_COLOR, Color.WHITE)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacks(tickRunnable)
        stopLocationUpdates()
        releaseWakeLock()
        if (currentInstance === this) {
            currentInstance = null
        }
        super.onDestroy()
    }

    private fun startRun() {
        if (isRunning) return
        isRunning = true
        isPaused = false
        startEpochMs = System.currentTimeMillis()
        accumulatedElapsedMs = 0L
        activeSegmentStartElapsedMs = SystemClock.elapsedRealtime()
        totalDistanceMeters = 0.0
        accumulatedCalories = 0.0
        currentSpeedMps = 0.0
        lastLocation = null
        lastAccuracyMeters = null
        routePoints.clear()
        lastEmittedPointCount = 0

        promoteForeground()
        acquireWakeLock()

        if (useLocation && hasLocationPermission(this)) {
            startLocationUpdates()
        }

        handler.removeCallbacks(tickRunnable)
        handler.post(tickRunnable)
    }

    private fun pauseRun() {
        if (!isRunning || isPaused) return
        accumulatedElapsedMs += SystemClock.elapsedRealtime() - activeSegmentStartElapsedMs
        isPaused = true
        currentSpeedMps = 0.0
        stopLocationUpdates()
        releaseWakeLock()
        emitState()
        updateNotification(force = true)
    }

    private fun resumeRun() {
        if (!isRunning || !isPaused) return
        isPaused = false
        activeSegmentStartElapsedMs = SystemClock.elapsedRealtime()
        acquireWakeLock()
        if (useLocation && hasLocationPermission(this)) {
            startLocationUpdates()
        }
        emitState()
        updateNotification(force = true)
    }

    private fun stopRun(cancelledBySystem: Boolean) {
        if (!isRunning) {
            stopSelf()
            return
        }
        val finalElapsedMs = currentElapsedMs()
        isRunning = false
        isPaused = false
        handler.removeCallbacks(tickRunnable)
        stopLocationUpdates()
        releaseWakeLock()

        val finishedSnapshot = buildSnapshot(
            overrideElapsedMs = finalElapsedMs,
            status = "stopped",
            cancelledBySystem = cancelledBySystem,
            includeFullRoute = true
        )
        lastSnapshot = finishedSnapshot
        stateListener?.invoke(finishedSnapshot)

        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun setLocationEnabledDuringRun(enabled: Boolean) {
        useLocation = enabled
        if (!isRunning) return
        promoteForeground()
        if (useLocation && !isPaused && hasLocationPermission(this)) {
            startLocationUpdates()
        } else {
            currentSpeedMps = 0.0
            stopLocationUpdates()
        }
        emitState()
        updateNotification(force = true)
    }

    private fun promoteForeground() {
        val notification = buildNotification()
        val fgsType = if (useLocation && hasLocationPermission(this)) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        } else {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            } else {
                0
            }
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, fgsType)
    }

    private fun startLocationUpdates() {
        val lm = locationManager ?: return
        if (!hasLocationPermission(this)) return
        try {
            if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER,
                    1500L,
                    2.0f,
                    this,
                    Looper.getMainLooper()
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                lm.hasProvider(LocationManager.FUSED_PROVIDER)
            ) {
                lm.requestLocationUpdates(
                    LocationManager.FUSED_PROVIDER,
                    2000L,
                    3.0f,
                    this,
                    Looper.getMainLooper()
                )
            } else if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER,
                    3000L,
                    5.0f,
                    this,
                    Looper.getMainLooper()
                )
            }
        } catch (_: SecurityException) {
            // Permission revoked externally
        } catch (_: Exception) {
        }
    }

    private fun stopLocationUpdates() {
        try {
            locationManager?.removeUpdates(this)
        } catch (_: Exception) {
        }
    }

    override fun onLocationChanged(location: Location) {
        if (!isRunning || isPaused || !useLocation) return

        // Filter noisy fixes (> 35m accuracy)
        if (location.hasAccuracy() && location.accuracy > 35f) {
            return
        }

        lastAccuracyMeters = if (location.hasAccuracy()) location.accuracy else null
        if (location.hasSpeed()) {
            currentSpeedMps = location.speed.toDouble().coerceAtLeast(0.0)
        }

        val prev = lastLocation
        if (prev != null) {
            if (location.elapsedRealtimeNanos > 0L &&
                prev.elapsedRealtimeNanos > 0L &&
                location.elapsedRealtimeNanos <= prev.elapsedRealtimeNanos
            ) {
                return
            }
            val delta = prev.distanceTo(location).toDouble()
            // Ignore stationary GPS jitter (< 1.5m) and impossible jumps (> 120m between ticks)
            if (delta < 1.5 || delta > 120.0) {
                currentSpeedMps = 0.0
                if (routePoints.isEmpty()) {
                    recordPoint(location)
                    lastLocation = location
                    emitState()
                }
                return
            }
            val dtSec = if (location.elapsedRealtimeNanos > prev.elapsedRealtimeNanos &&
                prev.elapsedRealtimeNanos > 0L
            ) {
                ((location.elapsedRealtimeNanos - prev.elapsedRealtimeNanos) / 1_000_000_000.0)
                    .coerceIn(0.5, 60.0)
            } else {
                ((location.time - prev.time) / 1000.0).coerceIn(0.5, 60.0)
            }
            val segSpeedMps = if (location.hasSpeed() && location.speed > 0.2f) {
                location.speed.toDouble()
            } else {
                delta / dtSec
            }
            currentSpeedMps = segSpeedMps
            totalDistanceMeters += delta

            // Accumulate active calories ONLY for genuine movement (>= 0.4 m/s ~ 1.4 km/h)
            if (segSpeedMps >= 0.4) {
                accumulatedCalories += computeSegmentCalories(delta, dtSec, segSpeedMps)
            }
        }

        lastLocation = location
        recordPoint(location)
        emitState()
        updateNotification()
    }

    private fun computeSegmentCalories(
        deltaMeters: Double,
        dtSec: Double,
        speedMps: Double
    ): Double {
        // Mifflin-St Jeor resting metabolic baseline + height-calibrated ACSM locomotion cost
        val sexOffset = when (sex) {
            "male" -> 5.0
            "female" -> -161.0
            else -> -78.0
        }
        val bmrKcalPerDay = 10.0 * weightKg + 6.25 * heightCm - 5.0 * ageYears + sexOffset
        val restingKcal = (bmrKcalPerDay / 86400.0).coerceAtLeast(0.008) * dtSec

        val speedMpm = (speedMps * 60.0).coerceIn(0.0, 420.0)
        val strideFactor = (170.0 / heightCm).coerceIn(0.85, 1.18)
        // Running (>= ~6.4 km/h) vs walking metabolic coefficient
        val vo2Coeff = if (speedMpm >= 107.0) 0.2 else 0.1
        val netVo2MlPerKg = vo2Coeff * deltaMeters
        val netKcal = (netVo2MlPerKg * weightKg / 1000.0) * 5.0 * strideFactor

        return restingKcal + netKcal
    }

    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    private fun recordPoint(location: Location) {
        if (routePoints.size >= MAX_ROUTE_POINTS) return
        routePoints.add(
            mapOf(
                "lat" to location.latitude,
                "lng" to location.longitude,
                "timestamp" to System.currentTimeMillis(),
                "altitude" to if (location.hasAltitude()) location.altitude else null,
                "speed" to if (location.hasSpeed()) location.speed.toDouble() else null
            ).filterValues { it != null } as Map<String, Any>
        )
    }

    private fun currentElapsedMs(): Long {
        if (!isRunning) return accumulatedElapsedMs
        return if (isPaused) {
            accumulatedElapsedMs
        } else {
            accumulatedElapsedMs + (SystemClock.elapsedRealtime() - activeSegmentStartElapsedMs)
        }
    }

    private fun displayCalories(): Int {
        // Never report fake calories when Location is OFF or when stationary (< 5m moved)
        if (!useLocation || totalDistanceMeters < 5.0) return 0
        return accumulatedCalories.roundToInt()
    }

    fun getCurrentSnapshot(includeFullRoute: Boolean = true): Map<String, Any?> {
        return buildSnapshot(
            overrideElapsedMs = currentElapsedMs(),
            status = when {
                !isRunning -> "idle"
                isPaused -> "paused"
                else -> "running"
            },
            cancelledBySystem = false,
            includeFullRoute = includeFullRoute
        )
    }

    private fun buildSnapshot(
        overrideElapsedMs: Long,
        status: String,
        cancelledBySystem: Boolean,
        includeFullRoute: Boolean
    ): Map<String, Any?> {
        val elapsedSec = (overrideElapsedMs / 1000L).toInt().coerceAtLeast(0)
        val lastPt = lastLocation
        val pointsPayload: List<Map<String, Any>>
        val isIncremental: Boolean

        if (includeFullRoute) {
            pointsPayload = routePoints.toList()
            lastEmittedPointCount = routePoints.size
            isIncremental = false
        } else {
            val fromIndex = lastEmittedPointCount.coerceIn(0, routePoints.size)
            pointsPayload = if (fromIndex < routePoints.size) {
                routePoints.subList(fromIndex, routePoints.size).toList()
            } else {
                emptyList()
            }
            lastEmittedPointCount = routePoints.size
            isIncremental = true
        }

        return mapOf(
            "status" to status,
            "isRunning" to isRunning,
            "isPaused" to isPaused,
            "useLocation" to useLocation,
            "startEpochMs" to startEpochMs,
            "elapsedSeconds" to elapsedSec,
            "distanceMeters" to totalDistanceMeters,
            "currentSpeedMps" to currentSpeedMps,
            "calories" to displayCalories(),
            "accuracyMeters" to lastAccuracyMeters?.toDouble(),
            "currentLat" to lastPt?.latitude,
            "currentLng" to lastPt?.longitude,
            "incremental" to isIncremental,
            "routePoints" to pointsPayload,
            "cancelledBySystem" to cancelledBySystem
        )
    }

    private fun emitState() {
        val hasListener = stateListener != null
        val snapshot = getCurrentSnapshot(includeFullRoute = !hasListener)
        lastSnapshot = if (hasListener) null else snapshot
        stateListener?.invoke(snapshot)
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "MyWorkouts:RunTrackingWakeLock"
            ).apply {
                setReferenceCounted(false)
                acquire(6 * 60 * 60 * 1000L) // Max 6h safety timeout
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Live Run Tracking",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Shows live distance, pace, and elapsed time during your run"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun updateNotification(force: Boolean = false) {
        val now = SystemClock.elapsedRealtime()
        if (!force && now - lastNotificationUpdateElapsedMs < MIN_NOTIFICATION_UPDATE_INTERVAL_MS) {
            return
        }
        lastNotificationUpdateElapsedMs = now
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: SecurityException) {
        }
    }

    private fun buildNotification(): Notification {
        val elapsedMs = currentElapsedMs()
        val elapsedSec = (elapsedMs / 1000L).toInt().coerceAtLeast(0)
        val unitDivisor = if (useMiles) 1609.344 else 1000.0
        val unitLabel = if (useMiles) "mi" else "km"
        val distUnit = totalDistanceMeters / unitDivisor

        val distFormatted = String.format(Locale.US, "%.2f %s", distUnit, unitLabel)
        val shortChipText = if (useLocation && totalDistanceMeters >= 5.0) {
            if (distUnit >= 10.0) {
                String.format(Locale.US, "%.1f%s", distUnit, unitLabel)
            } else {
                String.format(Locale.US, "%.2f%s", distUnit, unitLabel)
            }
        } else {
            formatShortDuration(elapsedSec)
        }

        val paceFormatted = computePaceText(elapsedSec, distUnit, unitLabel)
        val kcal = displayCalories()

        val title = when {
            isPaused && useLocation -> "Run Paused • $distFormatted"
            isPaused -> "Timer Paused • ${formatClock(elapsedSec)}"
            useLocation -> "Running • $distFormatted"
            else -> "Timer Mode • ${formatClock(elapsedSec)}"
        }

        val subtitle = when {
            !useLocation -> "Location Off • Stopwatch only"
            totalDistanceMeters < 5.0 -> "GPS Ready • Stationary • 0 kcal"
            else -> "$paceFormatted • $kcal kcal"
        }

        val openPendingIntent = cachedOpenPi ?: PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ).also { cachedOpenPi = it }

        val toggleActionPendingIntent = if (isPaused) {
            cachedResumePi ?: PendingIntent.getService(
                this,
                1,
                Intent(this, RunTrackingService::class.java).apply { action = ACTION_RESUME },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            ).also { cachedResumePi = it }
        } else {
            cachedPausePi ?: PendingIntent.getService(
                this,
                3,
                Intent(this, RunTrackingService::class.java).apply { action = ACTION_PAUSE },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            ).also { cachedPausePi = it }
        }

        val stopPendingIntent = cachedStopPi ?: PendingIntent.getService(
            this,
            2,
            Intent(this, RunTrackingService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ).also { cachedStopPi = it }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_run_notification)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(openPendingIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis() - elapsedMs)
            .setUsesChronometer(!isPaused)
            .setRequestPromotedOngoing(true)
            .setShortCriticalText(shortChipText.take(7))
            .addAction(
                0,
                if (isPaused) "Resume" else "Pause",
                toggleActionPendingIntent
            )
            .addAction(
                0,
                "Finish",
                stopPendingIntent
            )

        // Only attach distance ProgressStyle when GPS location is ON (stays at 0 if stationary!).
        // Never show a fake moving tracker progress bar in Location-Off Timer Mode.
        if (useLocation) {
            val lapProgress = when {
                totalDistanceMeters < 5.0 -> 0
                targetDistanceMeters > 0.0 ->
                    ((totalDistanceMeters / targetDistanceMeters) * 100.0).roundToInt().coerceIn(0, 100)
                else ->
                    (((totalDistanceMeters % unitDivisor) / unitDivisor) * 100.0).roundToInt().coerceIn(0, 100)
            }

            val progressStyle = NotificationCompat.ProgressStyle()
            progressStyle.setProgress(lapProgress)
            progressStyle.setProgressTrackerIcon(
                cachedTrackerIcon ?: IconCompat.createWithResource(
                    this@RunTrackingService,
                    R.drawable.ic_run_notification
                ).also { cachedTrackerIcon = it }
            )
            val completedColor = progressColorArgb
            val remainingColor = REMAINING_BAR_COLOR
            val completedLen = lapProgress.coerceAtLeast(1)
            val remainingLen = (100 - lapProgress).coerceAtLeast(1)
            if (lapProgress <= 0) {
                progressStyle.setProgressSegments(
                    listOf(NotificationCompat.ProgressStyle.Segment(100).setColor(remainingColor))
                )
            } else if (lapProgress >= 100) {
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
        }

        return builder.build()
    }

    private fun computePaceText(elapsedSec: Int, distUnit: Double, unitLabel: String): String {
        if (distUnit < 0.02 || elapsedSec <= 0) return "--:-- /$unitLabel"
        val secPerUnit = (elapsedSec / distUnit).roundToInt().coerceIn(0, 5999)
        val mins = secPerUnit / 60
        val secs = secPerUnit % 60
        return String.format(Locale.US, "%d:%02d /%s", mins, secs, unitLabel)
    }

    private fun formatClock(totalSeconds: Int): String {
        val h = totalSeconds / 3600
        val m = (totalSeconds % 3600) / 60
        val s = totalSeconds % 60
        return if (h > 0) {
            String.format(Locale.US, "%d:%02d:%02d", h, m, s)
        } else {
            String.format(Locale.US, "%02d:%02d", m, s)
        }
    }

    private fun formatShortDuration(totalSeconds: Int): String {
        val m = totalSeconds / 60
        val s = totalSeconds % 60
        return if (m >= 60) {
            "${m / 60}h${m % 60}m"
        } else {
            String.format(Locale.US, "%d:%02d", m, s)
        }
    }
}
