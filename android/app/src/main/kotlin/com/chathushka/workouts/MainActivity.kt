package com.chathushka.workouts

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationManager
import android.content.ComponentCallbacks2
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.chathushka.workouts/run_tracker"
        private const val EVENT_CHANNEL = "com.chathushka.workouts/run_tracker_events"
        private const val REST_METHOD_CHANNEL = "com.chathushka.workouts/rest_timer"
        private const val REST_EVENT_CHANNEL = "com.chathushka.workouts/rest_timer_events"
        private const val APP_ICON_CHANNEL = "com.chathushka.workouts/app_icon"
        private const val REQ_LOCATION_PERMISSION = 9001
        private const val REQ_NOTIFICATION_PERMISSION = 9002
    }

    private val iconAliasMap = mapOf(
        "dark" to "com.chathushka.workouts.MainActivityDark",
        "light" to "com.chathushka.workouts.MainActivityLight",
        "wireframe" to "com.chathushka.workouts.MainActivityWireframe",
        "neon" to "com.chathushka.workouts.MainActivityNeon",
        "volt" to "com.chathushka.workouts.MainActivityVolt",
        "midnight" to "com.chathushka.workouts.MainActivityMidnight",
        "ember" to "com.chathushka.workouts.MainActivityEmber",
        "legacy" to "com.chathushka.workouts.MainActivityLegacy"
    )

    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingNotificationResult: MethodChannel.Result? = null
    private var activeLocationSignal: CancellationSignal? = null
    private var eventSink: EventChannel.EventSink? = null
    private var restEventSink: EventChannel.EventSink? = null
    private var runStateCallback: ((Map<String, Any?>) -> Unit)? = null
    private var restStateCallback: ((Map<String, Any?>) -> Unit)? = null
    private val singleLocationExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    val cb: (Map<String, Any?>) -> Unit = { snapshot ->
                        runOnUiThread {
                            if (!isDestroyed && !isFinishing) {
                                eventSink?.success(snapshot)
                            }
                        }
                    }
                    runStateCallback = cb
                    RunTrackingService.stateListener = cb
                    // Immediately push current full state if service is active
                    val active = RunTrackingService.currentInstance?.getCurrentSnapshot(includeFullRoute = true)
                        ?: RunTrackingService.lastSnapshot
                    if (active != null) {
                        events?.success(active)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    val cb = runStateCallback
                    if (cb != null && RunTrackingService.stateListener === cb) {
                        RunTrackingService.stateListener = null
                    }
                    runStateCallback = null
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, REST_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleRestMethodCall(call, result)
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, APP_ICON_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleAppIconMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, REST_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    restEventSink = events
                    val cb: (Map<String, Any?>) -> Unit = { snapshot ->
                        runOnUiThread {
                            if (!isDestroyed && !isFinishing) {
                                restEventSink?.success(snapshot)
                            }
                        }
                    }
                    restStateCallback = cb
                    RestTimerService.stateListener = cb
                    val active = RestTimerService.currentInstance?.getCurrentSnapshot()
                        ?: RestTimerService.lastSnapshot
                    if (active != null) {
                        events?.success(active)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    val cb = restStateCallback
                    if (cb != null && RestTimerService.stateListener === cb) {
                        RestTimerService.stateListener = null
                    }
                    restStateCallback = null
                    restEventSink = null
                }
            })
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasLocationPermission" -> {
                result.success(RunTrackingService.hasLocationPermission(this))
            }
            "isLocationServiceEnabled" -> {
                val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                val enabled = lm.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
                result.success(enabled)
            }
            "requestLocationPermission" -> {
                if (RunTrackingService.hasLocationPermission(this)) {
                    result.success(true)
                    return
                }
                pendingLocationResult?.error("CANCELLED", "Superseded", null)
                pendingLocationResult = result
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION
                    ),
                    REQ_LOCATION_PERMISSION
                )
            }
            "requestNotificationPermission" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    result.success(true)
                    return
                }
                val granted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    result.success(true)
                    return
                }
                pendingNotificationResult?.error("CANCELLED", "Superseded", null)
                pendingNotificationResult = result
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQ_NOTIFICATION_PERMISSION
                )
            }
            "canPostPromotedNotifications" -> {
                if (Build.VERSION.SDK_INT >= 36) {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    result.success(nm.canPostPromotedNotifications())
                } else {
                    result.success(false)
                }
            }
            "getCurrentFix" -> {
                fetchSingleFix(result)
            }
            "startRun" -> {
                val useLocation = call.argument<Boolean>("useLocation") ?: false
                val useMiles = call.argument<Boolean>("useMiles") ?: false
                val rawTarget = call.argument<Double>("targetDistanceMeters") ?: 0.0
                val targetDistanceMeters = if (rawTarget.isFinite()) rawTarget.coerceIn(0.0, 500_000.0) else 0.0
                val weightKg = call.argument<Double>("weightKg") ?: 70.0
                val heightCm = call.argument<Double>("heightCm") ?: 170.0
                val age = call.argument<Int>("age") ?: 28
                val sex = call.argument<String>("sex") ?: "unspecified"
                val progressColorArgb = call.argument<Number>("progressColorArgb")?.toInt() ?: 0xFFFFFFFF.toInt()
                val intent = Intent(this, RunTrackingService::class.java).apply {
                    action = RunTrackingService.ACTION_START
                    putExtra(RunTrackingService.EXTRA_USE_LOCATION, useLocation)
                    putExtra(RunTrackingService.EXTRA_USE_MILES, useMiles)
                    putExtra(RunTrackingService.EXTRA_TARGET_DISTANCE_M, targetDistanceMeters)
                    putExtra(RunTrackingService.EXTRA_WEIGHT_KG, weightKg)
                    putExtra(RunTrackingService.EXTRA_HEIGHT_CM, heightCm)
                    putExtra(RunTrackingService.EXTRA_AGE, age)
                    putExtra(RunTrackingService.EXTRA_SEX, sex)
                    putExtra(RunTrackingService.EXTRA_PROGRESS_COLOR, progressColorArgb)
                }
                ContextCompat.startForegroundService(this, intent)
                result.success(true)
            }
            "updateRunConfig" -> {
                if (RunTrackingService.currentInstance != null) {
                    val useMiles = call.argument<Boolean>("useMiles") ?: false
                    val rawTarget = call.argument<Double>("targetDistanceMeters") ?: 0.0
                val targetDistanceMeters = if (rawTarget.isFinite()) rawTarget.coerceIn(0.0, 500_000.0) else 0.0
                    val weightKg = call.argument<Double>("weightKg") ?: 70.0
                    val heightCm = call.argument<Double>("heightCm") ?: 170.0
                    val age = call.argument<Int>("age") ?: 28
                    val sex = call.argument<String>("sex") ?: "unspecified"
                    val progressColorArgb = call.argument<Number>("progressColorArgb")?.toInt() ?: 0xFFFFFFFF.toInt()
                    startService(Intent(this, RunTrackingService::class.java).apply {
                        action = RunTrackingService.ACTION_UPDATE_CONFIG
                        putExtra(RunTrackingService.EXTRA_USE_MILES, useMiles)
                        putExtra(RunTrackingService.EXTRA_TARGET_DISTANCE_M, targetDistanceMeters)
                        putExtra(RunTrackingService.EXTRA_WEIGHT_KG, weightKg)
                        putExtra(RunTrackingService.EXTRA_HEIGHT_CM, heightCm)
                        putExtra(RunTrackingService.EXTRA_AGE, age)
                        putExtra(RunTrackingService.EXTRA_SEX, sex)
                        putExtra(RunTrackingService.EXTRA_PROGRESS_COLOR, progressColorArgb)
                    })
                }
                result.success(true)
            }
            "pauseRun" -> {
                if (RunTrackingService.currentInstance != null) {
                    try {
                        startService(Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_PAUSE
                        })
                    } catch (_: IllegalStateException) {
                    }
                }
                result.success(true)
            }
            "resumeRun" -> {
                if (RunTrackingService.currentInstance != null) {
                    try {
                        startService(Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_RESUME
                        })
                    } catch (_: IllegalStateException) {
                    }
                }
                result.success(true)
            }
            "stopRun" -> {
                if (RunTrackingService.currentInstance != null) {
                    try {
                        startService(Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_STOP
                        })
                    } catch (_: IllegalStateException) {
                    }
                }
                result.success(true)
            }
            "setRunLocationEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                if (RunTrackingService.currentInstance != null) {
                    try {
                        startService(Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_SET_USE_LOCATION
                            putExtra(RunTrackingService.EXTRA_USE_LOCATION, enabled)
                        })
                    } catch (_: IllegalStateException) {
                    }
                }
                result.success(true)
            }
            "getActiveRunState" -> {
                val snapshot = RunTrackingService.currentInstance?.getCurrentSnapshot(includeFullRoute = true)
                    ?: RunTrackingService.lastSnapshot
                result.success(snapshot)
            }
            "clearLastSnapshot" -> {
                RunTrackingService.lastSnapshot = null
                result.success(true)
            }
            "openHealthConnectSettings" -> {
                try {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        Intent("android.health.connect.action.MANAGE_HEALTH_PERMISSIONS").apply {
                            putExtra(Intent.EXTRA_PACKAGE_NAME, packageName)
                        }
                    } else {
                        Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS")
                    }
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    try {
                        val fallback = Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS").apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(fallback)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
            }
            "hasGoogleServicesConfig" -> {
                val resId = resources.getIdentifier("default_web_client_id", "string", packageName)
                result.success(resId != 0)
            }
            else -> result.notImplemented()
        }
    }

    @SuppressLint("MissingPermission")
    private fun fetchSingleFix(result: MethodChannel.Result) {
        if (!RunTrackingService.hasLocationPermission(this)) {
            result.success(null)
            return
        }
        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER
        )
        var bestLast: Location? = null
        for (p in providers) {
            try {
                if (lm.isProviderEnabled(p)) {
                    val loc = lm.getLastKnownLocation(p)
                    if (loc != null && (bestLast == null || loc.time > bestLast.time)) {
                        bestLast = loc
                    }
                }
            } catch (_: Exception) {
            }
        }
        if (bestLast != null) {
            result.success(
                mapOf(
                    "lat" to bestLast.latitude,
                    "lng" to bestLast.longitude,
                    "accuracy" to bestLast.accuracy.toDouble()
                )
            )
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val provider = if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                LocationManager.GPS_PROVIDER
            } else if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                LocationManager.NETWORK_PROVIDER
            } else {
                result.success(null)
                return
            }
            try {
                activeLocationSignal?.cancel()
                val signal = CancellationSignal()
                activeLocationSignal = signal
                val replied = java.util.concurrent.atomic.AtomicBoolean(false)
                lm.getCurrentLocation(provider, signal, singleLocationExecutor) { loc ->
                    if (!replied.compareAndSet(false, true)) return@getCurrentLocation
                    runOnUiThread {
                        if (activeLocationSignal === signal) {
                            activeLocationSignal = null
                        }
                        if (isDestroyed || isFinishing) return@runOnUiThread
                        if (loc != null) {
                            result.success(
                                mapOf(
                                    "lat" to loc.latitude,
                                    "lng" to loc.longitude,
                                    "accuracy" to loc.accuracy.toDouble()
                                )
                            )
                        } else {
                            result.success(null)
                        }
                    }
                }
            } catch (_: Exception) {
                activeLocationSignal = null
                result.success(null)
            }
        } else {
            result.success(null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQ_LOCATION_PERMISSION -> {
                val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
                pendingLocationResult?.success(granted)
                pendingLocationResult = null
            }
            REQ_NOTIFICATION_PERMISSION -> {
                val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
                pendingNotificationResult?.success(granted)
                pendingNotificationResult = null
            }
        }
    }

    private fun handleRestMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasNotificationPermission" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    result.success(true)
                } else {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                }
            }
            "startRest" -> {
                val durationSeconds = call.argument<Int>("durationSeconds") ?: 60
                val exerciseName = call.argument<String>("exerciseName") ?: ""
                val dayId = call.argument<String>("dayId") ?: ""
                val dayName = call.argument<String>("dayName") ?: ""
                val progressColorArgb = call.argument<Number>("progressColorArgb")?.toInt() ?: 0xFFFFFFFF.toInt()
                val generation = ++RestTimerService.activeGeneration
                val intent = Intent(this, RestTimerService::class.java).apply {
                    action = RestTimerService.ACTION_START_REST
                    putExtra(RestTimerService.EXTRA_DURATION_SECONDS, durationSeconds)
                    putExtra(RestTimerService.EXTRA_EXERCISE_NAME, exerciseName)
                    putExtra(RestTimerService.EXTRA_DAY_ID, dayId)
                    putExtra(RestTimerService.EXTRA_DAY_NAME, dayName)
                    putExtra(RestTimerService.EXTRA_PROGRESS_COLOR, progressColorArgb)
                    putExtra(RestTimerService.EXTRA_GENERATION, generation)
                }
                ContextCompat.startForegroundService(this, intent)
                result.success(true)
            }
            "addRestSeconds" -> {
                val seconds = call.argument<Int>("seconds") ?: 15
                if (RestTimerService.currentInstance != null) {
                    try {
                        startService(Intent(this, RestTimerService::class.java).apply {
                            action = RestTimerService.ACTION_ADD_SECONDS
                            putExtra(RestTimerService.EXTRA_DURATION_SECONDS, seconds)
                        })
                    } catch (_: IllegalStateException) {
                    }
                }
                result.success(true)
            }
            "stopRest" -> {
                RestTimerService.stopFromApp(this)
                result.success(true)
            }
            "getActiveRestState" -> {
                val snapshot = RestTimerService.currentInstance?.getCurrentSnapshot()
                    ?: RestTimerService.lastSnapshot
                result.success(snapshot)
            }
            else -> result.notImplemented()
        }
    }

    private fun handleAppIconMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getAppIcon" -> {
                result.success(resolveActiveAppIcon())
            }
            "setAppIcon" -> {
                val iconId = call.argument<String>("iconId") ?: "dark"
                val targetKey = if (iconAliasMap.containsKey(iconId)) iconId else "dark"
                val targetClass = iconAliasMap.getValue(targetKey)
                val pm = packageManager

                try {
                    // Enable the target launcher alias FIRST so the launcher never sees 0 aliases
                    val targetComponent = ComponentName(packageName, targetClass)
                    if (pm.getComponentEnabledSetting(targetComponent) !=
                        PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    ) {
                        pm.setComponentEnabledSetting(
                            targetComponent,
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                            PackageManager.DONT_KILL_APP
                        )
                    }
                    for ((key, cls) in iconAliasMap) {
                        if (key != targetKey) {
                            val otherComponent = ComponentName(packageName, cls)
                            if (pm.getComponentEnabledSetting(otherComponent) !=
                                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                            ) {
                                pm.setComponentEnabledSetting(
                                    otherComponent,
                                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                    PackageManager.DONT_KILL_APP
                                )
                            }
                        }
                    }
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun resolveActiveAppIcon(): String {
        val pm = packageManager
        for ((key, cls) in iconAliasMap) {
            if (pm.getComponentEnabledSetting(ComponentName(packageName, cls)) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            ) {
                return key
            }
        }
        return "dark"
    }

    override fun onDestroy() {
        activeLocationSignal?.cancel()
        activeLocationSignal = null
        pendingLocationResult = null
        pendingNotificationResult = null
        val runCb = runStateCallback
        if (runCb != null && RunTrackingService.stateListener === runCb) {
            RunTrackingService.stateListener = null
        }
        runStateCallback = null
        val restCb = restStateCallback
        if (restCb != null && RestTimerService.stateListener === restCb) {
            RestTimerService.stateListener = null
        }
        restStateCallback = null
        eventSink = null
        restEventSink = null
        singleLocationExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        // Avoid forcing System.gc(); ART manages heap reclamation without UI pauses.
    }
}
