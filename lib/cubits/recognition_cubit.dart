import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';
import '../services/app_settings.dart';
import '../services/hand_tracker.dart';
import '../services/landmark_normalizer.dart';
import '../services/motion_buffer.dart';
import '../services/prediction_smoother.dart';
import '../services/sign_classifier.dart';
import '../services/sign_repository.dart';
import 'frame_cubit.dart';

const _keep = Object();

/// State that changes rarely: permission, camera, mode, the stable sign and
/// errors. Per-frame data lives in [FrameCubit].
class RecognitionState {
  const RecognitionState({
    required this.mode,
    required this.frontCamera,
    this.permission,
    this.stableLabel,
    this.stableSign,
    this.error,
  });

  final SignMode mode;
  final bool frontCamera;
  final PermissionStatus? permission;

  /// Label of the stable prediction (null = nothing stable).
  final String? stableLabel;

  /// Dictionary entry for [stableLabel], once looked up.
  final Sign? stableSign;
  final String? error;

  RecognitionState copyWith({
    SignMode? mode,
    bool? frontCamera,
    PermissionStatus? permission,
    Object? stableLabel = _keep,
    Object? stableSign = _keep,
    Object? error = _keep,
  }) => RecognitionState(
    mode: mode ?? this.mode,
    frontCamera: frontCamera ?? this.frontCamera,
    permission: permission ?? this.permission,
    stableLabel: identical(stableLabel, _keep) ? this.stableLabel : stableLabel as String?,
    stableSign: identical(stableSign, _keep) ? this.stableSign : stableSign as Sign?,
    error: identical(error, _keep) ? this.error : error as String?,
  );
}

/// Camera → landmarks → classifier → smoothed result. Shared by the
/// Recognize screen, practice mode and the camera quiz.
///
/// Emits its own state only when something other than the frame changes;
/// per-frame updates go to [frames] so the rest of the screen does not
/// rebuild 30 times a second.
class RecognitionCubit extends Cubit<RecognitionState> {
  RecognitionCubit({SignMode mode = SignMode.alphabet})
    : super(RecognitionState(mode: mode, frontCamera: AppSettings.instance.frontCamera));

  final frames = FrameCubit();

  final _classifiers = <SignMode, SignClassifier>{};
  late final _smoother = PredictionSmoother(minConfidence: AppSettings.instance.minConfidence);
  StreamSubscription<HandFrame>? _sub;
  DateTime? _lastFrameAt;

  /// Recent frames for the moving-word model.
  final _motion = MotionBuffer();
  static const _minMotion = Duration(milliseconds: 1000);

  Future<void> start() async {
    if (kIsWeb) {
      if (!isClosed) emit(state.copyWith(permission: PermissionStatus.denied, error: 'Camera recognition needs the Android or iOS app.'));
      return;
    }
    final status = await Permission.camera.request();
    if (isClosed) return;
    emit(state.copyWith(permission: status));
    if (!status.isGranted) return;
    try {
      await _classifierFor(state.mode);
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(error: 'Could not load sign model: $e'));
    }
    if (isClosed) return;
    _sub ??= HandTracker.frames.listen(
      _onFrame,
      onError: (Object e) {
        if (isClosed) return;
        emit(state.copyWith(error: e is PlatformException ? (e.message ?? e.code) : '$e'));
      },
    );
  }

  Future<SignClassifier> _classifierFor(SignMode mode) async => _classifiers[mode] ??= await SignClassifier.load(mode);

  Future<void> setMode(SignMode mode) async {
    if (kIsWeb) return;
    await _classifierFor(mode);
    if (isClosed) return;
    emit(state.copyWith(mode: mode));
    reset();
  }

  void switchCamera() {
    emit(state.copyWith(frontCamera: !state.frontCamera));
    reset();
  }

  /// Forget the current result (e.g. after a camera switch or a quiz answer).
  void reset() {
    if (isClosed) return;
    _smoother.reset();
    _motion.clear();
    final f = frames.state;
    frames.update(FrameState(fps: f.fps, framesReceived: f.framesReceived));
    _setStable(null);
  }

  void _onFrame(HandFrame f) {
    if (isClosed) return;
    final classifier = _classifiers[state.mode];
    final hand = f.primaryHand;
    Prediction? raw;
    if (classifier != null && classifier.isMotion) {
      _motion.add(f);
      // A word takes about 2 s: wait for 1 s of history with hands in most of it.
      if (hand != null && _motion.span >= _minMotion && _motion.handCoverage >= 0.5) {
        final features = _motion.features();
        if (features != null) raw = classifier.predict(features);
      }
    } else if (classifier != null && hand != null) {
      raw = classifier.predict(normalizeLandmarks(hand.landmarks, f.width, f.height));
    }
    final s = _smoother.add(raw);

    var fps = frames.state.fps;
    final now = DateTime.now();
    if (_lastFrameAt != null) {
      final dt = now.difference(_lastFrameAt!).inMicroseconds / 1e6;
      if (dt > 0) fps = fps * 0.9 + (1 / dt) * 0.1;
    }
    _lastFrameAt = now;
    frames.update(
      FrameState(frame: f, fps: fps, framesReceived: frames.state.framesReceived + 1, confidence: s?.confidence),
    );

    if (state.error != null) emit(state.copyWith(error: null));
    if (s?.label != state.stableLabel) _setStable(s?.label);
  }

  void _setStable(String? label) {
    emit(state.copyWith(stableLabel: label, stableSign: null));
    if (label == null) return;
    final mode = state.mode;
    SignRepository.instance.find(mode, label).then((sign) {
      if (isClosed || state.stableLabel != label || state.mode != mode) return;
      emit(state.copyWith(stableSign: sign));
    });
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    for (final c in _classifiers.values) {
      c.close();
    }
    await frames.close();
    return super.close();
  }
}
