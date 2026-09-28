package com.bimapp.msl

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Hand landmarks stream to Dart (lib/services/hand_tracker.dart).
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "bim/hands").setStreamHandler(HandEvents)
        // Native camera preview shown in Flutter (lib/widgets/hand_camera_view.dart).
        flutterEngine.platformViewsController.registry
            .registerViewFactory("bim/camera_view", HandCameraViewFactory(this))
    }
}
