package com.mindflow.mind_flow

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class ThermalGuardBridge(
    private val activity: MainActivity
) {
    companion object {
        const val METHOD_CHANNEL = "mindflow/thermal_guard"
        const val EVENT_CHANNEL = "mindflow/thermal_guard_events"
    }

    private var eventSink: EventChannel.EventSink? = null
    private var batteryReceiver: BroadcastReceiver? = null
    private var thermalListener: PowerManager.OnThermalStatusChangedListener? = null
    private var latestBatteryTempC: Double? = null
    private var latestBatteryLevel: Int? = null
    private var latestCharging: Boolean = false
    private var latestThermalStatus: Int? = null

    fun configure(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getThermalSnapshot" -> result.success(buildSnapshot())
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    startMonitoring()
                    events?.success(buildSnapshot())
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    stopMonitoring()
                }
            })
    }

    fun dispose() {
        stopMonitoring()
    }

    private fun startMonitoring() {
        val powerManager = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            latestThermalStatus = powerManager.currentThermalStatus
            if (thermalListener == null) {
                thermalListener = PowerManager.OnThermalStatusChangedListener { status ->
                    latestThermalStatus = status
                    publishSnapshot()
                }
                powerManager.addThermalStatusListener(
                    activity.mainExecutor,
                    thermalListener!!
                )
            }
        }

        if (batteryReceiver == null) {
            batteryReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    updateBatteryFromIntent(intent)
                    publishSnapshot()
                }
            }
            val stickyIntent = activity.registerReceiver(
                batteryReceiver,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            )
            updateBatteryFromIntent(stickyIntent)
        }
    }

    private fun stopMonitoring() {
        batteryReceiver?.let { receiver ->
            try {
                activity.unregisterReceiver(receiver)
            } catch (_: IllegalArgumentException) {
            }
        }
        batteryReceiver = null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val powerManager = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
            thermalListener?.let { listener ->
                powerManager.removeThermalStatusListener(listener)
            }
        }
        thermalListener = null
    }

    private fun updateBatteryFromIntent(intent: Intent?) {
        if (intent == null) {
            return
        }
        val tempRaw = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
        latestBatteryTempC = if (tempRaw != Int.MIN_VALUE) tempRaw / 10.0 else null

        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        latestBatteryLevel = if (level >= 0 && scale > 0) {
            ((level * 100.0) / scale).toInt()
        } else {
            null
        }

        val status = intent.getIntExtra(
            BatteryManager.EXTRA_STATUS,
            BatteryManager.BATTERY_STATUS_UNKNOWN
        )
        latestCharging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
    }

    private fun publishSnapshot() {
        eventSink?.success(buildSnapshot())
    }

    private fun buildSnapshot(): Map<String, Any?> {
        return mapOf(
            "batteryTempC" to latestBatteryTempC,
            "batteryLevel" to latestBatteryLevel,
            "charging" to latestCharging,
            "source" to "android",
            "supportsNativeThermal" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q),
            "thermalStatus" to latestThermalStatus,
            "thermalStatusName" to thermalStatusName(latestThermalStatus),
            "manufacturer" to Build.MANUFACTURER,
            "brand" to Build.BRAND,
            "model" to Build.MODEL,
            "device" to Build.DEVICE,
            "product" to Build.PRODUCT,
            "hardware" to Build.HARDWARE,
            "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            "sdkInt" to Build.VERSION.SDK_INT,
            "fingerprint" to Build.FINGERPRINT,
        )
    }

    private fun thermalStatusName(status: Int?): String {
        return when (status) {
            PowerManager.THERMAL_STATUS_NONE -> "none"
            PowerManager.THERMAL_STATUS_LIGHT -> "light"
            PowerManager.THERMAL_STATUS_MODERATE -> "moderate"
            PowerManager.THERMAL_STATUS_SEVERE -> "severe"
            PowerManager.THERMAL_STATUS_CRITICAL -> "critical"
            PowerManager.THERMAL_STATUS_EMERGENCY -> "emergency"
            PowerManager.THERMAL_STATUS_SHUTDOWN -> "shutdown"
            null -> "unknown"
            else -> "unknown"
        }
    }
}
