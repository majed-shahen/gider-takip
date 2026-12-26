package com.majedshahen.payim

import android.Manifest
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Platform channels without a plugin:
 *  - "payim/sms" (task 34): the SMS permission (status / request),
 *    readInbox (recent inbox messages), openSettings, and
 *    setBackgroundEnabled (task 35: whether BankSmsReceiver may notify).
 *  - "payim/sms/incoming": SMS that arrive while the app is open (the
 *    receiver is registered only while Dart listens).
 *  - "payim/notify" (task 35): the notification permission (status /
 *    request), openSettings; task 40: requestBatteryExemption,
 *    shouldAskBackground, markBackgroundAsked, openBackgroundSettings
 *    (BackgroundWork.kt).
 * Messages are handed to Dart, which parses them on the phone and keeps only
 * amount, merchant, date and bank. Nothing here logs or stores a message.
 */
class MainActivity : FlutterActivity() {
    private var receiver: BroadcastReceiver? = null
    private var sink: EventChannel.EventSink? = null

    private val sms = PermissionGate(
        activity = this,
        permissions = arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS),
        askedKey = "sms_permission_asked",
        requestCode = 4711,
        canRequest = { Build.VERSION.SDK_INT >= Build.VERSION_CODES.M },
        isGranted = {
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                (checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED &&
                    checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED)
        },
    )

    // Before Android 13 there is no runtime permission: notifications are on
    // unless turned off in settings ("permanentlyDenied" for Dart).
    private val notifications = PermissionGate(
        activity = this,
        permissions = arrayOf("android.permission.POST_NOTIFICATIONS"),
        askedKey = "notification_permission_asked",
        requestCode = 4712,
        canRequest = { Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU },
        isGranted = {
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .areNotificationsEnabled()
        },
    )

    private val background = BackgroundWork(this)

    // Android launcher bug (task 49): after the APK installer's "Open"
    // button, a later tap on the app icon can stack a second MainActivity
    // (with a new Flutter engine = the splash) on top of the running one.
    // That copy closes at once, so the running one comes back as it was.
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val launch = intent
        if (!isTaskRoot &&
            launch?.action == Intent.ACTION_MAIN &&
            launch.hasCategory(Intent.CATEGORY_LAUNCHER)
        ) {
            finish()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "payim/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(sms.status())
                "request" -> sms.request(result)
                "readInbox" -> {
                    val since = call.argument<Number>("sinceMillis")?.toLong() ?: 0L
                    result.success(readInbox(since))
                }
                "openSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            .setData(Uri.fromParts("package", packageName, null)),
                    )
                    result.success(null)
                }
                "setBackgroundEnabled" -> {
                    BankSmsReceiver.setEnabled(this, call.argument<Boolean>("enabled") == true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "payim/notify").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(notifications.status())
                "request" -> notifications.request(result)
                "openSettings" -> {
                    val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    } else {
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            .setData(Uri.fromParts("package", packageName, null))
                    }
                    startActivity(intent)
                    result.success(null)
                }
                "requestBatteryExemption" -> background.requestBatteryExemption(result)
                "shouldAskBackground" -> result.success(background.shouldAsk())
                "markBackgroundAsked" -> {
                    background.markAsked()
                    result.success(null)
                }
                "openBackgroundSettings" -> {
                    background.openSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "payim/sms/incoming").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sink = events
                    registerReceiverIfAllowed()
                }

                override fun onCancel(arguments: Any?) {
                    unregister()
                    sink = null
                }
            },
        )
    }

    // While the app is on screen, a new SMS comes through the live stream;
    // BankSmsReceiver only notifies when it isn't (task 35).
    override fun onResume() {
        super.onResume()
        inForeground = true
    }

    override fun onPause() {
        inForeground = false
        super.onPause()
    }

    override fun onDestroy() {
        unregister()
        super.onDestroy()
    }

    // The battery dialog's result (BackgroundWork, task 40).
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (background.onActivityResult(requestCode)) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (sms.onResult(requestCode)) {
            if (sms.granted() && sink != null) registerReceiverIfAllowed()
            return
        }
        notifications.onResult(requestCode)
    }

    // --- Inbox -------------------------------------------------------------------

    /** Inbox messages newer than [sinceMillis], newest first, at most 300. */
    private fun readInbox(sinceMillis: Long): List<Map<String, Any?>> {
        if (!sms.granted()) return emptyList()
        val messages = mutableListOf<Map<String, Any?>>()
        try {
            contentResolver.query(
                Telephony.Sms.Inbox.CONTENT_URI,
                arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE),
                "${Telephony.Sms.DATE} > ?",
                arrayOf(sinceMillis.toString()),
                "${Telephony.Sms.DATE} DESC",
            )?.use { cursor ->
                while (cursor.moveToNext() && messages.size < MAX_MESSAGES) {
                    messages.add(
                        mapOf(
                            "sender" to cursor.getString(0),
                            "body" to (cursor.getString(1) ?: ""),
                            "dateMillis" to cursor.getLong(2),
                        ),
                    )
                }
            }
        } catch (_: SecurityException) {
            return emptyList()
        }
        return messages
    }

    // --- Incoming while the app is open ------------------------------------------

    private fun registerReceiverIfAllowed() {
        if (receiver != null || !sms.granted()) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                val message = BankSmsReceiver.read(intent) ?: return
                sink?.success(
                    mapOf(
                        "sender" to message.sender,
                        "body" to message.body,
                        "dateMillis" to message.millis,
                    ),
                )
            }
        }
        val filter = IntentFilter(Telephony.Sms.Intents.SMS_RECEIVED_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // Sent by the system (protected broadcast); exported is required.
            registerReceiver(
                r,
                filter,
                Manifest.permission.BROADCAST_SMS,
                null,
                Context.RECEIVER_EXPORTED,
            )
        } else {
            registerReceiver(r, filter, Manifest.permission.BROADCAST_SMS, null)
        }
        receiver = r
    }

    private fun unregister() {
        receiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
            }
        }
        receiver = null
    }

    companion object {
        private const val MAX_MESSAGES = 300

        /** Whether the app is on screen (read by BankSmsReceiver). */
        @Volatile
        var inForeground = false
            private set
    }
}
