package com.gurchit.maximus.maximus

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    // "Save to gallery" for a shared idea. From Android 10 an app may add its
    // own pictures without a storage permission; before that it may not, so
    // the button is not offered there.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "maximus/gallery")
            .setMethodCallHandler { call, result ->
                val canSave = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
                when (call.method) {
                    "supported" -> result.success(canSave)
                    "save" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = call.argument<String>("name")
                        if (!canSave || bytes == null || name == null) {
                            result.success(false)
                        } else {
                            thread {
                                val ok = savePicture(bytes, name)
                                runOnUiThread { result.success(ok) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun savePicture(bytes: ByteArray, name: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Maximus")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: return false
        return try {
            contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            true
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            false
        }
    }
}
