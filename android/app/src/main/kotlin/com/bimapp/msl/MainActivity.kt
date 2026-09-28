package com.bimapp.msl

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        CrashReporter.install(this)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Hand landmarks stream to Dart (lib/services/hand_tracker.dart).
        EventChannel(messenger, "bim/hands").setStreamHandler(HandEvents)
        // Native camera preview shown in Flutter (lib/widgets/hand_camera_view.dart).
        flutterEngine.platformViewsController.registry
            .registerViewFactory("bim/camera_view", HandCameraViewFactory(this))
        // Previous crash report, shown on startup (lib/services/crash_report.dart).
        MethodChannel(messenger, "bim/crash").setMethodCallHandler { call, result ->
            if (call.method == "takeLastCrash") result.success(CrashReporter.takeLastCrash(this))
            else result.notImplemented()
        }
    }
}
