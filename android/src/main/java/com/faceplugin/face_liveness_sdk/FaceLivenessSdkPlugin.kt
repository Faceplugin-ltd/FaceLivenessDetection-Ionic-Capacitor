package com.faceplugin.face_liveness_sdk

import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.activity.result.ActivityResult
import androidx.camera.core.CameraSelector
import com.faceplugin.face_liveness_sdk.passive.PassiveLivenessActivity
import com.faceplugin.faceliveness.active.ActiveCheck
import com.faceplugin.faceliveness.active.ActiveLivenessActivity
import com.faceplugin.faceliveness.active.ActiveLivenessOptions
import com.faceplugin.faceliveness.active.ActiveLivenessResult
import com.faceplugin.faceliveness.kit.FaceEngine
import com.faceplugin.faceliveness.kit.LicenseStatus
import com.faceplugin.facerecognitionsdk.FaceRecognitionSDK
import com.getcapacitor.JSArray
import com.getcapacitor.JSObject
import com.getcapacitor.Plugin
import com.getcapacitor.PluginCall
import com.getcapacitor.PluginMethod
import com.getcapacitor.annotation.ActivityCallback
import com.getcapacitor.annotation.CapacitorPlugin

/**
 * Bridges Capacitor to the native FacePlugin liveness implementation.
 *
 * The engine and both camera screens are the native ones — [FaceEngine] from `face-liveness-kit`,
 * [ActiveLivenessActivity] from `face-liveness-active`, and [PassiveLivenessActivity], a port of
 * the native demo's passive screen. Nothing about liveness is re-implemented in the web layer, so
 * the camera preview, the anti-spoofing gate, the challenge sequence and the result card behave
 * exactly as they do in Face-LivenessDetection-Android.
 */
@CapacitorPlugin(name = "FaceLivenessSdk")
class FaceLivenessSdkPlugin : Plugin() {

    private val main = Handler(Looper.getMainLooper())

    // region engine

    @PluginMethod
    fun start(call: PluginCall) {
        val license = call.getString("license").orEmpty()
        if (license.isBlank()) {
            call.reject("A license key is required.", "E_LICENSE")
            return
        }
        // The kit activates and initialises on its own worker and calls back on the main thread.
        FaceEngine.start(context, license) { code ->
            call.resolve(JSObject().put("code", code))
        }
    }

    @PluginMethod
    fun licenseStatus(call: PluginCall) {
        FaceEngine.async {
            val status = FaceEngine.licenseStatus()
            main.post { call.resolve(status.toJSObject()) }
        }
    }

    @PluginMethod
    fun lastLicenseError(call: PluginCall) {
        call.resolve(JSObject().put("message", FaceEngine.lastLicenseError()))
    }

    @PluginMethod
    fun machineCode(call: PluginCall) {
        FaceEngine.async {
            val code = try {
                synchronized(FaceEngine.lock) { FaceRecognitionSDK.machineCode(context) }
            } catch (_: Throwable) {
                ""
            }
            main.post { call.resolve(JSObject().put("code", code.orEmpty())) }
        }
    }

    // endregion

    // region screens

    @PluginMethod
    fun startActiveLiveness(call: PluginCall) {
        val host = activity
        if (host == null) {
            call.reject("The screen needs a foreground Activity.", "E_NO_ACTIVITY")
            return
        }
        val lens = if (call.getBoolean("useFrontCamera", true) == false) {
            CameraSelector.LENS_FACING_BACK
        } else {
            CameraSelector.LENS_FACING_FRONT
        }
        val intent = ActiveLivenessActivity.intent(host, call.toOptions(), lens)
        // Capacitor keeps the call alive and hands it back to the callback below.
        startActivityForResult(call, intent, "onActiveLivenessResult")
    }

    @ActivityCallback
    private fun onActiveLivenessResult(call: PluginCall?, outcome: ActivityResult) {
        if (call == null) return
        val result = ActiveLivenessActivity.result(outcome.data)
        val payload = JSObject()
        // A closed screen produces no result, which the web layer reads as null.
        if (result != null) payload.put("result", result.toJSObject())
        call.resolve(payload)
    }

    @PluginMethod
    fun startPassiveLiveness(call: PluginCall) {
        val host = activity
        if (host == null) {
            call.reject("The screen needs a foreground Activity.", "E_NO_ACTIVITY")
            return
        }
        host.startActivity(
            PassiveLivenessActivity.intent(
                host,
                useFrontCamera = call.getBoolean("useFrontCamera", true) ?: true,
                livenessThreshold = call.getDouble("livenessThreshold")?.toFloat()
                    ?: ActiveLivenessOptions.DEFAULT_LIVENESS_THRESHOLD,
            ),
        )
        call.resolve()
    }

    // endregion
}

// region mapping

/** Builds the native options from the web payload, falling back to the engine's defaults. */
private fun PluginCall.toOptions(): ActiveLivenessOptions {
    val defaults = ActiveLivenessOptions()
    val keys: Set<String> = try {
        getArray("pool")?.toList<String>()?.toSet().orEmpty()
    } catch (_: Throwable) {
        emptySet()
    }
    // Keep the canonical enum order so the pool is stable when randomize is off.
    val pool = ActiveCheck.entries.filter { keys.contains(it.key) }

    fun float(key: String, fallback: Float): Float = getDouble(key)?.toFloat() ?: fallback
    fun int(key: String, fallback: Int): Int = getInt(key) ?: fallback
    fun bool(key: String, fallback: Boolean): Boolean = getBoolean(key, fallback) ?: fallback

    return ActiveLivenessOptions(
        pool = pool.ifEmpty { ActiveLivenessOptions.DEFAULT_POOL },
        count = int("count", defaults.count),
        randomize = bool("randomize", defaults.randomize),
        livenessThreshold = float("livenessThreshold", defaults.livenessThreshold),
        passiveSamples = int("passiveSamples", defaults.passiveSamples),
        framesWait = int("framesWait", defaults.framesWait),
        yawThreshold = float("yawThreshold", defaults.yawThreshold),
        pitchThreshold = float("pitchThreshold", defaults.pitchThreshold),
        smileThreshold = float("smileThreshold", defaults.smileThreshold),
        blinkThreshold = float("blinkThreshold", defaults.blinkThreshold),
        blinksNumber = int("blinksNumber", defaults.blinksNumber),
        perspectiveThreshold = float("perspectiveThreshold", defaults.perspectiveThreshold),
        alignAngle = float("alignAngle", defaults.alignAngle),
        minFaceFraction = float("minFaceFraction", defaults.minFaceFraction),
        qualityThreshold = float("qualityThreshold", defaults.qualityThreshold),
        invertTurn = bool("invertTurn", defaults.invertTurn),
        invertTilt = bool("invertTilt", defaults.invertTilt),
    )
}

private fun LicenseStatus.toJSObject(): JSObject = JSObject()
    .put("licensed", licensed)
    .put("level", level)
    .put("levelName", levelName)
    .put("recognition", recognition)
    .put("liveness", liveness)
    .put("label", label)

private fun ActiveLivenessResult.toJSObject(): JSObject = JSObject()
    .put("passed", passed)
    .put("failure", failure.name)
    .put("passiveScore", passiveScore.toDouble())
    .put("passivePassed", passivePassed)
    .put("challenges", JSArray(challenges.map { it.key }))
    .put("outcomes", JSArray(outcomes.map { it.name }))
    .put("durationMs", durationMs)

// endregion
