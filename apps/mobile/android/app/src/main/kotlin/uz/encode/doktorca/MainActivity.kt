package uz.encode.doktorca

import android.telephony.SmsManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val smsChannel = "uz.encode.doktorca/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, smsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "setKeepScreenOn") {
                    if (call.argument<Boolean>("enabled") == true) {
                        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method != "sendSms") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val phoneNumber = call.argument<String>("phoneNumber")
                val message = call.argument<String>("message")
                if (phoneNumber.isNullOrBlank() || message.isNullOrBlank()) {
                    result.error("INVALID_SMS", "Phone number and message are required.", null)
                    return@setMethodCallHandler
                }
                if (checkSelfPermission(android.Manifest.permission.SEND_SMS)
                    != android.content.pm.PackageManager.PERMISSION_GRANTED
                ) {
                    result.error("SMS_PERMISSION_REQUIRED", "SMS permission is required.", null)
                    return@setMethodCallHandler
                }

                try {
                    @Suppress("DEPRECATION")
                    val manager = SmsManager.getDefault()
                    manager.sendTextMessage(phoneNumber, null, message, null, null)
                    result.success(true)
                } catch (error: Exception) {
                    result.error("SMS_SEND_FAILED", error.message, null)
                }
            }
    }
}
