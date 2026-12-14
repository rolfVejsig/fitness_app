package com.example.fitness_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

class StepCounterForegroundService : Service(), SensorEventListener {
    companion object {
        private const val TAG = "FitnessStepService"
        private const val CHANNEL_ID = "fitness_step_tracking"
        private const val NOTIFICATION_ID = 7412
        private const val PREFERENCES = "fitness_step_service"
        private const val ACTIVE_USER = "active_user_id"
        private const val API_BASE_URL = "api_base_url"
        const val EXTRA_USER_ID = "user_id"
        const val EXTRA_API_BASE_URL = "api_base_url"

        fun stop(context: Context) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .edit()
                .remove(ACTIVE_USER)
                .remove(API_BASE_URL)
                .apply()
            context.stopService(Intent(context, StepCounterForegroundService::class.java))
        }
    }

    private val executor = Executors.newSingleThreadScheduledExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val preferences by lazy {
        getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
    }
    private lateinit var sensorManager: SensorManager
    private var sensorRegistered = false
    @Volatile private var activeUserId: String? = null
    @Volatile private var apiBaseUrl: String? = null
    @Volatile private var generation = 0
    private var stateDate: String? = null
    private var baseline: Int? = null
    private var lastRaw: Int? = null
    private var offset = 0
    private var steps = 0
    private var lastSavedSteps = -1
    private var lastSyncAttempt = 0L
    private var lastNotificationSteps = -1
    private var periodicSync: ScheduledFuture<*>? = null

    override fun onCreate() {
        super.onCreate()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val savedUserId = preferences.getString(ACTIVE_USER, null)
        val savedBaseUrl = preferences.getString(API_BASE_URL, null)
        val userId = intent?.getStringExtra(EXTRA_USER_ID) ?: savedUserId
        val baseUrl = intent?.getStringExtra(EXTRA_API_BASE_URL) ?: savedBaseUrl
        if (userId.isNullOrBlank() || baseUrl.isNullOrBlank()) {
            stopSelf(startId)
            return START_NOT_STICKY
        }

        startAsForeground()
        if (userId != activeUserId || baseUrl != apiBaseUrl || !sensorRegistered) {
            sensorManager.unregisterListener(this)
            sensorRegistered = false
            activeUserId = userId
            apiBaseUrl = baseUrl
            generation += 1
            val currentGeneration = generation
            preferences.edit()
                .putString(ACTIVE_USER, userId)
                .putString(API_BASE_URL, baseUrl)
                .apply()
            StepCounterEventBridge.clear()
            periodicSync?.cancel(false)
            executor.execute {
                if (currentGeneration == generation) {
                    prepareTracking(userId, baseUrl, currentGeneration)
                }
            }
        }
        return START_STICKY
    }

    private fun prepareTracking(userId: String, baseUrl: String, currentGeneration: Int) {
        val today = today()
        val prefix = statePrefix(userId)
        val remoteSteps = try {
            getDailySteps(baseUrl, userId, today)
        } catch (error: Exception) {
            Log.w(TAG, "Could not load today's saved steps.", error)
            null
        }
        if (currentGeneration != generation) return

        val savedDate = preferences.getString("${prefix}date", null)
        val savedBaseline = preferences.readInt("${prefix}baseline")
        val savedLastRaw = preferences.readInt("${prefix}last_raw")
        val savedOffset = preferences.readInt("${prefix}offset")
        val savedSteps = preferences.readInt("${prefix}steps")
        stateDate = today
        if (savedDate == today && savedBaseline != null && savedLastRaw != null &&
            savedOffset != null && savedSteps != null
        ) {
            baseline = savedBaseline
            lastRaw = savedLastRaw
            offset = savedOffset
            steps = savedSteps
            if (remoteSteps != null && remoteSteps > steps) {
                baseline = null
                lastRaw = null
                offset = remoteSteps
                steps = remoteSteps
            }
        } else {
            baseline = null
            lastRaw = null
            offset = remoteSteps ?: 0
            steps = remoteSteps ?: 0
        }
        lastSavedSteps = remoteSteps ?: -1
        lastSyncAttempt = SystemClock.elapsedRealtime()
        saveState(userId)

        val sensor = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sensor == null) {
            updateNotification("This device does not have a step counter sensor.")
            mainHandler.post { stopSelf() }
            return
        }
        mainHandler.post {
            if (currentGeneration != generation) return@post
            sensorRegistered = sensorManager.registerListener(
                this,
                sensor,
                SensorManager.SENSOR_DELAY_NORMAL,
            )
            if (!sensorRegistered) {
                updateNotification("Could not start the step counter sensor.")
                stopSelf()
            } else {
                StepCounterEventBridge.send(steps)
                updateNotification("${formatSteps(steps)} steps today")
            }
        }
        periodicSync = executor.scheduleAtFixedRate(
            {
                if (currentGeneration == generation) {
                    syncSteps(userId, baseUrl, today())
                }
            },
            30,
            30,
            TimeUnit.SECONDS,
        )
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_STEP_COUNTER || event.values.isEmpty()) return
        val rawSteps = event.values[0].toInt()
        val userId = activeUserId ?: return
        val baseUrl = apiBaseUrl ?: return
        val currentGeneration = generation
        executor.execute {
            if (currentGeneration == generation) {
                processSteps(rawSteps, userId, baseUrl, currentGeneration)
            }
        }
    }

    private fun processSteps(
        rawSteps: Int,
        userId: String,
        baseUrl: String,
        currentGeneration: Int,
    ) {
        if (rawSteps < 0 || currentGeneration != generation) return
        val currentDate = today()
        if (stateDate != currentDate) {
            val remoteSteps = try {
                getDailySteps(baseUrl, userId, currentDate)
            } catch (error: Exception) {
                Log.w(TAG, "Could not load steps for the new day.", error)
                null
            }
            stateDate = currentDate
            offset = remoteSteps ?: 0
            steps = remoteSteps ?: 0
            baseline = rawSteps
            lastRaw = rawSteps
            lastSavedSteps = remoteSteps ?: -1
        } else if (baseline == null || lastRaw == null) {
            offset = steps
            baseline = rawSteps
            lastRaw = rawSteps
        } else if (rawSteps < lastRaw!!) {
            offset = steps
            baseline = rawSteps
        }

        val nextSteps = offset + rawSteps - (baseline ?: rawSteps)
        steps = maxOf(steps, nextSteps, offset)
        lastRaw = rawSteps
        saveState(userId)
        StepCounterEventBridge.send(steps)

        if (steps / 100 != lastNotificationSteps / 100) {
            lastNotificationSteps = steps
            mainHandler.post { updateNotification("${formatSteps(steps)} steps today") }
        }
        syncSteps(userId, baseUrl, currentDate)
    }

    private fun syncSteps(userId: String, baseUrl: String, date: String) {
        if (steps <= lastSavedSteps) return
        val now = SystemClock.elapsedRealtime()
        val hasBatchOfSteps = steps - lastSavedSteps >= 25
        val retryDue = now - lastSyncAttempt >= 30_000
        if (lastSavedSteps >= 0 && !hasBatchOfSteps && !retryDue) return
        lastSyncAttempt = now
        try {
            putDailySteps(baseUrl, userId, date, steps)
            lastSavedSteps = steps
            preferences.edit()
                .putInt("${statePrefix(userId)}last_saved_steps", steps)
                .apply()
            mainHandler.post { updateNotification("${formatSteps(steps)} steps today") }
        } catch (error: Exception) {
            Log.w(TAG, "Could not sync steps; will retry in the background.", error)
            mainHandler.post {
                updateNotification("${formatSteps(steps)} steps today - sync pending")
            }
        }
    }

    private fun saveState(userId: String) {
        val prefix = statePrefix(userId)
        preferences.edit()
            .putString("${prefix}date", stateDate)
            .putInt("${prefix}offset", offset)
            .putInt("${prefix}steps", steps)
            .apply {
                baseline?.let { putInt("${prefix}baseline", it) }
                lastRaw?.let { putInt("${prefix}last_raw", it) }
            }
    }

    private fun getDailySteps(baseUrl: String, userId: String, date: String): Int {
        val encodedUserId = URLEncoder.encode(userId, Charsets.UTF_8.name())
        val response = request(
            "$baseUrl/api/steps/$encodedUserId?date=$date",
            "GET",
        )
        return response.getInt("steps")
    }

    private fun putDailySteps(baseUrl: String, userId: String, date: String, value: Int) {
        val response = JSONObject()
            .put("user_id", userId)
            .put("step_date", date)
            .put("steps", value)
        request("$baseUrl/api/steps", "PUT", response.toString())
    }

    private fun request(url: String, method: String, body: String? = null): JSONObject {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.connectTimeout = 5000
            connection.readTimeout = 5000
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            }
            val statusCode = connection.responseCode
            val responseStream = if (statusCode in 200..299) {
                connection.inputStream
            } else {
                connection.errorStream
            }
            val responseBody = responseStream?.bufferedReader()?.use { it.readText() }.orEmpty()
            if (statusCode !in 200..299) {
                throw IOException("The step API returned HTTP $statusCode: $responseBody")
            }
            return if (responseBody.isBlank()) JSONObject() else JSONObject(responseBody)
        } finally {
            connection.disconnect()
        }
    }

    private fun startAsForeground() {
        val notification = buildNotification("Step counting is active.")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Step counting",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Shows that background step counting is active."
            setShowBadge(false)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun buildNotification(message: String): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
        val pendingIntent = launchIntent?.let {
            PendingIntent.getActivity(this, 0, it, flags)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_menu_directions)
            .setContentTitle("Fitness step tracking")
            .setContentText(message)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun updateNotification(message: String) {
        val manager = getSystemService(NotificationManager::class.java)
        manager.notify(NOTIFICATION_ID, buildNotification(message))
    }

    private fun today(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun statePrefix(userId: String) = "steps_${userId}_"

    private fun formatSteps(value: Int): String =
        String.format(Locale.getDefault(), "%,d", value)

    private fun android.content.SharedPreferences.readInt(key: String): Int? =
        if (contains(key)) getInt(key, 0) else null

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        periodicSync?.cancel(false)
        sensorManager.unregisterListener(this)
        sensorRegistered = false
        executor.shutdown()
        super.onDestroy()
    }
}

object StepCounterEventBridge {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var eventSink: io.flutter.plugin.common.EventChannel.EventSink? = null
    @Volatile private var latestSteps: Int? = null

    fun listen(sink: io.flutter.plugin.common.EventChannel.EventSink) {
        eventSink = sink
        latestSteps?.let { sink.success(it) }
    }

    fun cancel() {
        eventSink = null
    }

    fun send(steps: Int) {
        latestSteps = steps
        mainHandler.post { eventSink?.success(steps) }
    }

    fun clear() {
        latestSteps = null
    }
}
