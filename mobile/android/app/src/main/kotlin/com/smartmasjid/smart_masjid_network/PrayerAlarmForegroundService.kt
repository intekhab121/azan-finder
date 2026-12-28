package com.smartmasjid.smart_masjid_network

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import java.io.File

/**
 * Foreground alarm service guaranteeing Azan audio playback, vibration, and
 * full-screen lockscreen presentation even when the app is closed or screen is off.
 */
class PrayerAlarmForegroundService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var screenWakeLock: PowerManager.WakeLock? = null
    private val handler = Handler(Looper.getMainLooper())
    private val autoStopRunnable = Runnable { stopSelfCleanly() }
    private var alarmStartedAtMs: Long = 0L
    private var receiversRegistered: Boolean = false

    private val hardwareStopReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null) return
            // Ignore initial sticky/startup noise within the first 500ms
            if (System.currentTimeMillis() - alarmStartedAtMs < 500L) return

            when (intent.action) {
                "android.media.VOLUME_CHANGED_ACTION" -> {
                    val newVol = intent.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1)
                    val prevVol = intent.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1)
                    if (newVol != prevVol) {
                        stopSelfCleanly()
                    }
                }
                AudioManager.RINGER_MODE_CHANGED_ACTION -> {
                    val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    if (am != null && (am.ringerMode == AudioManager.RINGER_MODE_SILENT || am.ringerMode == AudioManager.RINGER_MODE_VIBRATE)) {
                        stopSelfCleanly()
                    }
                }
            }
        }
    }

    private var currentAlarmId: Int = 9001
    private var currentTitle: String = "Prayer Reminder"
    private var currentMasjid: String = "Smart Masjid Network"
    private var currentPrayer: String = "Salah"
    private var currentJamaat: String = ""
    private var currentSoundMode: String = "sound"

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP) {
            stopSelfCleanly()
            return START_NOT_STICKY
        }
        if (action == ACTION_SNOOZE) {
            scheduleSnoozeAndStop(intent)
            return START_NOT_STICKY
        }

        currentAlarmId = intent?.getIntExtra("alarm_id", 9001) ?: 9001
        currentTitle = intent?.getStringExtra("title") ?: "Prayer Reminder"
        currentMasjid = intent?.getStringExtra("masjid_name") ?: "Smart Masjid Network"
        currentPrayer = intent?.getStringExtra("prayer_label") ?: "Salah"
        currentJamaat = intent?.getStringExtra("jamaat_display") ?: ""
        currentSoundMode = intent?.getStringExtra("sound_mode") ?: "sound"

        // Respect device Silent / Do Not Disturb mode strictly:
        // never ring aloud when the worshipper has put their phone on Silent or DND.
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        val ringerMode = audioManager?.ringerMode ?: AudioManager.RINGER_MODE_NORMAL
        val interruptionFilter = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && notificationManager != null) {
            notificationManager.currentInterruptionFilter
        } else {
            NotificationManager.INTERRUPTION_FILTER_ALL
        }
        val isPhoneSilentOrDnd =
            ringerMode == AudioManager.RINGER_MODE_SILENT ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && (
                interruptionFilter == NotificationManager.INTERRUPTION_FILTER_NONE ||
                    interruptionFilter == NotificationManager.INTERRUPTION_FILTER_PRIORITY
                ))

        // If device ringer is in Vibrate mode, suppress sound and allow vibrate only
        val effectiveSoundMode = if (ringerMode == AudioManager.RINGER_MODE_VIBRATE) {
            "vibrate"
        } else {
            currentSoundMode
        }

        val assets = PrayerAlarmReceiver.getAlertAssetsConfig(applicationContext)
        val imagePath = assets.second
        val tonePath = assets.first

        ensureServiceChannel()
        acquireWakeLock()
        registerHardwareStopReceiver()
        alarmStartedAtMs = System.currentTimeMillis()

        val fullIntent = Intent(this, PrayerAlarmActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("alarm_id", currentAlarmId)
            putExtra("title", currentTitle)
            putExtra("masjid_name", currentMasjid)
            putExtra("prayer_label", currentPrayer)
            putExtra("jamaat_display", currentJamaat)
            putExtra("sound_mode", currentSoundMode)
            putExtra("image_path", imagePath)
        }
        val fullScreenPi = PendingIntent.getActivity(
            this,
            currentAlarmId,
            fullIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopPi = PendingIntent.getService(
            this,
            currentAlarmId + 30000,
            Intent(this, PrayerAlarmForegroundService::class.java).apply {
                this.action = ACTION_STOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozePi = PendingIntent.getService(
            this,
            currentAlarmId + 40000,
            Intent(this, PrayerAlarmForegroundService::class.java).apply {
                this.action = ACTION_SNOOZE
                putExtra("alarm_id", currentAlarmId)
                putExtra("title", currentTitle)
                putExtra("masjid_name", currentMasjid)
                putExtra("prayer_label", currentPrayer)
                putExtra("jamaat_display", currentJamaat)
                putExtra("sound_mode", currentSoundMode)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_SERVICE_ALARM)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder.setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("$currentPrayer • $currentMasjid")
            .setContentText(
                if (currentJamaat.isNotEmpty()) "Jamaat at $currentJamaat" else currentTitle
            )
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(fullScreenPi)
            .setFullScreenIntent(fullScreenPi, true)
            .addAction(Notification.Action.Builder(null, "Stop", stopPi).build())
            .addAction(Notification.Action.Builder(null, "Snooze 5m", snoozePi).build())

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    currentAlarmId,
                    builder.build(),
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(currentAlarmId, builder.build())
            }
        } catch (_: Exception) {
            try {
                startForeground(currentAlarmId, builder.build())
            } catch (_: Exception) {
            }
        }

        if (isPhoneSilentOrDnd || currentSoundMode == "silent") {
            stopSelfCleanly()
            return START_NOT_STICKY
        }

        startPlayback(effectiveSoundMode, tonePath)

        // Open full-screen activity directly when permitted
        try {
            startActivity(fullIntent)
        } catch (_: Exception) {
        }

        handler.removeCallbacks(autoStopRunnable)
        handler.postDelayed(autoStopRunnable, 55_000L)
        return START_NOT_STICKY
    }

    private fun ensureServiceChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val chan = NotificationChannel(
            CHANNEL_SERVICE_ALARM,
            "Active Prayer Alarm Overlay",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Full-screen & audio prayer alarm alerts while screen is locked or app is closed."
            setSound(null, null) // MediaPlayer handles custom Azan / uploaded audio cleanly
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        nm.createNotificationChannel(chan)
    }

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
            @Suppress("DEPRECATION")
            val wl = pm.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "AzanFinder:ForegroundAlarmScreen"
            )
            wl.acquire(60_000L)
            screenWakeLock = wl
        } catch (_: Exception) {
        }
    }

    private fun startPlayback(soundMode: String, customTonePath: String) {
        stopPlaybackOnly()
        if (soundMode == "sound") {
            var started = false
            if (customTonePath.isNotEmpty() && File(customTonePath).exists()) {
                try {
                    mediaPlayer = MediaPlayer().apply {
                        setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                                .build()
                        )
                        setDataSource(customTonePath)
                        isLooping = true
                        prepare()
                        start()
                    }
                    started = true
                } catch (_: Exception) {
                }
            }
            if (!started) {
                try {
                    mediaPlayer = MediaPlayer().apply {
                        setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                                .build()
                        )
                        val afd = resources.openRawResourceFd(R.raw.azan_alert)
                        setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                        afd.close()
                        isLooping = true
                        prepare()
                        start()
                    }
                    started = true
                } catch (_: Exception) {
                }
            }
            if (!started) {
                try {
                    val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    mediaPlayer = MediaPlayer().apply {
                        setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ALARM)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                        )
                        setDataSource(this@PrayerAlarmForegroundService, uri)
                        isLooping = true
                        prepare()
                        start()
                    }
                } catch (_: Exception) {
                }
            }
        }

        if (soundMode == "sound" || soundMode == "vibrate") {
            try {
                val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                    vm?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                }
                vibrator = vib
                val pattern = longArrayOf(0, 600, 450, 600, 900)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vib?.vibrate(VibrationEffect.createWaveform(pattern, 0))
                } else {
                    @Suppress("DEPRECATION")
                    vib?.vibrate(pattern, 0)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun stopPlaybackOnly() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
    }

    private fun scheduleSnoozeAndStop(intent: Intent) {
        val alarmId = intent.getIntExtra("alarm_id", currentAlarmId)
        val title = intent.getStringExtra("title") ?: currentTitle
        val masjidName = intent.getStringExtra("masjid_name") ?: currentMasjid
        val prayerLabel = intent.getStringExtra("prayer_label") ?: currentPrayer
        val jamaatDisplay = intent.getStringExtra("jamaat_display") ?: currentJamaat
        val soundMode = intent.getStringExtra("sound_mode") ?: currentSoundMode

        PrayerAlarmReceiver.scheduleNativeAlarm(
            context = applicationContext,
            id = alarmId + 50000,
            triggerAtMs = System.currentTimeMillis() + 5 * 60 * 1000L,
            title = "Snoozed: $title",
            body = "Jamaat at $jamaatDisplay",
            masjidName = masjidName,
            prayerLabel = prayerLabel,
            jamaatDisplay = jamaatDisplay,
            soundMode = soundMode,
            persist = false
        )
        stopSelfCleanly()
    }

    private fun registerHardwareStopReceiver() {
        if (receiversRegistered) return
        try {
            val filter = IntentFilter().apply {
                addAction("android.media.VOLUME_CHANGED_ACTION")
                addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(hardwareStopReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                @Suppress("DEPRECATION")
                registerReceiver(hardwareStopReceiver, filter)
            }
            receiversRegistered = true
        } catch (_: Exception) {
        }
    }

    private fun unregisterHardwareStopReceiver() {
        if (!receiversRegistered) return
        try {
            unregisterReceiver(hardwareStopReceiver)
        } catch (_: Exception) {
        }
        receiversRegistered = false
    }

    private fun stopSelfCleanly() {
        handler.removeCallbacks(autoStopRunnable)
        unregisterHardwareStopReceiver()
        stopPlaybackOnly()
        try {
            if (screenWakeLock?.isHeld == true) screenWakeLock?.release()
        } catch (_: Exception) {
        }
        sendBroadcast(Intent(ACTION_CLOSE_ALARM_UI).setPackage(packageName))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacks(autoStopRunnable)
        unregisterHardwareStopReceiver()
        stopPlaybackOnly()
        try {
            if (screenWakeLock?.isHeld == true) screenWakeLock?.release()
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    companion object {
        const val CHANNEL_SERVICE_ALARM = "jamaat_foreground_alarm_v4"
        const val ACTION_STOP = "com.smartmasjid.FG_STOP_ALARM"
        const val ACTION_SNOOZE = "com.smartmasjid.FG_SNOOZE_ALARM"
        const val ACTION_CLOSE_ALARM_UI = "com.smartmasjid.CLOSE_ALARM_UI"
    }
}
