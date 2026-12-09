import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import 'app_settings.dart';
import 'hand_tracker.dart';
import 'landmark_normalizer.dart';
import 'prediction_smoother.dart';
import 'sign_classifier.dart';
import 'sign_repository.dart';

/// Camera → landmarks → classifier → smoothed result. Shared by the
/// Recognize screen, practice mode and the camera quiz.
class RecognitionController extends ChangeNotifier {
  RecognitionController({this._mode = SignMode.alphabet, this.onStable});

  /// Called whenever the stable sign changes (null = nothing stable).
  final void Function(Sign? sign, Prediction? prediction)? onStable;

  final _classifiers = <SignMode, SignClassifier>{};
  late final _smoother = PredictionSmoother(minConfidence: AppSettings.instance.minConfidence);
  StreamSubscription<HandFrame>? _sub;
  bool _disposed = false;

  SignMode _mode;
  SignMode get mode => _mode;

  PermissionStatus? permission;
  bool frontCamera = AppSettings.instance.frontCamera;
  HandFrame? frame;
  Prediction? stable;
  Sign? stableSign;
  double fps = 0;
  String? error;
  int framesReceived = 0;
  DateTime? _lastFrameAt;

  Future<void> start() async {
    if (kIsWeb) {
      error = 'Camera recognition needs the Android or iOS app.';
      permission = PermissionStatus.denied;
      notifyListeners();
      return;
    }
    final status = await Permission.camera.request();
    if (_disposed) return;
    permission = status;
    notifyListeners();
    if (!status.isGranted) return;
    try {
      await _classifierFor(_mode);
    } catch (e) {
      error = 'Could not load sign model: $e';
      notifyListeners();
    }
    _sub ??= HandTracker.frames.listen(_onFrame, onError: (Object e) {
      error = e is PlatformException ? (e.message ?? e.code) : '$e';
      notifyListeners();
    });
  }

  Future<SignClassifier> _classifierFor(SignMode mode) async =>
      _classifiers[mode] ??= await SignClassifier.load(mode);

  Future<void> setMode(SignMode mode) async {
    if (kIsWeb) return;
    await _classifierFor(mode);
    _mode = mode;
    reset();
  }

  void switchCamera() {
    frontCamera = !frontCamera;
    reset();
  }

  /// Forget the current result (e.g. after a camera switch or a quiz answer).
  void reset() {
    _smoother.reset();
    frame = null;
    _setStable(null);
    notifyListeners();
  }

  void _onFrame(HandFrame f) {
    final classifier = _classifiers[_mode];
    final hand = f.primaryHand;
    Prediction? raw;
    if (classifier != null && hand != null) {
      raw = classifier.predict(normalizeLandmarks(hand.landmarks, f.width, f.height));
    }
    final s = _smoother.add(raw);

    final now = DateTime.now();
    if (_lastFrameAt != null) {
      final dt = now.difference(_lastFrameAt!).inMicroseconds / 1e6;
      if (dt > 0) fps = fps * 0.9 + (1 / dt) * 0.1;
    }
    _lastFrameAt = now;
    frame = f;
    framesReceived++;
    error = null;

    if (s?.label != stable?.label) {
      _setStable(s);
    } else {
      stable = s; // same label, refreshed confidence
    }
    notifyListeners();
  }

  void _setStable(Prediction? p) {
    stable = p;
    stableSign = null;
    final mode = _mode;
    if (p == null) {
      onStable?.call(null, null);
      return;
    }
    SignRepository.instance.find(mode, p.label).then((sign) {
      if (_disposed || stable?.label != p.label || _mode != mode) return;
      stableSign = sign;
      onStable?.call(sign, p);
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    for (final c in _classifiers.values) {
      c.close();
    }
    super.dispose();
  }
}
