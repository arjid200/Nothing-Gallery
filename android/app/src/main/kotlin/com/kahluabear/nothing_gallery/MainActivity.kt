package com.kahluabear.nothing_gallery

import android.app.Activity
import android.app.WallpaperManager
import android.content.ContentUris
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.location.Geocoder
import android.media.ExifInterface
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.Locale

class MainActivity: FlutterActivity() {
    private val TRASH_CHANNEL = "com.kahluabear.nothing_gallery/native_trash"
    private val GALLERY_CHANNEL = "com.kahluabear.nothing_gallery/native_gallery"
    private var pendingResult: MethodChannel.Result? = null
    private var pendingDeleteItems: List<Map<String, Any>>? = null
    private val REQ_TRASH = 1001
    private val REQ_DELETE = 1002

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TRASH_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "scanFile" -> {
                    val path = call.argument<String>("path")
                    if (path != null) {
                        MediaScannerConnection.scanFile(applicationContext, arrayOf(path), null) { _, uri ->
                            runOnUiThread { result.success(uri?.toString()) }
                        }
                    } else {
                        result.error("ERROR", "Path is null", null)
                    }
                }
                "restoreItems" -> {
                    val items = call.argument<List<Map<String, Any>>>("items")
                    if (items != null && items.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        try {
                            val uris = items.mapNotNull { item ->
                                val idStr = item["id"] as? String
                                val isVideo = item["isVideo"] as? Boolean ?: false
                                val id = idStr?.toLongOrNull()
                                if (id != null) {
                                    val baseUri = if (isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                                    ContentUris.withAppendedId(baseUri, id)
                                } else null
                            }
                            if (uris.isNotEmpty()) {
                                val pi = MediaStore.createTrashRequest(contentResolver, uris, false)
                                pendingResult = result
                                startIntentSenderForResult(pi.intentSender, REQ_TRASH, null, 0, 0, 0)
                            } else {
                                result.success(null)
                            }
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    } else {
                        result.success(null)
                    }
                }
                "deletePermanently" -> {
                    val items = call.argument<List<Map<String, Any>>>("items")
                    if (items != null && items.isNotEmpty()) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            try {
                                val uris = items.mapNotNull { item ->
                                    val idStr = item["id"] as? String
                                    val isVideo = item["isVideo"] as? Boolean ?: false
                                    val id = idStr?.toLongOrNull()
                                    if (id != null) {
                                        val baseUri = if (isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                                        ContentUris.withAppendedId(baseUri, id)
                                    } else null
                                }
                                if (uris.isNotEmpty()) {
                                    val pi = MediaStore.createDeleteRequest(contentResolver, uris)
                                    pendingResult = result
                                    pendingDeleteItems = items
                                    startIntentSenderForResult(pi.intentSender, REQ_DELETE, null, 0, 0, 0)
                                } else {
                                    for (item in items) {
                                        val p = item["path"] as? String
                                        if (p != null) {
                                            try { File(p).delete() } catch (_: Exception) {}
                                        }
                                    }
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                for (item in items) {
                                    val p = item["path"] as? String
                                    if (p != null) {
                                        try { File(p).delete() } catch (_: Exception) {}
                                    }
                                }
                                result.success(true)
                            }
                        } else {
                            for (item in items) {
                                val idStr = item["id"] as? String
                                val isVideo = item["isVideo"] as? Boolean ?: false
                                val p = item["path"] as? String
                                val id = idStr?.toLongOrNull()
                                if (id != null) {
                                    val baseUri = if (isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                                    val uri = ContentUris.withAppendedId(baseUri, id)
                                    try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                                }
                                if (p != null) {
                                    try { File(p).delete() } catch (_: Exception) {}
                                }
                            }
                            result.success(true)
                        }
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GALLERY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "readExif" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.success(emptyMap<String, Any>())
                        return@setMethodCallHandler
                    }
                    Thread {
                        val map = HashMap<String, Any>()
                        try {
                            val exif = ExifInterface(path)
                            exif.getAttribute(ExifInterface.TAG_MAKE)?.let { map["make"] = it }
                            exif.getAttribute(ExifInterface.TAG_MODEL)?.let { map["model"] = it }
                            exif.getAttribute(ExifInterface.TAG_F_NUMBER)?.let { map["aperture"] = "f/$it" }
                            exif.getAttribute(ExifInterface.TAG_EXPOSURE_TIME)?.let { exp ->
                                val d = exp.toDoubleOrNull()
                                if (d != null && d > 0) {
                                    map["shutterSpeed"] = if (d < 1.0) "1/${Math.round(1.0 / d)}s" else "${d}s"
                                } else {
                                    map["shutterSpeed"] = exp
                                }
                            }
                            @Suppress("DEPRECATION")
                            val iso = exif.getAttribute(ExifInterface.TAG_ISO_SPEED_RATINGS)
                            if (iso != null) map["iso"] = "ISO $iso"
                            exif.getAttribute(ExifInterface.TAG_FOCAL_LENGTH)?.let { fl ->
                                val parts = fl.split("/")
                                if (parts.size == 2) {
                                    val n = parts[0].toDoubleOrNull()
                                    val d = parts[1].toDoubleOrNull()
                                    if (n != null && d != null && d != 0.0) {
                                        map["focalLength"] = "${String.format(Locale.US, "%.1f", n / d)} mm"
                                    }
                                } else {
                                    map["focalLength"] = "$fl mm"
                                }
                            }
                            exif.getAttribute(ExifInterface.TAG_FLASH)?.let { f ->
                                val fi = f.toIntOrNull() ?: 0
                                map["flash"] = if ((fi and 1) == 1) "Fired" else "Did not fire"
                            }
                            exif.getAttribute(ExifInterface.TAG_WHITE_BALANCE)?.let { wb ->
                                map["whiteBalance"] = if (wb == "0") "Auto" else "Manual"
                            }
                            exif.getAttribute(ExifInterface.TAG_COLOR_SPACE)?.let { cs ->
                                map["colorSpace"] = if (cs == "1") "sRGB" else "Uncalibrated"
                            }
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(map) }
                    }.start()
                }
                "reverseGeocode" -> {
                    val lat = call.argument<Double>("lat")
                    val lng = call.argument<Double>("lng")
                    if (lat == null || lng == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var place: String? = null
                        try {
                            val geocoder = Geocoder(applicationContext, Locale.getDefault())
                            @Suppress("DEPRECATION")
                            val addresses = geocoder.getFromLocation(lat, lng, 1)
                            if (!addresses.isNullOrEmpty()) {
                                val addr = addresses[0]
                                val parts = listOfNotNull(
                                    addr.subLocality,
                                    addr.locality ?: addr.subAdminArea,
                                    addr.adminArea,
                                    addr.countryName
                                ).distinct()
                                if (parts.isNotEmpty()) {
                                    place = parts.joinToString(", ")
                                }
                            }
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(place) }
                    }.start()
                }
                "canAuthenticateBiometric" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        val bm = getSystemService(BiometricManager::class.java)
                        val can = bm?.canAuthenticate(
                            BiometricManager.Authenticators.BIOMETRIC_STRONG or
                                BiometricManager.Authenticators.BIOMETRIC_WEAK
                        ) == BiometricManager.BIOMETRIC_SUCCESS
                        result.success(can)
                    } else {
                        result.success(false)
                    }
                }
                "authenticateBiometric" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        try {
                            val title = call.argument<String>("title") ?: "Unlock Private Vault"
                            val subtitle = call.argument<String>("subtitle") ?: "Authenticate to view locked media"
                            val promptBuilder = BiometricPrompt.Builder(this)
                                .setTitle(title)
                                .setSubtitle(subtitle)
                                .setNegativeButton("Use PIN", mainExecutor) { _, _ ->
                                    result.success(false)
                                }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                promptBuilder.setAllowedAuthenticators(
                                    BiometricManager.Authenticators.BIOMETRIC_STRONG or
                                        BiometricManager.Authenticators.BIOMETRIC_WEAK
                                )
                            }
                            val cancellation = CancellationSignal()
                            promptBuilder.build().authenticate(
                                cancellation,
                                mainExecutor,
                                object : BiometricPrompt.AuthenticationCallback() {
                                    override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult?) {
                                        result.success(true)
                                    }
                                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                                        result.success(false)
                                    }
                                    override fun onAuthenticationFailed() {
                                        // User can retry within system prompt
                                    }
                                }
                            )
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "setWallpaper" -> {
                    val path = call.argument<String>("path")
                    val target = call.argument<Int>("target") ?: 2 // 0=home, 1=lock, 2=both
                    if (path == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var ok = false
                        try {
                            val wm = WallpaperManager.getInstance(applicationContext)
                            val bitmap = BitmapFactory.decodeFile(path)
                            if (bitmap != null) {
                                val flags = when (target) {
                                    0 -> WallpaperManager.FLAG_SYSTEM
                                    1 -> WallpaperManager.FLAG_LOCK
                                    else -> WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
                                }
                                wm.setBitmap(bitmap, null, true, flags)
                                bitmap.recycle()
                                ok = true
                            }
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "openWithExternal" -> {
                    val path = call.argument<String>("path")
                    val mimeType = call.argument<String>("mimeType") ?: "image/*"
                    val isEdit = call.argument<Boolean>("isEdit") ?: false
                    if (path == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = File(path)
                        val uri: Uri = FileProvider.getUriForFile(
                            applicationContext,
                            "${applicationContext.packageName}.fileprovider",
                            file
                        )
                        val intent = Intent(if (isEdit) Intent.ACTION_EDIT else Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, mimeType)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(intent, if (isEdit) "Edit with" else "Open with"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "renameFile" -> {
                    val path = call.argument<String>("path")
                    val newName = call.argument<String>("newName")
                    if (path == null || newName.isNullOrBlank()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var newPath: String? = null
                        try {
                            val src = File(path)
                            if (src.exists() && src.parentFile != null) {
                                val dst = File(src.parentFile, newName)
                                if (!dst.exists() && src.renameTo(dst)) {
                                    newPath = dst.absolutePath
                                    MediaScannerConnection.scanFile(
                                        applicationContext,
                                        arrayOf(path, newPath),
                                        null,
                                        null
                                    )
                                }
                            }
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(newPath) }
                    }.start()
                }
                "stripExifAndCopy" -> {
                    val path = call.argument<String>("path")
                    val destPath = call.argument<String>("destPath")
                    if (path == null || destPath == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var ok = false
                        try {
                            val bmp = BitmapFactory.decodeFile(path)
                            if (bmp != null) {
                                val outFile = File(destPath)
                                outFile.parentFile?.mkdirs()
                                FileOutputStream(outFile).use { fos ->
                                    bmp.compress(Bitmap.CompressFormat.JPEG, 95, fos)
                                }
                                bmp.recycle()
                                ok = true
                            }
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "grabVideoFrame" -> {
                    val path = call.argument<String>("path")
                    val positionMs = call.argument<Number>("positionMs")?.toLong() ?: 0L
                    val destPath = call.argument<String>("destPath")
                    if (path == null || destPath == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var ok = false
                        val retriever = MediaMetadataRetriever()
                        try {
                            retriever.setDataSource(path)
                            val frame = retriever.getFrameAtTime(
                                positionMs * 1000L,
                                MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                            )
                            if (frame != null) {
                                val outFile = File(destPath)
                                outFile.parentFile?.mkdirs()
                                FileOutputStream(outFile).use { fos ->
                                    frame.compress(Bitmap.CompressFormat.JPEG, 96, fos)
                                }
                                frame.recycle()
                                MediaScannerConnection.scanFile(applicationContext, arrayOf(destPath), null, null)
                                ok = true
                            }
                        } catch (_: Exception) {
                        } finally {
                            try { retriever.release() } catch (_: Exception) {}
                        }
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "trimVideo" -> {
                    val path = call.argument<String>("path")
                    val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
                    val endMs = call.argument<Number>("endMs")?.toLong() ?: -1L
                    val muteAudio = call.argument<Boolean>("muteAudio") ?: false
                    val destPath = call.argument<String>("destPath")
                    if (path == null || destPath == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        val ok = trimVideoNative(path, destPath, startMs * 1000L, endMs * 1000L, muteAudio)
                        if (ok) {
                            MediaScannerConnection.scanFile(applicationContext, arrayOf(destPath), null, null)
                        }
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "getCacheSize" -> {
                    Thread {
                        val size = dirSize(cacheDir) + (externalCacheDir?.let { dirSize(it) } ?: 0L)
                        runOnUiThread { result.success(size) }
                    }.start()
                }
                "clearCache" -> {
                    Thread {
                        deleteDirContents(cacheDir)
                        externalCacheDir?.let { deleteDirContents(it) }
                        runOnUiThread { result.success(true) }
                    }.start()
                }
                "setNomedia" -> {
                    val folderPath = call.argument<String>("folderPath")
                    val enable = call.argument<Boolean>("enable") ?: true
                    if (folderPath == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    Thread {
                        var ok = false
                        try {
                            val nomedia = File(folderPath, ".nomedia")
                            if (enable) {
                                if (!nomedia.exists()) nomedia.createNewFile()
                                ok = nomedia.exists()
                            } else {
                                if (nomedia.exists()) nomedia.delete()
                                ok = !nomedia.exists()
                            }
                            MediaScannerConnection.scanFile(applicationContext, arrayOf(folderPath), null, null)
                        } catch (_: Exception) {}
                        runOnUiThread { result.success(ok) }
                    }.start()
                }
                "getInitialIntent" -> {
                    val act = intent?.action
                    val dataUri = intent?.data?.toString()
                    val mime = intent?.type
                    val map = HashMap<String, Any?>()
                    map["action"] = act
                    map["uri"] = dataUri
                    map["mimeType"] = mime
                    if (dataUri != null && (act == Intent.ACTION_VIEW || act == Intent.ACTION_EDIT)) {
                        map["resolvedPath"] = copyUriToTempFile(intent.data!!)
                    }
                    result.success(map)
                }
                "finishWithPickedFile" -> {
                    val path = call.argument<String>("path")
                    if (path != null) {
                        val file = File(path)
                        val uri = FileProvider.getUriForFile(
                            applicationContext,
                            "${applicationContext.packageName}.fileprovider",
                            file
                        )
                        val resIntent = Intent().apply {
                            data = uri
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        setResult(Activity.RESULT_OK, resIntent)
                        finish()
                        result.success(true)
                    } else {
                        setResult(Activity.RESULT_CANCELED)
                        finish()
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun copyUriToTempFile(uri: Uri): String? {
        return try {
            val ext = contentResolver.getType(uri)?.substringAfter("/")?.let { ".$it" } ?: ".jpg"
            val tmp = File(cacheDir, "intent_view_${System.currentTimeMillis()}$ext")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(tmp).use { output ->
                    input.copyTo(output)
                }
            }
            tmp.absolutePath
        } catch (_: Exception) {
            null
        }
    }

    private fun trimVideoNative(
        srcPath: String,
        dstPath: String,
        startUs: Long,
        endUs: Long,
        muteAudio: Boolean
    ): Boolean {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        return try {
            File(dstPath).parentFile?.mkdirs()
            extractor.setDataSource(srcPath)
            val trackCount = extractor.trackCount
            muxer = MediaMuxer(dstPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val indexMap = HashMap<Int, Int>(trackCount)
            var bufferSize = 1024 * 1024

            for (i in 0 until trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/") || (!muteAudio && mime.startsWith("audio/"))) {
                    extractor.selectTrack(i)
                    val dstIndex = muxer.addTrack(format)
                    indexMap[i] = dstIndex
                    if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                        val maxSize = format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
                        if (maxSize > bufferSize) bufferSize = maxSize
                    }
                }
            }

            if (indexMap.isEmpty()) return false

            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(srcPath)
                val rot = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull()
                if (rot != null) muxer.setOrientationHint(rot)
            } catch (_: Exception) {
            } finally {
                try { retriever.release() } catch (_: Exception) {}
            }

            muxer.start()
            if (startUs > 0) {
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            }

            val dstBuf = ByteBuffer.allocate(bufferSize)
            val bufferInfo = MediaCodec.BufferInfo()
            while (true) {
                bufferInfo.offset = 0
                bufferInfo.size = extractor.readSampleData(dstBuf, 0)
                if (bufferInfo.size < 0) {
                    bufferInfo.size = 0
                    break
                }
                val sampleTime = extractor.sampleTime
                if (endUs > 0 && sampleTime > endUs) {
                    break
                }
                if (sampleTime >= startUs) {
                    bufferInfo.presentationTimeUs = sampleTime - startUs
                    bufferInfo.flags = extractor.sampleFlags
                    val trackIdx = extractor.sampleTrackIndex
                    val dstTrack = indexMap[trackIdx]
                    if (dstTrack != null) {
                        muxer.writeSampleData(dstTrack, dstBuf, bufferInfo)
                    }
                }
                extractor.advance()
            }
            muxer.stop()
            true
        } catch (_: Exception) {
            try { File(dstPath).delete() } catch (_: Exception) {}
            false
        } finally {
            try { extractor.release() } catch (_: Exception) {}
            try { muxer?.release() } catch (_: Exception) {}
        }
    }

    private fun dirSize(dir: File): Long {
        if (!dir.exists()) return 0L
        var sum = 0L
        dir.listFiles()?.forEach { f ->
            sum += if (f.isDirectory) dirSize(f) else f.length()
        }
        return sum
    }

    private fun deleteDirContents(dir: File) {
        if (!dir.exists()) return
        dir.listFiles()?.forEach { f ->
            if (f.isDirectory) f.deleteRecursively() else f.delete()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_TRASH) {
            val success = resultCode == Activity.RESULT_OK
            pendingResult?.success(success)
            pendingResult = null
        } else if (requestCode == REQ_DELETE) {
            val success = resultCode == Activity.RESULT_OK
            if (success) {
                pendingDeleteItems?.forEach { item ->
                    val path = item["path"] as? String
                    if (path != null) {
                        try {
                            val f = File(path)
                            if (f.exists()) f.delete()
                        } catch (_: Exception) {}
                    }
                }
            }
            pendingDeleteItems = null
            pendingResult?.success(success)
            pendingResult = null
        }
    }
}
