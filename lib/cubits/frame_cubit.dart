import 'package:flutter_bloc/flutter_bloc.dart';

import '../services/hand_tracker.dart';

/// Per-frame data: changes ~30 times a second. Only small widgets (the hand
/// overlay, confidence bar, diagnostics) should listen to it.
class FrameState {
  const FrameState({this.frame, this.fps = 0, this.framesReceived = 0, this.confidence});

  final HandFrame? frame;
  final double fps;
  final int framesReceived;

  /// Confidence of the current stable prediction, null if nothing is stable.
  final double? confidence;
}

/// Written by [RecognitionCubit] for every camera frame.
class FrameCubit extends Cubit<FrameState> {
  FrameCubit() : super(const FrameState());

  void update(FrameState state) => emit(state);
}
