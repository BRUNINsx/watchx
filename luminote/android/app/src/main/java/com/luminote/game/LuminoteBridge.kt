package com.luminote.game

import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.util.Base64
import android.util.Log
import android.view.Display
import android.view.WindowManager
import android.webkit.JavascriptInterface
import android.webkit.WebView
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * `window.LuminoteNative` (ARCHITECTURE §9). Methods run on WebView's JavaBridge
 * thread; anything touching the window goes through runOnUiThread. Arguments are
 * primitives only (JS numbers arrive as Double).
 */
class LuminoteBridge(private val activity: MainActivity) {

    private val appContext: Context = activity.applicationContext

    @Volatile
    private var lastRequestedHz = 0.0

    // ------------------------------------------------------------------ display

    @JavascriptInterface
    fun getDisplayInfo(): String {
        val json = JSONObject()
        try {
            val display = currentDisplay()
            val mode = display?.mode
            val rates = sameResolutionModes(display).map { it.refreshRate.toDouble() }.distinct().sorted()
            val (w, h) = realSize(display)
            json.put("refreshRate", (display?.refreshRate ?: 60f).toDouble())
            json.put("supportedRates", JSONArray(rates.map { round1(it) }))
            json.put("widthPx", w)
            json.put("heightPx", h)
            json.put("density", activity.resources.displayMetrics.density.toDouble())
            json.put("modeId", mode?.modeId ?: -1)
            json.put("requestedRate", lastRequestedHz)
            json.put("source", "native")
        } catch (e: Exception) {
            Log.w(TAG, "getDisplayInfo", e)
            json.put("refreshRate", 60.0)
            json.put("supportedRates", JSONArray(listOf(60.0)))
            json.put("source", "native")
        }
        return json.toString()
    }

    /**
     * Picks the display mode with the same resolution and the highest rate ≤ hz
     * (hz ≤ 0 → the highest rate available). Falls back to the lowest rate when
     * nothing is ≤ hz.
     */
    @JavascriptInterface
    fun setPreferredRefreshRate(hz: Double) {
        lastRequestedHz = hz
        activity.runOnUiThread {
            try {
                val display = currentDisplay() ?: return@runOnUiThread
                val modes = sameResolutionModes(display)
                if (modes.isEmpty()) return@runOnUiThread
                val chosen = if (hz <= 0.0) {
                    modes.maxByOrNull { it.refreshRate }
                } else {
                    modes.filter { it.refreshRate <= hz + 0.5 }.maxByOrNull { it.refreshRate }
                        ?: modes.minByOrNull { it.refreshRate }
                } ?: return@runOnUiThread
                val lp = activity.window.attributes
                if (lp.preferredDisplayModeId != chosen.modeId || lp.preferredRefreshRate != chosen.refreshRate) {
                    lp.preferredDisplayModeId = chosen.modeId
                    lp.preferredRefreshRate = chosen.refreshRate
                    activity.window.attributes = lp
                }
                Log.i(TAG, "display mode ${chosen.modeId} @ ${chosen.refreshRate} Hz (pedido $hz)")
            } catch (e: Exception) {
                Log.w(TAG, "setPreferredRefreshRate", e)
            }
        }
    }

    // ------------------------------------------------------------------ haptics / screen

    @JavascriptInterface
    fun vibrate(ms: Double, amplitude: Double) {
        val dur = ms.toLong().coerceIn(1L, 400L)
        val amp = amplitude.toInt().coerceIn(1, 255)
        try {
            val vib = vibrator() ?: return
            if (!vib.hasVibrator()) return
            val effect = if (vib.hasAmplitudeControl()) {
                VibrationEffect.createOneShot(dur, amp)
            } else {
                VibrationEffect.createOneShot(dur, VibrationEffect.DEFAULT_AMPLITUDE)
            }
            vib.vibrate(effect)
        } catch (e: Exception) {
            Log.w(TAG, "vibrate", e)
        }
    }

