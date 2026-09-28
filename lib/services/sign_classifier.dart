import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/sign_mode.dart';

class Prediction {
  const Prediction(this.label, this.confidence);

  final String label;
  final double confidence;
}

/// Runs the per-mode TFLite classifier on normalised landmarks.
class SignClassifier {
  SignClassifier._(this.mode, this._interpreter, this.labels);

  final SignMode mode;
  final Interpreter _interpreter;
  final List<String> labels;

  static Future<SignClassifier> load(SignMode mode) async {
    final interpreter = await Interpreter.fromAsset(mode.modelAsset);
    final labels = (await rootBundle.loadString(mode.labelsAsset))
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    return SignClassifier._(mode, interpreter, labels);
  }

  Prediction predict(Float32List features) {
    final output = [List<double>.filled(labels.length, 0)];
    _interpreter.run([features], output);
    final probs = output[0];
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    return Prediction(labels[best], probs[best]);
  }

  void close() => _interpreter.close();
}
