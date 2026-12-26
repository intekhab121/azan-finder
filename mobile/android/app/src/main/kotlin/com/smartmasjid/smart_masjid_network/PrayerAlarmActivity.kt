package com.smartmasjid.smart_masjid_network

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File

/**
 * Full-screen lockscreen prayer alarm Activity (WeMuslim style) backed by
 * PrayerAlarmForegroundService audio playback and optional Super Admin alert wallpaper.
 */
class PrayerAlarmActivity : Activity() {
    private val closeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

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

        val filter = IntentFilter(PrayerAlarmForegroundService.ACTION_CLOSE_ALARM_UI)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(closeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(closeReceiver, filter)
        }

        val alarmId = intent.getIntExtra("alarm_id", 9001)
        val title = intent.getStringExtra("title") ?: "Prayer Reminder"
        val masjidName = intent.getStringExtra("masjid_name") ?: "Smart Masjid Network"
        val prayerLabel = intent.getStringExtra("prayer_label") ?: "Salah"
        val jamaatDisplay = intent.getStringExtra("jamaat_display") ?: ""
        val soundMode = intent.getStringExtra("sound_mode") ?: "sound"
        val imagePath = intent.getStringExtra("image_path")
            ?: PrayerAlarmReceiver.getAlertAssetsConfig(applicationContext).second

        buildUi(
            alarmId = alarmId,
            title = title,
            masjidName = masjidName,
            prayerLabel = prayerLabel,
            jamaatDisplay = jamaatDisplay,
            soundMode = soundMode,
            imagePath = imagePath
        )
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    private fun buildUi(
        alarmId: Int,
        title: String,
        masjidName: String,
        prayerLabel: String,
        jamaatDisplay: String,
        soundMode: String,
        imagePath: String
    ) {
        val frame = FrameLayout(this)

        // Background layer: custom full-screen alert wallpaper (if set) or emerald gradient
        val hasCustomImage = imagePath.isNotEmpty() && File(imagePath).exists()
        if (hasCustomImage) {
            try {
                val bmp = BitmapFactory.decodeFile(imagePath)
                if (bmp != null) {
                    val imgView = ImageView(this).apply {
                        setImageBitmap(bmp)
                        scaleType = ImageView.ScaleType.CENTER_CROP
                        layoutParams = FrameLayout.LayoutParams(
                            FrameLayout.LayoutParams.MATCH_PARENT,
                            FrameLayout.LayoutParams.MATCH_PARENT
                        )
                    }
                    frame.addView(imgView)
                    val scrim = View(this).apply {
                        background = GradientDrawable(
                            GradientDrawable.Orientation.TOP_BOTTOM,
                            intArrayOf(
                                Color.argb(175, 10, 56, 36),
                                Color.argb(145, 15, 81, 50),
                                Color.argb(215, 10, 48, 30)
                            )
                        )
                        layoutParams = FrameLayout.LayoutParams(
                            FrameLayout.LayoutParams.MATCH_PARENT,
                            FrameLayout.LayoutParams.MATCH_PARENT
                        )
                    }
                    frame.addView(scrim)
                }
            } catch (_: Exception) {
            }
        }
        if (frame.childCount == 0) {
            frame.background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    Color.parseColor("#0F5132"),
                    Color.parseColor("#1D6A4A"),
                    Color.parseColor("#247451")
                )
            )
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(52), dp(24), dp(38))
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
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
                setColor(Color.argb(65, 0, 0, 0))
                cornerRadius = dp(20).toFloat()
                setStroke(dp(1), Color.argb(95, 255, 255, 255))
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
                startService(Intent(this@PrayerAlarmActivity, PrayerAlarmForegroundService::class.java).apply {
                    action = PrayerAlarmForegroundService.ACTION_STOP
                })
                finish()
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
                setColor(Color.argb(65, 0, 0, 0))
                cornerRadius = dp(30).toFloat()
                setStroke(dp(1), Color.argb(140, 255, 255, 255))
            }
            setOnClickListener {
                startService(Intent(this@PrayerAlarmActivity, PrayerAlarmForegroundService::class.java).apply {
                    action = PrayerAlarmForegroundService.ACTION_SNOOZE
                    putExtra("alarm_id", alarmId)
                    putExtra("title", title)
                    putExtra("masjid_name", masjidName)
                    putExtra("prayer_label", prayerLabel)
                    putExtra("jamaat_display", jamaatDisplay)
                    putExtra("sound_mode", soundMode)
                })
                finish()
            }
        }
        root.addView(snoozeBtn)

        frame.addView(root)
        setContentView(frame)
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
            event.keyCode == KeyEvent.KEYCODE_VOLUME_MUTE
        ) {
            if (event.action == KeyEvent.ACTION_DOWN) {
                startService(
                    Intent(this, PrayerAlarmForegroundService::class.java).apply {
                        action = PrayerAlarmForegroundService.ACTION_STOP
                    }
                )
                finish()
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(closeReceiver)
        } catch (_: Exception) {
        }
        super.onDestroy()
    }
}
