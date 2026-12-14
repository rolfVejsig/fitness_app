package com.example.fitness_app

import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.fitness_app/step_counter",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val userId = call.argument<String>("userId")
                    val baseUrl = call.argument<String>("baseUrl")
                    if (userId.isNullOrBlank() || baseUrl.isNullOrBlank()) {
                        result.error("invalid_arguments", "A user ID and API URL are required.", null)
                        return@setMethodCallHandler
                    }
                    val sensorManager = getSystemService(SENSOR_SERVICE) as SensorManager
                    if (sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) == null) {
                        result.error(
                            "sensor_unavailable",
                            "This device does not have a step counter sensor.",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    val serviceIntent = Intent(
                        this,
                        StepCounterForegroundService::class.java,
                    ).apply {
                        putExtra(StepCounterForegroundService.EXTRA_USER_ID, userId)
                        putExtra(StepCounterForegroundService.EXTRA_API_BASE_URL, baseUrl)
                    }
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(serviceIntent)
                        } else {
                            startService(serviceIntent)
                        }
                        result.success(null)
                    } catch (error: SecurityException) {
                        result.error(
                            "permission_denied",
                            error.message ?: "Android denied background step tracking.",
                            null,
                        )
                    } catch (error: IllegalStateException) {
                        result.error(
                            "service_unavailable",
                            error.message ?: "Could not start background step tracking.",
                            null,
                        )
                    }
                }

                "stop" -> {
                    StepCounterForegroundService.stop(this)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.fitness_app/step_counter_events",
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                StepCounterEventBridge.listen(events)
            }

            override fun onCancel(arguments: Any?) {
                StepCounterEventBridge.cancel()
            }
        })
    }
}
