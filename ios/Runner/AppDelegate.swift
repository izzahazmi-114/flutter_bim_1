import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lets flutter_local_notifications show reminders while the app is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Camera hand tracking, like MainActivity.kt on Android.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BimHandCamera") {
      // Hand landmarks stream to Dart (lib/services/hand_tracker.dart).
      FlutterEventChannel(name: "bim/hands", binaryMessenger: registrar.messenger())
        .setStreamHandler(HandEvents.shared)
      // Native camera preview shown in Flutter (lib/widgets/hand_camera_view.dart).
      registrar.register(HandCameraViewFactory(), withId: "bim/camera_view")
    }
  }
}