    @JavascriptInterface
    fun setKeepScreenOn(on: Boolean) {
        activity.runOnUiThread {
            if (on) activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    // ------------------------------------------------------------------ files

    /** Saves to Downloads/Luminote (API 29+: MediaStore) or the app's external files dir. */
    @JavascriptInterface
    fun saveFile(name: String, mime: String, base64: String): Boolean {
        val safeName = name.replace(Regex("[^A-Za-z0-9._ \\-()\\[\\]]"), "_").take(120).ifBlank { "luminote.bin" }
        val ok = try {
            val bytes = Base64.decode(base64, Base64.DEFAULT)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val resolver = appContext.contentResolver
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
                    put(MediaStore.MediaColumns.MIME_TYPE, mime.ifBlank { "application/octet-stream" })
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Luminote")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("MediaStore insert falhou")
                resolver.openOutputStream(uri)?.use { it.write(bytes) } ?: throw IllegalStateException("sem stream")
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } else {
                val dir = File(appContext.getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "Luminote")
                dir.mkdirs()
                File(dir, safeName).writeBytes(bytes)
            }
            true
        } catch (e: Exception) {
            Log.w(TAG, "saveFile", e)
            false
        }
        activity.runOnUiThread {
            val msg = if (ok) activity.getString(R.string.file_saved, safeName) else activity.getString(R.string.file_save_failed)
            Toast.makeText(activity, msg, Toast.LENGTH_SHORT).show()
        }
        return ok
    }

    @JavascriptInterface
    fun exitApp() {
        activity.runOnUiThread { activity.finish() }
    }

    // ------------------------------------------------------------------ power / audio / app

    @JavascriptInterface
    fun getPowerInfo(): String {
        val json = JSONObject()
        try {
            val bm = appContext.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            if (bm != null) {
                val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                if (pct in 0..100) json.put("batteryLevel", pct / 100.0)
                json.put("charging", bm.isCharging)
            }
            val pm = appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
            if (pm != null) {
                json.put("powerSave", pm.isPowerSaveMode)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    json.put("thermal", thermalName(pm.currentThermalStatus))
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val headroom = pm.getThermalHeadroom(10)
                    if (!headroom.isNaN()) json.put("thermalHeadroom", headroom.toDouble())
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "getPowerInfo", e)
        }
        return json.toString()
    }

    @JavascriptInterface
    fun getAudioInfo(): String {
        val json = JSONObject()
        try {
            val am = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)?.toIntOrNull()?.let { json.put("sampleRate", it) }
            am.getProperty(AudioManager.PROPERTY_OUTPUT_FRAMES_PER_BUFFER)?.toIntOrNull()?.let { json.put("framesPerBuffer", it) }
            val pm = appContext.packageManager
            json.put("lowLatency", pm.hasSystemFeature(PackageManager.FEATURE_AUDIO_LOW_LATENCY))
            json.put("proAudio", pm.hasSystemFeature(PackageManager.FEATURE_AUDIO_PRO))
        } catch (e: Exception) {
            Log.w(TAG, "getAudioInfo", e)
        }
        return json.toString()
    }

    @JavascriptInterface
    fun getAppInfo(): String {
        val json = JSONObject()
        json.put("versionName", BuildConfig.VERSION_NAME)
        json.put("versionCode", BuildConfig.VERSION_CODE)
        json.put("sdkInt", Build.VERSION.SDK_INT)
        json.put("device", "${Build.MANUFACTURER} ${Build.MODEL}")
        WebView.getCurrentWebViewPackage()?.let { json.put("webView", "${it.packageName} ${it.versionName}") }
        return json.toString()
    }

    // ------------------------------------------------------------------ helpers

    private fun currentDisplay(): Display? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) activity.display
        else @Suppress("DEPRECATION") activity.windowManager.defaultDisplay

    private fun sameResolutionModes(display: Display?): List<Display.Mode> {
        if (display == null) return emptyList()
        val cur = display.mode
        return display.supportedModes.filter {
            it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight
        }
    }

    private fun realSize(display: Display?): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val b = activity.windowManager.currentWindowMetrics.bounds
            return b.width() to b.height()
        }
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION")
        display?.getRealMetrics(m)
        return m.widthPixels to m.heightPixels
    }

    private fun vibrator(): Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (appContext.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    private fun thermalName(status: Int): String = when (status) {
        PowerManager.THERMAL_STATUS_NONE -> "none"
        PowerManager.THERMAL_STATUS_LIGHT -> "light"
        PowerManager.THERMAL_STATUS_MODERATE -> "moderate"
        PowerManager.THERMAL_STATUS_SEVERE -> "severe"
        PowerManager.THERMAL_STATUS_CRITICAL -> "critical"
        PowerManager.THERMAL_STATUS_EMERGENCY -> "emergency"
        PowerManager.THERMAL_STATUS_SHUTDOWN -> "shutdown"
        else -> "unknown"
    }

    private fun round1(v: Double): Double = Math.round(v * 10.0) / 10.0

    companion object {
        private const val TAG = "LuminoteBridge"
    }
}
