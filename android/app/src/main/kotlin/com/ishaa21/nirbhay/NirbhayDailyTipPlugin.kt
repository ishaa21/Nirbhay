package com.ishaa21.nirbhay

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class NirbhayDailyTipPlugin(
    private val context: Context,
    flutterEngine: FlutterEngine,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.ishaa21.nirbhay/daily_tips"
    }

    private val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
        setMethodCallHandler(this@NirbhayDailyTipPlugin)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val prefs = context.getSharedPreferences(DailyTipReceiver.PREFS_NAME, Context.MODE_PRIVATE)
        when (call.method) {
            "configureDailyTips" -> {
                val enabled = call.argument<Boolean>("enabled") ?: true
                val hour = call.argument<Int>("hour") ?: 9
                val minute = call.argument<Int>("minute") ?: 0
                val tipsJson = call.argument<String>("tipsJson")

                val editor = prefs.edit()
                    .putBoolean(DailyTipReceiver.KEY_ENABLED, enabled)
                    .putInt(DailyTipReceiver.KEY_HOUR, hour.coerceIn(0, 23))
                    .putInt(DailyTipReceiver.KEY_MINUTE, minute.coerceIn(0, 59))
                if (!tipsJson.isNullOrBlank()) {
                    editor.putString(DailyTipReceiver.KEY_TIPS_JSON, tipsJson)
                }
                editor.apply()

                DailyTipReceiver.scheduleNext(context)
                result.success(true)
            }
            "syncTipsPool" -> {
                val tipsJson = call.argument<String>("tipsJson")
                if (!tipsJson.isNullOrBlank()) {
                    prefs.edit().putString(DailyTipReceiver.KEY_TIPS_JSON, tipsJson).apply()
                }
                if (!prefs.contains(DailyTipReceiver.KEY_ENABLED)) {
                    prefs.edit()
                        .putBoolean(DailyTipReceiver.KEY_ENABLED, true)
                        .putInt(DailyTipReceiver.KEY_HOUR, 9)
                        .putInt(DailyTipReceiver.KEY_MINUTE, 0)
                        .apply()
                }
                DailyTipReceiver.scheduleNext(context)
                result.success(true)
            }
            "getPreferences" -> {
                result.success(
                    mapOf(
                        "enabled" to prefs.getBoolean(DailyTipReceiver.KEY_ENABLED, true),
                        "hour" to prefs.getInt(DailyTipReceiver.KEY_HOUR, 9),
                        "minute" to prefs.getInt(DailyTipReceiver.KEY_MINUTE, 0),
                        "lastSentDate" to prefs.getString(DailyTipReceiver.KEY_LAST_SENT_DATE, null),
                    ),
                )
            }
            "sendTestNotification" -> {
                DailyTipReceiver.showNotificationNow(context, forceIgnoreDailyLimit = true)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
