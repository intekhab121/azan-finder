package com.smartmasjid.smart_masjid_network

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.net.Uri
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.concurrent.thread
import kotlin.math.exp
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val pdfChannel = "com.smartmasjid/pdf_renderer"
    private val soundChannel = "com.smartmasjid/tasbih_sound"
    private val alarmChannel = "com.smartmasjid/prayer_alarm"
    private val shareChannel = "com.smartmasjid/share"
    private var shareMethodChannel: MethodChannel? = null
    private var pendingShareLink: String? = null
    private var tickSamples: ShortArray? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString
        if (!link.isNullOrBlank()) {
            pendingShareLink = link
            shareMethodChannel?.invokeMethod("onDeepLink", link)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PrayerAlarmReceiver.ensureChannels(applicationContext)
        intent?.dataString?.let { if (it.isNotBlank()) pendingShareLink = it }

        shareMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel)
        shareMethodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val subject = call.argument<String>("subject") ?: "Azan Finder Notice"
                    val sendIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_SUBJECT, subject)
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    val chooser = Intent.createChooser(sendIntent, "Share via")
                    startActivity(chooser)
                    result.success(true)
                }

                "getInitialShareLink" -> {
                    val link = pendingShareLink
                    pendingShareLink = null
                    result.success(link)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pdfChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPageCount" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing PDF path", null)
                            return@setMethodCallHandler
                        }
                        thread {
                            try {
                                val file = File(path)
                                ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                    PdfRenderer(pfd).use { renderer ->
                                        runOnUiThread { result.success(renderer.pageCount) }
                                    }
                                }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PDF_ERR", e.message, null) }
                            }
                        }
                    }

                    "renderPage" -> {
                        val path = call.argument<String>("path")
                        val pageIndex = call.argument<Int>("pageIndex") ?: 0
                        val targetWidth = call.argument<Int>("width") ?: 1080
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARG", "Missing PDF path", null)
                            return@setMethodCallHandler
                        }
                        thread {
                            try {
                                val srcFile = File(path)
                                val outFile = File(cacheDir, "${srcFile.nameWithoutExtension}_p_${pageIndex}_w${targetWidth}.jpg")
                                if (outFile.exists() && outFile.length() > 500) {
                                    runOnUiThread { result.success(outFile.absolutePath) }
                                    return@thread
                                }
                                ParcelFileDescriptor.open(srcFile, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                    PdfRenderer(pfd).use { renderer ->
                                        val safeIdx = pageIndex.coerceIn(0, (renderer.pageCount - 1).coerceAtLeast(0))
                                        renderer.openPage(safeIdx).use { page ->
                                            val scale = targetWidth.toFloat() / page.width.toFloat().coerceAtLeast(1f)
                                            val w = targetWidth.coerceAtLeast(360)
                                            val h = (page.height * scale).toInt().coerceAtLeast(480)
                                            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                                            bmp.eraseColor(Color.WHITE)
                                            page.render(bmp, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                            FileOutputStream(outFile).use { fos ->
                                                bmp.compress(Bitmap.CompressFormat.JPEG, 86, fos)
                                            }
                                            bmp.recycle()
                                        }
                                    }
                                }
                                runOnUiThread { result.success(outFile.absolutePath) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PDF_RENDER_ERR", e.message, null) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, soundChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "playBeadTick") {
                    playWoodenTick()
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, alarmChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAlertAssetsConfig" -> {
                        val tonePath = call.argument<String>("tonePath") ?: ""
                        val imagePath = call.argument<String>("imagePath") ?: ""
                        PrayerAlarmReceiver.setAlertAssetsConfig(applicationContext, tonePath, imagePath)
                        result.success(true)
                    }

                    "scheduleAlarm" -> {
                        val id = call.argument<Int>("id") ?: 9001
                        val triggerAtMs = (call.argument<Number>("triggerAtMs"))?.toLong() ?: 0L
                        val title = call.argument<String>("title") ?: "Prayer Reminder"
                        val body = call.argument<String>("body") ?: ""
                        val masjidName = call.argument<String>("masjidName") ?: "Active Masjid"
                        val prayerLabel = call.argument<String>("prayerLabel") ?: "Salah"
                        val jamaatDisplay = call.argument<String>("jamaatDisplay") ?: ""
                        val soundMode = call.argument<String>("soundMode") ?: "sound"
                        if (triggerAtMs > System.currentTimeMillis()) {
                            PrayerAlarmReceiver.scheduleNativeAlarm(
                                context = applicationContext,
                                id = id,
                                triggerAtMs = triggerAtMs,
                                title = title,
                                body = body,
                                masjidName = masjidName,
                                prayerLabel = prayerLabel,
                                jamaatDisplay = jamaatDisplay,
                                soundMode = soundMode,
                                persist = true
                            )
                        }
                        result.success(true)
                    }

                    "cancelAllAlarms" -> {
                        PrayerAlarmReceiver.cancelAllNativeAlarms(applicationContext)
                        result.success(true)
                    }

                    "triggerTestAlarm" -> {
                        val masjidName = call.argument<String>("masjidName") ?: "Active Masjid"
                        val prayerLabel = call.argument<String>("prayerLabel") ?: "Fajr"
                        val jamaatDisplay = call.argument<String>("jamaatDisplay") ?: "05:15 AM"
                        val soundMode = call.argument<String>("soundMode") ?: "sound"
                        val serviceIntent = Intent(this, PrayerAlarmForegroundService::class.java).apply {
                            putExtra("alarm_id", 9999)
                            putExtra("title", "$prayerLabel Jamaat Alert Preview")
                            putExtra("masjid_name", masjidName)
                            putExtra("prayer_label", prayerLabel)
                            putExtra("jamaat_display", jamaatDisplay)
                            putExtra("sound_mode", soundMode)
                            putExtra("is_test", true)
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(serviceIntent)
                            } else {
                                startService(serviceIntent)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            // Fallback: open full-screen preview UI directly without crashing
                            try {
                                val fallback = Intent(this, PrayerAlarmActivity::class.java).apply {
                                    putExtra("alarm_id", 9999)
                                    putExtra("title", "$prayerLabel Jamaat Alert Preview")
                                    putExtra("masjid_name", masjidName)
                                    putExtra("prayer_label", prayerLabel)
                                    putExtra("jamaat_display", jamaatDisplay)
                                    putExtra("sound_mode", soundMode)
                                }
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    "checkAlarmReadiness" -> {
                        val alarmMgr = getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val notifOk = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            nm?.areNotificationsEnabled() ?: true
                        } else {
                            true
                        }
                        val exactOk = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            alarmMgr?.canScheduleExactAlarms() ?: false
                        } else {
                            true
                        }
                        val fullScreenOk = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            nm?.canUseFullScreenIntent() ?: false
                        } else {
                            true
                        }
                        val batteryOk = pm?.isIgnoringBatteryOptimizations(packageName) ?: true
                        result.success(
                            mapOf(
                                "notifications" to notifOk,
                                "exactAlarm" to exactOk,
                                "fullScreenIntent" to fullScreenOk,
                                "batteryOptimized" to batteryOk
                            )
                        )
                    }

                    "openAlarmSettings" -> {
                        val type = call.argument<String>("type") ?: "exact"
                        try {
                            val intent = when (type) {
                                "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                                "fullscreen" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                                    Intent(
                                        Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                        Uri.parse("package:$packageName")
                                    )
                                } else {
                                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                    }
                                }
                                "battery" -> Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName")
                                )
                                "app_info" -> Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")
                                )
                                else -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                    Intent(
                                        Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                        Uri.parse("package:$packageName")
                                    )
                                } else {
                                    Intent(
                                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                        Uri.parse("package:$packageName")
                                    )
                                }
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun playWoodenTick() {
        thread {
            try {
                val sampleRate = 22050
                val samples = tickSamples ?: ShortArray(420).also { buf ->
                    for (i in buf.indices) {
                        val t = i.toDouble() / sampleRate
                        val env = exp(-t * 140.0)
                        val wave = 0.65 * sin(2.0 * Math.PI * 820.0 * t) +
                            0.35 * sin(2.0 * Math.PI * 1420.0 * t)
                        buf[i] = (wave * env * Short.MAX_VALUE * 0.55).toInt().toShort()
                    }
                    tickSamples = buf
                }
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(samples.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(samples, 0, samples.size)
                track.play()
                Thread.sleep(60)
                track.release()
            } catch (_: Exception) {
            }
        }
    }
}
