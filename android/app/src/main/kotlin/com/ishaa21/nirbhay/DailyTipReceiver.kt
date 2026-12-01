package com.ishaa21.nirbhay

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class DailyTipReceiver : BroadcastReceiver() {

    companion object {
        const val TAG = "NirbhayDailyTip"
        const val PREFS_NAME = "nirbhay_daily_tips_prefs"
        const val KEY_ENABLED = "enabled"
        const val KEY_HOUR = "hour"
        const val KEY_MINUTE = "minute"
        const val KEY_LAST_SENT_DATE = "last_sent_date"
        const val KEY_RECENT_INDICES = "recent_indices"
        const val KEY_TIPS_JSON = "tips_json"

        const val ACTION_SHOW_DAILY_TIP = "com.ishaa21.nirbhay.ACTION_SHOW_DAILY_TIP"
        const val CHANNEL_ID = "nirbhay_daily_tips"
        const val NOTIFICATION_ID = 4101
        const val ALARM_REQUEST_CODE = 4102

        private val FALLBACK_TIPS = listOf(
            Pair("Your Daily Safety Tip", "Before getting into a cab, verify the vehicle number and share your ride details with someone you trust."),
            Pair("Stay Aware, Stay Safe", "Keep your phone charged before travelling and save emergency contacts for quick access."),
            Pair("Your Daily Safety Tip", "Stick to well-lit main roads at night and let a trusted person know when you reach home."),
            Pair("Location Sharing Tip", "Share your live journey link only with trusted people and revoke it once you arrive safely."),
            Pair("Digital Safety Tip", "Turn on two-factor authentication on your email, banking, and social media accounts.")
        )

        fun scheduleNext(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val enabled = prefs.getBoolean(KEY_ENABLED, true)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return

            val intent = Intent(context, DailyTipReceiver::class.java).apply {
                action = ACTION_SHOW_DAILY_TIP
            }
            val flagImmutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                ALARM_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or flagImmutable,
            )

            if (!enabled) {
                alarmManager.cancel(pendingIntent)
                Log.i(TAG, "Daily safety tips disabled; cancelled alarm")
                return
            }

            val hour = prefs.getInt(KEY_HOUR, 9)
            val minute = prefs.getInt(KEY_MINUTE, 0)

            val now = Calendar.getInstance()
            val target = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= now.timeInMillis) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }

            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    if (canExact) {
                        alarmManager.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            target.timeInMillis,
                            pendingIntent,
                        )
                    } else {
                        alarmManager.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            target.timeInMillis,
                            pendingIntent,
                        )
                    }
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, target.timeInMillis, pendingIntent)
                }
                Log.i(TAG, "Scheduled daily tip for ${target.time}")
            } catch (e: SecurityException) {
                alarmManager.set(AlarmManager.RTC_WAKEUP, target.timeInMillis, pendingIntent)
                Log.w(TAG, "Fallback inexact alarm scheduled: ${e.message}")
            }
        }

        fun showNotificationNow(context: Context, forceIgnoreDailyLimit: Boolean = false) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val enabled = prefs.getBoolean(KEY_ENABLED, true)
            if (!enabled && !forceIgnoreDailyLimit) {
                return
            }

            val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val lastSent = prefs.getString(KEY_LAST_SENT_DATE, null)
            if (!forceIgnoreDailyLimit && lastSent == todayKey) {
                Log.i(TAG, "Daily tip already sent for $todayKey; skipping duplicate")
                return
            }

            val (title, message) = pickNextTip(context)
            ensureChannel(context)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val flagImmutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val contentIntent = PendingIntent.getActivity(
                context,
                4103,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or flagImmutable,
            )

            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(NotificationCompat.BigTextStyle().bigText(message))
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .build()

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(NOTIFICATION_ID, notification)

            if (!forceIgnoreDailyLimit) {
                prefs.edit().putString(KEY_LAST_SENT_DATE, todayKey).apply()
            }
            Log.i(TAG, "Displayed daily safety tip notification: $title")
        }

        private fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val existing = manager.getNotificationChannel(CHANNEL_ID)
                if (existing == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        "Daily Safety Tips",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ).apply {
                        description = "Daily practical safety tips and reminders from Nirbhay."
                    }
                    manager.createNotificationChannel(channel)
                }
            }
        }

        private fun pickNextTip(context: Context): Pair<String, String> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rawJson = prefs.getString(KEY_TIPS_JSON, null)
            val tips = mutableListOf<Pair<String, String>>()

            if (!rawJson.isNullOrBlank()) {
                try {
                    val arr = JSONArray(rawJson)
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        val title = obj.optString("title", "Your Daily Safety Tip")
                        val message = obj.optString("message", "")
                        if (message.isNotBlank()) {
                            tips.add(Pair(title, message))
                        }
                    }
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to parse tips_json: ${e.message}")
                }
            }

            if (tips.isEmpty()) {
                tips.addAll(FALLBACK_TIPS)
            }

            val recentRaw = prefs.getString(KEY_RECENT_INDICES, "") ?: ""
            val recent = recentRaw.split(",")
                .mapNotNull { it.trim().toIntOrNull() }
                .filter { it in 0 until tips.size }
                .toMutableList()

            val available = (0 until tips.size).filter { !recent.contains(it) }
            val chosenIdx = if (available.isNotEmpty()) {
                val daySeed = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
                available[daySeed % available.size]
            } else {
                // Full pool exhausted; reset history except the very last tip
                val lastIdx = recent.lastOrNull() ?: -1
                recent.clear()
                val candidates = (0 until tips.size).filter { it != lastIdx }
                if (candidates.isNotEmpty()) candidates.first() else 0
            }

            recent.add(chosenIdx)
            prefs.edit().putString(KEY_RECENT_INDICES, recent.joinToString(",")).apply()
            return tips[chosenIdx]
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        Log.d(TAG, "onReceive: $action")
        when (action) {
            ACTION_SHOW_DAILY_TIP -> {
                showNotificationNow(context, forceIgnoreDailyLimit = false)
                scheduleNext(context)
            }
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED -> {
                scheduleNext(context)
            }
        }
    }
}
