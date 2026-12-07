package ba.helplink.helplink_sms

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Šalje SMS preko application contexta, bez Activity-ja, pa radi i u
 * foreground servisu (flutter_foreground_task pokreće poseban engine).
 * Duge poruke i poruke sa dijakriticima dijeli na više dijelova i čeka
 * potvrdu mreže za svaki dio.
 */
class HelplinkSmsPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "ba.helplink/sms")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "send") {
            result.notImplemented()
            return
        }
        val phone = call.argument<String>("phone")
        val message = call.argument<String>("message")
        val timeoutMs = (call.argument<Int>("timeoutMs") ?: 20000).toLong()
        if (phone.isNullOrBlank() || message.isNullOrEmpty()) {
            result.error("INVALID_ARGUMENTS", "Phone and message are required", null)
            return
        }
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.SEND_SMS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            result.success("no_permission")
            return
        }
        send(phone.trim(), message, timeoutMs, result)
    }

    @Suppress("DEPRECATION")
    private fun smsManager(): SmsManager =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            SmsManager.getDefault()
        }

    private fun send(phone: String, message: String, timeoutMs: Long, result: MethodChannel.Result) {
        val manager = try {
            smsManager()
        } catch (e: Exception) {
            result.success("failed")
            return
        }
        val parts = manager.divideMessage(message)
        val action = "ba.helplink.SMS_SENT." + UUID.randomUUID()
        val done = AtomicBoolean(false)
        var remaining = parts.size
        var failed = false
        lateinit var receiver: BroadcastReceiver

        fun finish(code: String) {
            if (!done.compareAndSet(false, true)) return
            try {
                context.unregisterReceiver(receiver)
            } catch (_: Exception) {
            }
            main.post { result.success(code) }
        }

        receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, intent: Intent?) {
                if (resultCode != Activity.RESULT_OK) failed = true
                remaining--
                if (remaining <= 0) finish(if (failed) "failed" else "sent")
            }
        }
        ContextCompat.registerReceiver(
            context, receiver, IntentFilter(action), ContextCompat.RECEIVER_NOT_EXPORTED
        )

        val flags = PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_IMMUTABLE
        val sentIntents = ArrayList<PendingIntent>()
        for (i in parts.indices) {
            val intent = Intent(action).setPackage(context.packageName)
            sentIntents.add(PendingIntent.getBroadcast(context, i, intent, flags))
        }

        try {
            if (parts.size == 1) {
                manager.sendTextMessage(phone, null, message, sentIntents[0], null)
            } else {
                manager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
            }
        } catch (e: Exception) {
            finish("failed")
            return
        }
        // Ako potvrda ne stigne na vrijeme, poruka je ipak predana sistemu.
        main.postDelayed({ finish("queued") }, timeoutMs)
    }
}
