import AVFoundation
import Flutter
import MediaPipeTasksVision
import UIKit

/// Forwards hand-landmark results from the camera thread to Dart
/// (lib/services/hand_tracker.dart). iOS twin of HandEvents.kt.
final class HandEvents: NSObject, FlutterStreamHandler {
  static let shared = HandEvents()

  private var sink: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func send(_ event: [String: Any]) {
    DispatchQueue.main.async { self.sink?(event) }
  }

  func error(_ message: String) {
    DispatchQueue.main.async {
      self.sink?(FlutterError(code: "hand_tracking", message: message, details: nil))
    }
  }
}

/// Creates the "bim/camera_view" platform view (lib/widgets/hand_camera_view.dart).
final class HandCameraViewFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let front = (args as? [String: Any])?["front"] as? Bool ?? true
    return HandCameraView(frame: frame, front: front)
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

/// Camera preview + MediaPipe HandLandmarker. iOS twin of HandCameraView.kt.
///
/// Only the landmarks (not the camera frames) are sent to Dart. Frames are
/// rotated upright and not mirrored before detection, so coordinates match
/// Android and the training data; the preview is mirrored for the front
/// camera and Dart mirrors the overlay to match.
final class HandCameraView: NSObject, FlutterPlatformView, HandLandmarkerLiveStreamDelegate {
  // Declared as a Flutter asset in pubspec.yaml (single copy, shared with ml/).
  private static let modelAsset = "ml/models/hand_landmarker.task"

  private let container: PreviewView
  private let front: Bool
  private let session = AVCaptureSession()
  // Camera frames and the hand model both run here, off the main thread.
  private let queue = DispatchQueue(label: "bim.hand_camera")
  private lazy var frames = FrameReceiver(owner: self)

  private var landmarker: HandLandmarker?
  // Why the hand model failed to load, re-sent instead of "not loaded yet".
  private var modelError: String?
  private var reportedNoModel = false

  // Size of the image handed to MediaPipe.
  private var frameWidth = 0
  private var frameHeight = 0
  private var lastTimestamp = 0

  init(frame: CGRect, front: Bool) {
    container = PreviewView(frame: frame)
    self.front = front
    super.init()
    container.previewLayer.session = session
    queue.async { [weak self] in
      self?.createLandmarker()
      self?.startCamera()
    }
  }

  deinit {
    // The view is gone; stop the camera without blocking the main thread.
    let session = self.session
    queue.async { session.stopRunning() }
  }

  func view() -> UIView { container }

  private func createLandmarker() {
    let key = FlutterDartProject.lookupKey(forAsset: Self.modelAsset)
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else {
      modelError = "Could not load hand model: \(Self.modelAsset) is missing from the app"
      HandEvents.shared.error(modelError!)
      return
    }
    let options = HandLandmarkerOptions()
    options.baseOptions.modelAssetPath = path
    options.runningMode = .liveStream
    options.numHands = 2
    options.minHandDetectionConfidence = 0.5
    options.minHandPresenceConfidence = 0.5
    options.minTrackingConfidence = 0.5
    options.handLandmarkerLiveStreamDelegate = self
    do {
      landmarker = try HandLandmarker(options: options)
    } catch {
      modelError = "Could not load hand model: \(error.localizedDescription)"
      HandEvents.shared.error(modelError!)
    }
  }

