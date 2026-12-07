package com.pixcar.app

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val storageChannel = "com.pixcar.app/storage"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "getDiskSpace") {
                    val path = call.argument<String>("path") ?: filesDir.absolutePath
                    try {
                        val stat = StatFs(path)
                        val freeBytes = stat.availableBytes
                        val totalBytes = stat.totalBytes
                        result.success(
                            mapOf(
                                "freeBytes" to freeBytes,
                                "totalBytes" to totalBytes
                            )
                        )
                    } catch (e: Exception) {
                        result.error("STATFS_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
