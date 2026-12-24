package com.alarmtech.sadatkemal

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.alarmtech.sadatkemal/private_notes").setMethodCallHandler { call, result ->
            if (call.method != "directory") {
                result.notImplemented()
            } else {
                val directory = File(noBackupFilesDir, "notes")
                if (directory.isDirectory || directory.mkdirs()) {
                    result.success(directory.absolutePath)
                } else {
                    result.error("DIRECTORY_UNAVAILABLE", "Private storage unavailable", null)
                }
            }
        }
    }
}
