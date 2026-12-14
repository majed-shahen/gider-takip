package com.majedshahen.payim

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * A bank SMS that arrives while the app is closed or in the background
 * (task 35). Registered in AndroidManifest.xml, so Android starts it even
 * when the app isn't running.
 *
 * It does NOT parse the message: it starts a small headless Flutter engine
 * and hands the message to `bankSmsBackground` in main.dart, which uses the
 * same Dart parser as the app and shows "Yeni banka harcaması" only for a
 * purchase. So there is one set of rules, tested once.
 *
 * The message is passed only as an in-memory argument; nothing here logs or
 * stores it.
 */
class BankSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        // On screen: the live stream in the app shows it on Banka harcamaları.
        if (MainActivity.inForeground) return
        // "Banka mesajlarını oku" is off, or nobody is signed in.
        if (!isEnabled(context)) return
        val message = read(intent) ?: return

        val pending = goAsync()
        val handler = Handler(Looper.getMainLooper())
        var engine: FlutterEngine? = null
        var finished = false
        lateinit var timeout: Runnable
        val finish = {
            if (!finished) {
                finished = true
                handler.removeCallbacks(timeout)
                engine?.destroy()
                pending.finish()
            }
        }
        // Android allows a receiver about 10 seconds.
        timeout = Runnable { finish() }
        handler.postDelayed(timeout, TIMEOUT_MS)

        try {
            val app = context.applicationContext
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(app)
            loader.ensureInitializationComplete(app, null)
            val started = FlutterEngine(app)
            engine = started
            MethodChannel(started.dartExecutor.binaryMessenger, "payim/sms/background")
                .setMethodCallHandler { call, result ->
                    result.success(null)
                    if (call.method == "done") handler.post { finish() }
                }
            started.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "bankSmsBackground"),
                listOf(message.body, message.sender, message.millis.toString()),
            )
        } catch (_: Exception) {
            finish()
        }
    }

    /** One SMS, its parts joined. Kept in memory only. */
    class Message(val body: String, val sender: String, val millis: Long)

    companion object {
        private const val PREFS = "payim_bank_sms"
        private const val KEY_ENABLED = "notify_when_closed"
        private const val TIMEOUT_MS = 8_000L

        fun setEnabled(context: Context, enabled: Boolean) {
            context.applicationContext
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_ENABLED, enabled).apply()
        }

        private fun isEnabled(context: Context): Boolean =
            context.applicationContext
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getBoolean(KEY_ENABLED, false)

        /** The SMS in [intent]; a long one arrives in parts, joined here. */
        fun read(intent: Intent): Message? {
            val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return null
            if (parts.isEmpty()) return null
            return Message(
                body = parts.joinToString("") { it.messageBody ?: "" },
                sender = parts[0].originatingAddress ?: "",
                millis = parts[0].timestampMillis,
            )
        }
    }
}
