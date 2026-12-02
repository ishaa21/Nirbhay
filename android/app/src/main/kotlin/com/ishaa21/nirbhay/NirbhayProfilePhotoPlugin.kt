package com.ishaa21.nirbhay

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream

class NirbhayProfilePhotoPlugin(
    private val activity: Activity,
    flutterEngine: FlutterEngine,
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "NirbhayProfilePhoto"
        private const val CHANNEL = "com.ishaa21.nirbhay/profile_photo"
        private const val REQ_PICK_GALLERY = 9401
        private const val REQ_TAKE_PHOTO = 9402
        private const val MAX_DIMENSION = 512
    }

    private val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
        setMethodCallHandler(this@NirbhayProfilePhotoPlugin)
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingUserId: String = "default"
    private var pendingCameraFile: File? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickFromGallery" -> {
                if (pendingResult != null) {
                    result.error("BUSY", "Another photo picker request is already active.", null)
                    return
                }
                pendingResult = result
                pendingUserId = sanitizeUserId(call.argument<String>("userId"))

                try {
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                        type = "image/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }
                    activity.startActivityForResult(
                        Intent.createChooser(intent, "Select Profile Photo"),
                        REQ_PICK_GALLERY,
                    )
                } catch (e: Exception) {
                    pendingResult = null
                    result.error("PICKER_ERROR", e.message ?: "Unable to open gallery.", null)
                }
            }
            "takePhoto" -> {
                if (pendingResult != null) {
                    result.error("BUSY", "Another photo request is already active.", null)
                    return
                }
                pendingResult = result
                pendingUserId = sanitizeUserId(call.argument<String>("userId"))

                try {
                    val cameraDir = File(activity.cacheDir, "profile_camera").apply { mkdirs() }
                    val tempFile = File(cameraDir, "capture_${System.currentTimeMillis()}.jpg")
                    pendingCameraFile = tempFile

                    val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
                    try {
                        val authority = "${activity.packageName}.fileprovider"
                        val photoUri = FileProvider.getUriForFile(activity, authority, tempFile)
                        intent.putExtra(MediaStore.EXTRA_OUTPUT, photoUri)
                        intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    } catch (e: Exception) {
                        Log.w(TAG, "FileProvider unavailable, falling back to thumbnail: ${e.message}")
                        pendingCameraFile = null
                    }

                    activity.startActivityForResult(intent, REQ_TAKE_PHOTO)
                } catch (e: Exception) {
                    pendingResult = null
                    pendingCameraFile = null
                    result.error("CAMERA_ERROR", e.message ?: "Unable to open camera.", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_PICK_GALLERY && requestCode != REQ_TAKE_PHOTO) {
            return false
        }

        val result = pendingResult
        val userId = pendingUserId
        val cameraFile = pendingCameraFile
        pendingResult = null
        pendingCameraFile = null

        if (result == null) return true

        if (resultCode != Activity.RESULT_OK) {
            cameraFile?.delete()
            result.success(null)
            return true
        }

        try {
            val savedPath = when (requestCode) {
                REQ_PICK_GALLERY -> {
                    val uri = data?.data
                    if (uri == null) {
                        null
                    } else {
                        saveResizedFromUri(uri, userId)
                    }
                }
                REQ_TAKE_PHOTO -> {
                    if (cameraFile != null && cameraFile.exists() && cameraFile.length() > 0) {
                        val path = saveResizedFromFile(cameraFile, userId)
                        cameraFile.delete()
                        path
                    } else {
                        @Suppress("DEPRECATION")
                        val thumbnail = data?.extras?.get("data") as? Bitmap
                        if (thumbnail != null) {
                            saveBitmap(thumbnail, userId)
                        } else {
                            null
                        }
                    }
                }
                else -> null
            }

            result.success(savedPath)
        } catch (e: Exception) {
            Log.e(TAG, "Error processing selected image", e)
            cameraFile?.delete()
            result.error("IMAGE_PROCESS_ERROR", e.message ?: "Failed to process image.", null)
        }
        return true
    }

    private fun sanitizeUserId(raw: String?): String {
        val trimmed = raw?.trim() ?: ""
        if (trimmed.isEmpty()) return "default"
        return trimmed.replace(Regex("[^a-zA-Z0-9_-]"), "_")
    }

    private fun saveResizedFromUri(uri: Uri, userId: String): String? {
        val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        activity.contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, boundsOpts)
        } ?: return null

        val sampleSize = computeSampleSize(boundsOpts.outWidth, boundsOpts.outHeight, MAX_DIMENSION)
        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }

        var bitmap = activity.contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, decodeOpts)
        } ?: return null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                activity.contentResolver.openInputStream(uri)?.use { exifStream ->
                    bitmap = applyExifRotation(bitmap, exifStream)
                }
            } catch (_: Exception) {}
        }

        return saveBitmap(bitmap, userId)
    }

    private fun saveResizedFromFile(file: File, userId: String): String? {
        val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.absolutePath, boundsOpts)
        val sampleSize = computeSampleSize(boundsOpts.outWidth, boundsOpts.outHeight, MAX_DIMENSION)
        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }

        var bitmap = BitmapFactory.decodeFile(file.absolutePath, decodeOpts) ?: return null
        try {
            val exif = ExifInterface(file.absolutePath)
            bitmap = rotateByExif(bitmap, exif)
        } catch (_: Exception) {}

        return saveBitmap(bitmap, userId)
    }

    private fun applyExifRotation(bitmap: Bitmap, stream: InputStream): Bitmap {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return bitmap
        val exif = ExifInterface(stream)
        return rotateByExif(bitmap, exif)
    }

    private fun rotateByExif(bitmap: Bitmap, exif: ExifInterface): Bitmap {
        val orientation = exif.getAttributeInt(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.ORIENTATION_NORMAL,
        )
        val degrees = when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        if (degrees == 0f) return bitmap

        val matrix = Matrix().apply { postRotate(degrees) }
        val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        if (rotated != bitmap) bitmap.recycle()
        return rotated
    }

    private fun computeSampleSize(width: Int, height: Int, target: Int): Int {
        var inSampleSize = 1
        if (height > target || width > target) {
            val halfHeight = height / 2
            val halfWidth = width / 2
            while (halfHeight / inSampleSize >= target && halfWidth / inSampleSize >= target) {
                inSampleSize *= 2
            }
        }
        return inSampleSize.coerceAtLeast(1)
    }

    private fun saveBitmap(source: Bitmap, userId: String): String {
        val scaled = scaleDownIfNeeded(source, MAX_DIMENSION)

        val avatarsDir = File(activity.filesDir, "profile_avatars").apply { mkdirs() }
        // Clean previous avatar files for this user so storage remains bounded
        avatarsDir.listFiles()?.forEach { file ->
            if (file.name.startsWith("avatar_${userId}_")) {
                file.delete()
            }
        }

        val outFile = File(avatarsDir, "avatar_${userId}_${System.currentTimeMillis()}.jpg")
        FileOutputStream(outFile).use { out ->
            scaled.compress(Bitmap.CompressFormat.JPEG, 88, out)
        }
        if (scaled != source) {
            scaled.recycle()
        }
        return outFile.absolutePath
    }

    private fun scaleDownIfNeeded(bitmap: Bitmap, maxDim: Int): Bitmap {
        val w = bitmap.width
        val h = bitmap.height
        if (w <= maxDim && h <= maxDim) return bitmap
        val ratio = minOf(maxDim.toFloat() / w, maxDim.toFloat() / h)
        val newW = (w * ratio).toInt().coerceAtLeast(1)
        val newH = (h * ratio).toInt().coerceAtLeast(1)
        return Bitmap.createScaledBitmap(bitmap, newW, newH, true)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
