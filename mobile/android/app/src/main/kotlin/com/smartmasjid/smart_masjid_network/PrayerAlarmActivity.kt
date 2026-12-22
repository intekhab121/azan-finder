package com.smartmasjid.smart_masjid_network

import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.Gravity
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Full-screen lockscreen prayer alarm Activity (WeMuslim style) triggered when
 * a scheduled Jamaat reminder arrives, playing the Azan tone & vibrating smoothly.
 */
class PrayerAlarmActivity : Activity() {
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private val autoStopHandler = Handler(Looper.getMainLooper())
    private val autoStopRunnable = Runnable { stopPlaybackOnly() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            km?.requestDismissKeyguard(this, null)
        }
        @Suppress("DEPRECATION")
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        )

        val alarmId = intent.getIntExtra("alarm_id", 9001)
        val title = intent.getStringExtra("title") ?: "Prayer Reminder"
        val masjidName = intent.getStringExtra("masjid_name") ?: "Smart Masjid Network"
        val prayerLabel = intent.getStringExtra("prayer_label") ?: "Salah"
        val jamaatDisplay = intent.getStringExtra("jamaat_display") ?: ""
        val soundMode = intent.getStringExtra("sound_mode") ?: "sound"

        buildUi(
            alarmId = alarmId,
            title = title,
            masjidName = masjidName,
            prayerLabel = prayerLabel,
            jamaatDisplay = jamaatDisplay,
            soundMode = soundMode
        )

        startAlarmAudioAndVibration(soundMode)
        autoStopHandler.postDelayed(autoStopRunnable, 45_000L)
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun buildUi(
        alarmId: Int,
        title: String,
        masjidName: String,
        prayerLabel: String,
        jamaatDisplay: String,
        soundMode: String
    ) {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(52), dp(24), dp(38))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    Color.parseColor("#0F5132"),
                    Color.parseColor("#1D6A4A"),
                    Color.parseColor("#247451")
                )
            )
        }

        val badge = TextView(this).apply {
            text = "AZAN FINDER  •  SALAH ALERT"
            textSize = 12.5f
            setTextColor(Color.parseColor("#0F5132"))
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(16), dp(8), dp(16), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#E8F5ED"))
                cornerRadius = dp(20).toFloat()
            }
        }
        root.addView(badge)

        val spacerTop = LinearLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(1, 0, 1f)
        }
        root.addView(spacerTop)

        val arabicTakbir = TextView(this).apply {
            text = "اللَّهُ أَكْبَرُ"
            textSize = 36f
            setTextColor(Color.WHITE)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        root.addView(arabicTakbir)

        val prayerView = TextView(this).apply {
            text = prayerLabel
            textSize = 42f
            setTextColor(Color.WHITE)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(10), 0, dp(4))
        }
        root.addView(prayerView)

        if (jamaatDisplay.isNotEmpty()) {
            val timeView = TextView(this).apply {
                text = "Jamaat at $jamaatDisplay"
                textSize = 22f
                setTextColor(Color.parseColor("#D8F3E5"))
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(0, dp(2), 0, dp(10))
            }
            root.addView(timeView)
        }

        val detailCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(16), dp(20), dp(16))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(12) }
            background = GradientDrawable().apply {
                setColor(Color.argb(42, 255, 255, 255))
                cornerRadius = dp(20).toFloat()
                setStroke(dp(1), Color.argb(85, 255, 255, 255))
            }
        }
        detailCard.addView(TextView(this).apply {
            text = masjidName
            textSize = 18f
            setTextColor(Color.WHITE)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        })
        detailCard.addView(TextView(this).apply {
            text = title
            textSize = 14f
            setTextColor(Color.parseColor("#E3F4EA"))
            gravity = Gravity.CENTER
            setPadding(0, dp(6), 0, 0)
        })
        if (soundMode == "vibrate") {
            detailCard.addView(TextView(this).apply {
                text = "Vibration Alert Mode"
                textSize = 12f
                setTextColor(Color.parseColor("#CFECE0"))
                gravity = Gravity.CENTER
                setPadding(0, dp(6), 0, 0)
            })
        }
        root.addView(detailCard)

        val spacerBottom = LinearLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(1, 0, 1.2f)
        }
        root.addView(spacerBottom)

        val stopBtn = Button(this).apply {
            text = "Stop Adhan / Dismiss"
            textSize = 16.5f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.parseColor("#0F5132"))
            isAllCaps = false
            setPadding(dp(20), dp(16), dp(20), dp(16))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
            background = GradientDrawable().apply {
                setColor(Color.WHITE)
                cornerRadius = dp(30).toFloat()
            }
            setOnClickListener {
                dismissAlarm(alarmId)
            }
        }
        root.addView(stopBtn)

        val snoozeBtn = Button(this).apply {
            text = "Snooze 5 Minutes"
            textSize = 14.5f
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
            isAllCaps = false
            setPadding(dp(20), dp(14), dp(20), dp(14))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(12) }
            background = GradientDrawable().apply {
                setColor(Color.argb(48, 255, 255, 255))
                cornerRadius = dp(30).toFloat()
                setStroke(dp(1), Color.argb(120, 255, 255, 255))
            }
            setOnClickListener {
                snoozeFiveMinutes(
                    alarmId = alarmId,
                    title = title,
                    masjidName = masjidName,
                    prayerLabel = prayerLabel,
                    jamaatDisplay = jamaatDisplay,
                    soundMode = soundMode
                )
            }
        }
        root.addView(snoozeBtn)

        setContentView(root)
    }

    private fun startAlarmAudioAndVibration(soundMode: String) {
        if (soundMode == "sound") {
            try {
                val player = MediaPlayer().apply {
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
                mediaPlayer = player
            } catch (_: Exception) {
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
                        setDataSource(this@PrayerAlarmActivity, uri)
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

    private fun dismissAlarm(alarmId: Int) {
        autoStopHandler.removeCallbacks(autoStopRunnable)
        stopPlaybackOnly()
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.cancel(alarmId)
        } catch (_: Exception) {
        }
        finish()
    }

    private fun snoozeFiveMinutes(
        alarmId: Int,
        title: String,
        masjidName: String,
        prayerLabel: String,
        jamaatDisplay: String,
        soundMode: String
    ) {
        dismissAlarm(alarmId)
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
    }

    override fun onDestroy() {
        autoStopHandler.removeCallbacks(autoStopRunnable)
        stopPlaybackOnly()
        super.onDestroy()
    }
}