  private func startCamera() {
    let position: AVCaptureDevice.Position = front ? .front : .back
    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
      HandEvents.shared.error("Could not open camera: no \(front ? "front" : "back") camera")
      return
    }
    do {
      let input = try AVCaptureDeviceInput(device: device)
      session.beginConfiguration()
      // 4:3 at 640x480, like the Android analysis image.
      if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
      guard session.canAddInput(input) else {
        session.commitConfiguration()
        HandEvents.shared.error("Could not open camera: input not supported")
        return
      }
      session.addInput(input)

      let output = AVCaptureVideoDataOutput()
      output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
      // Keep only the latest frame, like STRATEGY_KEEP_ONLY_LATEST.
      output.alwaysDiscardsLateVideoFrames = true
      output.setSampleBufferDelegate(frames, queue: queue)
      guard session.canAddOutput(output) else {
        session.commitConfiguration()
        HandEvents.shared.error("Could not open camera: output not supported")
        return
      }
      session.addOutput(output)
      if let connection = output.connection(with: .video) {
        // Upright (the app is portrait only) and not mirrored.
        if #available(iOS 17.0, *) {
          if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
        } else if connection.isVideoOrientationSupported {
          connection.videoOrientation = .portrait
        }
        if connection.isVideoMirroringSupported {
          connection.automaticallyAdjustsVideoMirroring = false
          connection.isVideoMirrored = false
        }
      }
      session.commitConfiguration()
      session.startRunning()
    } catch {
      HandEvents.shared.error("Could not open camera: \(error.localizedDescription)")
    }
  }

  /// Runs on [queue] for every camera frame.
  fileprivate func analyze(_ sampleBuffer: CMSampleBuffer) {
    guard let detector = landmarker else {
      if !reportedNoModel {
        reportedNoModel = true
        HandEvents.shared.error(modelError ?? "Hand model not loaded yet")
      }
      return
    }
    guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    // MediaPipe requires strictly increasing timestamps.
    let now = max(Self.nowMs(), lastTimestamp + 1)
    lastTimestamp = now
    frameWidth = CVPixelBufferGetWidth(pixels)
    frameHeight = CVPixelBufferGetHeight(pixels)
    do {
      // Already rotated upright by the connection.
      let image = try MPImage(sampleBuffer: sampleBuffer, orientation: .up)
      try detector.detectAsync(image: image, timestampInMilliseconds: now)
    } catch {
      HandEvents.shared.error("Frame analysis failed: \(error.localizedDescription)")
    }
  }

  func handLandmarker(
    _ handLandmarker: HandLandmarker,
    didFinishDetection result: HandLandmarkerResult?,
    timestampInMilliseconds: Int,
    error: Error?
  ) {
    if let error {
      HandEvents.shared.error("HandLandmarker error: \(error.localizedDescription)")
      return
    }
    guard let result else { return }
    let hands: [[String: Any]] = result.landmarks.enumerated().map { i, landmarks in
      var flat = [Float](repeating: 0, count: 63)
      for (j, p) in landmarks.prefix(21).enumerated() {
        flat[j * 3] = p.x
        flat[j * 3 + 1] = p.y
        flat[j * 3 + 2] = p.z
      }
      let category = i < result.handedness.count ? result.handedness[i].first : nil
      return [
        // Arrives in Dart as a Float32List, like Android's FloatArray.
        "landmarks": FlutterStandardTypedData(float32: flat.withUnsafeBufferPointer { Data(buffer: $0) }),
        "handedness": category?.categoryName ?? "",
        "score": Double(category?.score ?? 0),
      ]
    }
    HandEvents.shared.send([
      "width": frameWidth,
      "height": frameHeight,
      "front": front,
      "hands": hands,
      "inferenceMs": Self.nowMs() - timestampInMilliseconds,
    ])
  }

  private static func nowMs() -> Int { Int(CACurrentMediaTime() * 1000) }
}

/// Receives camera frames for a [HandCameraView] without keeping it alive:
/// the capture output holds on to its delegate.
private final class FrameReceiver: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
  weak var owner: HandCameraView?

  init(owner: HandCameraView) {
    self.owner = owner
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    owner?.analyze(sampleBuffer)
  }
}

/// Black view whose camera preview keeps the image's aspect ratio (like
/// FIT_CENTER on Android), so Dart can overlay landmarks 1:1.
private final class PreviewView: UIView {
  let previewLayer = AVCaptureVideoPreviewLayer()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .black
    previewLayer.videoGravity = .resizeAspect
    layer.addSublayer(previewLayer)
  }

  required init?(coder: NSCoder) {
    fatalError("not used")
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    previewLayer.frame = bounds
  }
}
