package com.example.mobile

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Bank SMS for "Banka mesajlarını oku" (task 34), without a plugin:
 *  - MethodChannel "payim/sms": status / request (the SMS permission),
 *    readInbox (recent inbox messages), openSettings.
 *  - EventChannel "payim/sms/incoming": SMS that arrive while the app is
 *    open (the receiver is registered only while Dart listens).
 * Messages are handed to Dart, which parses them on the phone and keeps only
 * amount, merchant, date and bank. Nothing here logs or stores a message.
 */
class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var receiver: BroadcastReceiver? = null
    private var sink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "payim/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "request" -> request(result)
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

    override fun onDestroy() {
        unregister()
        super.onDestroy()
    }

    // --- Permission ------------------------------------------------------------

    private fun granted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            (checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED &&
                checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED)

    /** "granted", "denied" or "permanentlyDenied" (Android won't ask again). */
    private fun status(): String {
        if (granted()) return "granted"
        val asked = getPreferences(Context.MODE_PRIVATE).getBoolean(ASKED_KEY, false)
        val canAsk = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            shouldShowRequestPermissionRationale(Manifest.permission.READ_SMS)
        return if (asked && !canAsk) "permanentlyDenied" else "denied"
    }

    private fun request(result: MethodChannel.Result) {
        if (granted() || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(status())
            return
        }
        permissionResult?.success(status())
        permissionResult = result
        getPreferences(Context.MODE_PRIVATE).edit().putBoolean(ASKED_KEY, true).apply()
        requestPermissions(
            arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS),
            REQUEST_CODE,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_CODE) return
        permissionResult?.success(status())
        permissionResult = null
        if (granted() && sink != null) registerReceiverIfAllowed()
    }

    // --- Inbox -------------------------------------------------------------------

    /** Inbox messages newer than [sinceMillis], newest first, at most 300. */
    private fun readInbox(sinceMillis: Long): List<Map<String, Any?>> {
        if (!granted()) return emptyList()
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
        if (receiver != null || !granted()) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
                if (parts.isEmpty()) return
                // A long SMS arrives in parts: join them.
                val body = parts.joinToString("") { it.messageBody ?: "" }
                sink?.success(
                    mapOf(
                        "sender" to parts[0].originatingAddress,
                        "body" to body,
                        "dateMillis" to parts[0].timestampMillis,
                    ),
                )
            }
        }
        val filter = IntentFilter(Telephony.Sms.Intents.SMS_RECEIVED_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // Sent by the system (protected broadcast); exported is required.
            registerReceiver(r, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(r, filter)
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
        private const val REQUEST_CODE = 4711
        private const val MAX_MESSAGES = 300
        private const val ASKED_KEY = "sms_permission_asked"
    }
}
