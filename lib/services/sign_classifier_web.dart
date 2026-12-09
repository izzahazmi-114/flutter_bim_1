import 'dart:typed_data';
import '../models/sign_mode.dart';
import 'sign_prediction.dart';
export 'sign_prediction.dart';

/// Browser inference needs a separate camera and ML implementation.
class SignClassifier {
  static const unavailable =
      'Camera recognition is available in the Android and iOS app. '
      'You can still explore the dictionary, lessons and Bimo shop here.';

  static Future<SignClassifier> load(SignMode mode) async =>
      throw UnsupportedError(unavailable);
  bool get isMotion => false;
  final List<String> labels = const [];
  Prediction predict(Float32List features) => throw UnsupportedError(unavailable);
  void close() {}
}
