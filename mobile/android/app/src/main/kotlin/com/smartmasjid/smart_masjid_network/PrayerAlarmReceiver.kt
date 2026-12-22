package com.smartmasjid.smart_masjid_network

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        val alarmId = intent.getIntExtra("alarm_id", 9001)
        if (action == ACTION_DISMISS) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.cancel(alarmId)
            return
        }

        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wl = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "AzanFinder:PrayerAlarmWakeLock"
        )
        wl?.acquire(20_000L)

        try {
            val title = intent.getStringExtra("title") ?: "Prayer Reminder"
            val body = intent.getStringExtra("body") ?: "Time for Jamaat"
            val masjidName = intent.getStringExtra("masjid_name") ?: "Smart Masjid Network"
            val prayerLabel = intent.getStringExtra("prayer_label") ?: "Salah"
            val jamaatDisplay = intent.getStringExtra("jamaat_display") ?: ""
            val soundMode = intent.getStringExtra("sound_mode") ?: "sound"

            ensureChannels(context)

            val fullIntent = Intent(context, PrayerAlarmActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("alarm_id", alarmId)
                putExtra("title", title)
                putExtra("masjid_name", masjidName)
                putExtra("prayer_label", prayerLabel)
                putExtra("jamaat_display", jamaatDisplay)
                putExtra("sound_mode", soundMode)
            }
            val fullScreenPi = PendingIntent.getActivity(
                context,
                alarmId,
                fullIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val dismissIntent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                this.action = ACTION_DISMISS
                putExtra("alarm_id", alarmId)
            }
            val dismissPi = PendingIntent.getBroadcast(
                context,
                alarmId + 10000,
                dismissIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val channelId = if (soundMode == "vibrate") CHANNEL_VIBRATE else CHANNEL_SOUND
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, channelId)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            builder.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText("$masjidName • $body")
                .setCategory(Notification.CATEGORY_ALARM)
                .setAutoCancel(true)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(fullScreenPi)
                .setFullScreenIntent(fullScreenPi, true)
                .addAction(
                    Notification.Action.Builder(null, "Stop", dismissPi).build()
                )
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                @Suppress("DEPRECATION")
                builder.setPriority(Notification.PRIORITY_MAX)
            }

            nm?.notify(alarmId, builder.build())

            // Launch full-screen Azan alert directly (allowed from AlarmManager / notification context)
            try {
                context.startActivity(fullIntent)
            } catch (_: Exception) {
            }
        } finally {
            try {
                if (wl?.isHeld == true) wl.release()
            } catch (_: Exception) {
            }
        }
    }

    companion object {
        const val CHANNEL_SOUND = "jamaat_alarm_sound_v3"
        const val CHANNEL_VIBRATE = "jamaat_alarm_vibrate_v3"
        const val ACTION_DISMISS = "com.smartmasjid.DISMISS_ALARM"
        private const val PREFS_NAME = "smart_masjid_alarms"
        private const val KEY_LIST = "scheduled_alarms_json"

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

            val soundUri = Uri.parse("android.resource://${context.packageName}/${R.raw.azan_alert}")
            val alarmAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

            val soundChan = NotificationChannel(
                CHANNEL_SOUND,
                "Prayer Azan Alarms (Audio)",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Full-screen and Azan audio alarms for your active mosque."
                setSound(soundUri, alarmAttrs)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 500, 300, 500)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }

            val vibChan = NotificationChannel(
                CHANNEL_VIBRATE,
                "Prayer Alarms (Vibrate Only)",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Vibration-only prayer alerts for your active mosque."
                setSound(null, null)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 500, 300, 500)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }

            nm.createNotificationChannel(soundChan)
            nm.createNotificationChannel(vibChan)
        }

        fun scheduleNativeAlarm(
            context: Context,
            id: Int,
            triggerAtMs: Long,
            title: String,
            body: String,
            masjidName: String,
            prayerLabel: String,
            jamaatDisplay: String,
            soundMode: String,
            persist: Boolean = true
        ) {
            if (soundMode == "silent") return
            ensureChannels(context)

            val alarmMgr = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                putExtra("alarm_id", id)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("masjid_name", masjidName)
                putExtra("prayer_label", prayerLabel)
                putExtra("jamaat_display", jamaatDisplay)
                putExtra("sound_mode", soundMode)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val showIntent = Intent(context, MainActivity::class.java)
            val showPi = PendingIntent.getActivity(
                context,
                id + 20000,
                showIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            try {
                val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    alarmMgr.canScheduleExactAlarms()
                } else {
                    true
                }
                if (canExact) {
                    val info = AlarmManager.AlarmClockInfo(triggerAtMs, showPi)
                    alarmMgr.setAlarmClock(info, pi)
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmMgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    alarmMgr.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } catch (_: Exception) {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        alarmMgr.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                    } else {
                        alarmMgr.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                    }
                } catch (_: Exception) {
                }
            }

            if (persist) {
                saveRecord(
                    context = context,
                    id = id,
                    triggerAtMs = triggerAtMs,
                    title = title,
                    body = body,
                    masjidName = masjidName,
                    prayerLabel = prayerLabel,
                    jamaatDisplay = jamaatDisplay,
                    soundMode = soundMode
                )
            }
        }

        fun cancelAllNativeAlarms(context: Context) {
            val alarmMgr = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_LIST, "[]") ?: "[]"
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optInt("id", -1)
                    if (id >= 0 && alarmMgr != null) {
                        val pi = PendingIntent.getBroadcast(
                            context,
                            id,
                            Intent(context, PrayerAlarmReceiver::class.java),
                            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                        )
                        if (pi != null) {
                            alarmMgr.cancel(pi)
                            pi.cancel()
                        }
                    }
                }
            } catch (_: Exception) {
            }
            prefs.edit().remove(KEY_LIST).apply()
        }

        fun restoreSavedAlarms(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_LIST, "[]") ?: "[]"
            val now = System.currentTimeMillis()
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val triggerAtMs = o.optLong("triggerAtMs", 0L)
                    if (triggerAtMs > now) {
                        scheduleNativeAlarm(
                            context = context,
                            id = o.optInt("id"),
                            triggerAtMs = triggerAtMs,
                            title = o.optString("title"),
                            body = o.optString("body"),
                            masjidName = o.optString("masjidName"),
                            prayerLabel = o.optString("prayerLabel"),
                            jamaatDisplay = o.optString("jamaatDisplay"),
                            soundMode = o.optString("soundMode", "sound"),
                            persist = false
                        )
                    }
                }
            } catch (_: Exception) {
            }
        }

        private fun saveRecord(
            context: Context,
            id: Int,
            triggerAtMs: Long,
            title: String,
            body: String,
            masjidName: String,
            prayerLabel: String,
            jamaatDisplay: String,
            soundMode: String
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_LIST, "[]") ?: "[]"
            val next = JSONArray()
            try {
                val existing = JSONArray(raw)
                for (i in 0 until existing.length()) {
                    val item = existing.optJSONObject(i) ?: continue
                    if (item.optInt("id", -1) != id && item.optLong("triggerAtMs", 0L) > System.currentTimeMillis()) {
                        next.put(item)
                    }
                }
            } catch (_: Exception) {
            }
            next.put(JSONObject().apply {
                put("id", id)
                put("triggerAtMs", triggerAtMs)
                put("title", title)
                put("body", body)
                put("masjidName", masjidName)
                put("prayerLabel", prayerLabel)
                put("jamaatDisplay", jamaatDisplay)
                put("soundMode", soundMode)
            })
            prefs.edit().putString(KEY_LIST, next.toString()).apply()
        }
    }
}
