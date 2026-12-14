package com.lapareel.lapareel

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

@UnstableApi
class MainActivity : FlutterActivity() {
    private var downloadResult: MethodChannel.Result? = null
    private var downloadUrl: String? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7401) return
        val result = downloadResult ?: return
        val url = downloadUrl
        val destination = data?.data
        if (resultCode != android.app.Activity.RESULT_OK || destination == null || url == null) {
            downloadResult = null; downloadUrl = null; result.success(null); return
        }
        frames.execute {
            var connection: java.net.HttpURLConnection? = null
            try {
                connection = java.net.URL(url).openConnection() as java.net.HttpURLConnection
                connection.connectTimeout = 30000
                connection.readTimeout = 60000
                check(connection.responseCode in 200..299) { "Could not fetch video" }
                connection.inputStream.use { input ->
                    requireNotNull(contentResolver.openOutputStream(destination)).use { output -> input.copyTo(output) }
                }
                runOnUiThread { result.success("Video downloaded."); downloadResult = null; downloadUrl = null }
            } catch (e: Exception) {
                try { android.provider.DocumentsContract.deleteDocument(contentResolver, destination) } catch (_: Exception) {}
                runOnUiThread { result.error("download", e.message, null); downloadResult = null; downloadUrl = null }
            } finally { connection?.disconnect() }
        }
    }
    private var transformer: Transformer? = null
    private val frames = Executors.newSingleThreadExecutor()
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lapareel/video_download").setMethodCallHandler { call, result ->
            if (call.method != "download") { result.notImplemented(); return@setMethodCallHandler }
            if (downloadResult != null) { result.error("busy", "A download is in progress", null); return@setMethodCallHandler }
            val url = call.argument<String>("url")
            if (url == null || Uri.parse(url).scheme !in listOf("https", "http")) {
                result.error("input", "Invalid video URL", null); return@setMethodCallHandler
            }
            val mov = Uri.parse(url).path?.endsWith(".mov", ignoreCase = true) == true
            downloadResult = result
            downloadUrl = url
            try {
                startActivityForResult(android.content.Intent(android.content.Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(android.content.Intent.CATEGORY_OPENABLE)
                    type = if (mov) "video/quicktime" else "video/mp4"
                    putExtra(android.content.Intent.EXTRA_TITLE, "lapareel_${System.currentTimeMillis()}.${if (mov) "mov" else "mp4"}")
                }, 7401)
            } catch (e: Exception) {
                downloadResult = null; downloadUrl = null
                result.error("download", e.message, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lapareel/video_editor").setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            if (path == null || !File(path).isFile) { result.error("input", "Video file is missing", null); return@setMethodCallHandler }
            when (call.method) {
                "frame" -> frames.execute {
                    val retriever = MediaMetadataRetriever()
                    try {
                        retriever.setDataSource(path)
                        val time = (call.argument<Number>("timeMs")?.toLong() ?: 0L) * 1000
                        val bitmap = if (android.os.Build.VERSION.SDK_INT >= 27) retriever.getScaledFrameAtTime(time, MediaMetadataRetriever.OPTION_CLOSEST, 720, 1280)
                            else retriever.getFrameAtTime(time, MediaMetadataRetriever.OPTION_CLOSEST)
                        requireNotNull(bitmap) { "Frame unavailable" }
                        val bytes = ByteArrayOutputStream()
                        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, bytes)
                        bitmap.recycle()
                        runOnUiThread { result.success(bytes.toByteArray()) }
                    } catch (e: Exception) { runOnUiThread { result.error("frame", e.message, null) } }
                    finally { retriever.release() }
                }
                "export" -> {
                    if (transformer != null) { result.error("busy", "Another export is running", null); return@setMethodCallHandler }
                    val output = File(cacheDir, "edited_${System.nanoTime()}.mp4")
                    try {
                        val start = call.argument<Number>("startMs")!!.toLong()
                        val end = call.argument<Number>("endMs")!!.toLong()
                        val volume = call.argument<Number>("volume")!!.toFloat()
                        require(start >= 0 && end > start && volume in 0f..2f)
                        val mixer = ChannelMixingAudioProcessor()
                        for (channels in 1..8) {
                            val coefficients = FloatArray(channels * channels) { index -> if (index / channels == index % channels) volume else 0f }
                            mixer.putChannelMixingMatrix(ChannelMixingMatrix(channels, channels, coefficients))
                        }
                        val media = MediaItem.Builder().setUri(Uri.fromFile(File(path)))
                            .setClippingConfiguration(MediaItem.ClippingConfiguration.Builder().setStartPositionMs(start).setEndPositionMs(end).build()).build()
                        val edit = EditedMediaItem.Builder(media).setEffects(Effects(listOf(mixer), emptyList())).build()
                        val exporter = Transformer.Builder(this).setVideoMimeType(MimeTypes.VIDEO_H264).setAudioMimeType(MimeTypes.AUDIO_AAC)
                            .addListener(object : Transformer.Listener {
                                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                                    transformer = null; result.success(output.absolutePath)
                                }
                                override fun onError(composition: Composition, exportResult: ExportResult, exportException: ExportException) {
                                    transformer = null; output.delete(); result.error("export", exportException.message, null)
                                }
                            }).build()
                        transformer = exporter
                        exporter.start(edit, output.absolutePath)
                    } catch (e: Exception) { transformer = null; output.delete(); result.error("export", e.message, null) }
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onDestroy() { transformer?.cancel(); frames.shutdown(); super.onDestroy() }
}
