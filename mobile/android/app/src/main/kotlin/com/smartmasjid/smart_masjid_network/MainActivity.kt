package com.smartmasjid.smart_masjid_network

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.ParcelFileDescriptor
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
    private var tickSamples: ShortArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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
