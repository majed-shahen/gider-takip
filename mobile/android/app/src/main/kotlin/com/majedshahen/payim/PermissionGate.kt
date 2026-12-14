package com.majedshahen.payim

import android.app.Activity
import android.content.Context
import io.flutter.plugin.common.MethodChannel

/**
 * One runtime permission (SMS or notifications) for Dart: its status as
 * "granted" / "denied" / "permanentlyDenied" and Android's dialog.
 *
 * Android doesn't say "don't ask again" directly: after the user has been
 * asked once ([askedKey]), no rationale means Android won't show the dialog
 * any more, so only the settings page can turn it on.
 */
class PermissionGate(
    private val activity: Activity,
    private val permissions: Array<String>,
    private val askedKey: String,
    private val requestCode: Int,
    /** False on Android versions without this runtime permission. */
    private val canRequest: () -> Boolean,
    private val isGranted: () -> Boolean,
) {
    private var pending: MethodChannel.Result? = null

    fun granted(): Boolean = isGranted()

    fun status(): String {
        if (isGranted()) return "granted"
        if (!canRequest()) return "permanentlyDenied"
        val asked = activity.getPreferences(Context.MODE_PRIVATE).getBoolean(askedKey, false)
        val rationale = activity.shouldShowRequestPermissionRationale(permissions[0])
        return if (asked && !rationale) "permanentlyDenied" else "denied"
    }

    fun request(result: MethodChannel.Result) {
        if (isGranted() || !canRequest()) {
            result.success(status())
            return
        }
        pending?.success(status())
        pending = result
        activity.getPreferences(Context.MODE_PRIVATE).edit().putBoolean(askedKey, true).apply()
        activity.requestPermissions(permissions, requestCode)
    }

    /** True if the answer was for this gate. */
    fun onResult(code: Int): Boolean {
        if (code != requestCode) return false
        pending?.success(status())
        pending = null
        return true
    }
}
