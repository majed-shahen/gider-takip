package com.majedshahen.payim

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel

/**
 * Task 40: lets reminders and bank notifications arrive while the app is
 * closed.
 *  - [requestBatteryExemption]: Android's own "ignore battery optimizations"
 *    dialog (every Android 6+ phone).
 *  - Some makers stop background work beyond that until the user allows it
 *    on their own screen (autostart / background activity). [shouldAsk] is
 *    true once on those phones; [openSettings] tries the maker's screens in
 *    order and falls back to the app's details page.
 * Everything fails silently: a screen that doesn't exist is skipped.
 */
class BackgroundWork(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null

    fun requestBatteryExemption(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || isExempt()) {
            result.success(null)
            return
        }
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                .setData(Uri.parse("package:${activity.packageName}"))
            pending?.success(null)
            pending = result
            activity.startActivityForResult(intent, REQUEST_CODE)
        } catch (_: Exception) {
            pending = null
            result.success(null)
        }
    }

    /** True if the result was for the battery dialog. */
    fun onActivityResult(code: Int): Boolean {
        if (code != REQUEST_CODE) return false
        pending?.success(null)
        pending = null
        return true
    }

    fun shouldAsk(): Boolean =
        screensFor(brand()).isNotEmpty() && !prefs().getBoolean(ASKED_KEY, false)

    fun markAsked() {
        prefs().edit().putBoolean(ASKED_KEY, true).apply()
    }

    fun openSettings() {
        for (component in screensFor(brand())) {
            if (tryStart(Intent().setComponent(component))) return
        }
        tryStart(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", activity.packageName, null)),
        )
    }

    private fun isExempt(): Boolean {
        val power = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
        return power.isIgnoringBatteryOptimizations(activity.packageName)
    }

    /** startActivity without a package-visibility query: a missing or
     *  protected screen just throws, and the next one is tried. */
    private fun tryStart(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    private fun prefs() = activity.getPreferences(Context.MODE_PRIVATE)

    private fun brand(): String = Build.MANUFACTURER.lowercase()

    companion object {
        private const val REQUEST_CODE = 4713
        private const val ASKED_KEY = "background_prompt_asked"

        private fun c(pkg: String, cls: String) = ComponentName(pkg, cls)

        /** The maker's autostart / background screens, most likely first.
         *  Empty for makers that don't need one (stock Android, Pixel...). */
        fun screensFor(brand: String): List<ComponentName> = when (brand) {
            "xiaomi", "redmi", "poco" -> listOf(
                c("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
                c("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity"),
            )
            "samsung" -> listOf(
                c("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
                c("com.samsung.android.sm", "com.samsung.android.sm.battery.ui.BatteryActivity"),
                c("com.samsung.android.lool", "com.samsung.android.sm.ui.battery.BatteryActivity"),
            )
            "huawei", "honor" -> listOf(
                c("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
                c("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
                c("com.hihonor.systemmanager", "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            )
            "oppo", "realme" -> listOf(
                c("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
                c("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
                c("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
            )
            "vivo", "iqoo" -> listOf(
                c("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
                c("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
                c("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
            )
            "oneplus" -> listOf(
                c("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
            )
            else -> emptyList()
        }
    }
}
