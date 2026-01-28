package com.mobilestat.mobilestat

import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.mobilestat/device_info"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBatteryTemperature" -> {
                    val temp = getBatteryTemperature()
                    result.success(temp)
                }
                "getCpuTemperature" -> {
                    val temp = getCpuTemperature()
                    result.success(temp)
                }
                "getCpuFrequencies" -> {
                    val freqs = getCpuFrequencies()
                    result.success(freqs)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun getBatteryTemperature(): Double? {
        return try {
            val intentFilter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            val batteryStatus = registerReceiver(null, intentFilter)
            val temp = batteryStatus?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1) ?: -1
            if (temp > 0) {
                temp / 10.0 // Convert from tenths of degree to degrees
            } else {
                null
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun getCpuTemperature(): Double? {
        // Try various thermal zone paths
        val thermalPaths = mutableListOf<String>()
        
        // Add thermal_zone paths
        for (i in 0..30) {
            thermalPaths.add("/sys/class/thermal/thermal_zone$i/temp")
            thermalPaths.add("/sys/devices/virtual/thermal/thermal_zone$i/temp")
        }
        
        // Add CPU-specific paths for various SoCs
        thermalPaths.addAll(listOf(
            "/sys/class/hwmon/hwmon0/temp1_input",
            "/sys/class/hwmon/hwmon1/temp1_input",
            "/sys/devices/system/cpu/cpu0/cpufreq/cpu_temp",
            "/sys/devices/platform/mtktscpu/temp",
            "/sys/devices/platform/mtktsAP/temp"
        ))

        for (path in thermalPaths) {
            try {
                val file = File(path)
                if (file.exists() && file.canRead()) {
                    val content = file.readText().trim()
                    val temp = content.toIntOrNull()
                    if (temp != null && temp > 0) {
                        // Temperature values can be in millidegrees or degrees
                        val celsius = if (temp > 1000) temp / 1000.0 else temp.toDouble()
                        // Return first reasonable CPU temperature (20-100°C)
                        if (celsius in 20.0..110.0) {
                            return celsius
                        }
                    }
                }
            } catch (e: Exception) {
                // Continue to next path
            }
        }
        
        return null
    }

    private fun getCpuFrequencies(): Map<String, Any> {
        val result = mutableMapOf<String, Any>()
        val currentFreqs = mutableMapOf<Int, Long>()
        val minFreqs = mutableMapOf<Int, Long>()
        val maxFreqs = mutableMapOf<Int, Long>()

        val numCores = Runtime.getRuntime().availableProcessors()
        
        for (i in 0 until numCores) {
            // Try different paths for frequency
            val freqPaths = listOf(
                "/sys/devices/system/cpu/cpu$i/cpufreq/scaling_cur_freq",
                "/sys/devices/system/cpu/cpu$i/cpufreq/cpuinfo_cur_freq",
                "/sys/devices/system/cpu/cpufreq/policy$i/scaling_cur_freq"
            )
            
            for (path in freqPaths) {
                try {
                    val file = File(path)
                    if (file.exists() && file.canRead()) {
                        val freq = file.readText().trim().toLongOrNull()
                        if (freq != null && freq > 0) {
                            currentFreqs[i] = freq / 1000 // Convert to MHz
                            break
                        }
                    }
                } catch (e: Exception) {
                    // Continue
                }
            }

            // Min frequency
            val minPaths = listOf(
                "/sys/devices/system/cpu/cpu$i/cpufreq/scaling_min_freq",
                "/sys/devices/system/cpu/cpu$i/cpufreq/cpuinfo_min_freq",
                "/sys/devices/system/cpu/cpufreq/policy$i/scaling_min_freq"
            )
            
            for (path in minPaths) {
                try {
                    val file = File(path)
                    if (file.exists() && file.canRead()) {
                        val freq = file.readText().trim().toLongOrNull()
                        if (freq != null && freq > 0) {
                            minFreqs[i] = freq / 1000
                            break
                        }
                    }
                } catch (e: Exception) {
                    // Continue
                }
            }

            // Max frequency
            val maxPaths = listOf(
                "/sys/devices/system/cpu/cpu$i/cpufreq/scaling_max_freq",
                "/sys/devices/system/cpu/cpu$i/cpufreq/cpuinfo_max_freq",
                "/sys/devices/system/cpu/cpufreq/policy$i/scaling_max_freq"
            )
            
            for (path in maxPaths) {
                try {
                    val file = File(path)
                    if (file.exists() && file.canRead()) {
                        val freq = file.readText().trim().toLongOrNull()
                        if (freq != null && freq > 0) {
                            maxFreqs[i] = freq / 1000
                            break
                        }
                    }
                } catch (e: Exception) {
                    // Continue
                }
            }
        }

        result["current"] = currentFreqs.mapKeys { it.key.toString() }
        result["min"] = minFreqs.mapKeys { it.key.toString() }
        result["max"] = maxFreqs.mapKeys { it.key.toString() }
        result["coreCount"] = numCores

        return result
    }
}
