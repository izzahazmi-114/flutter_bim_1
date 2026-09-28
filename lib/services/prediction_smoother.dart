import 'dart:collection';

import 'sign_classifier.dart';

/// Stops the result flickering between frames: a label is only reported when
/// it wins a majority of the last [window] confident predictions.
class PredictionSmoother {
  PredictionSmoother({this.window = 8, this.minVotes = 5, this.minConfidence = 0.7});

  final int window;
  final int minVotes;
  final double minConfidence;

  final _recent = Queue<Prediction?>();

  /// Add the prediction for the newest frame (null = no hand) and return the
  /// stable prediction, or null if nothing is stable yet.
  Prediction? add(Prediction? p) {
    _recent.addLast(p != null && p.confidence >= minConfidence ? p : null);
    while (_recent.length > window) {
      _recent.removeFirst();
    }

    final votes = <String, List<double>>{};
    for (final r in _recent) {
      if (r != null) (votes[r.label] ??= []).add(r.confidence);
    }
    String? bestLabel;
    var bestCount = 0;
    votes.forEach((label, confs) {
      if (confs.length > bestCount) {
        bestLabel = label;
        bestCount = confs.length;
      }
    });
    if (bestLabel == null || bestCount < minVotes) return null;
    final confs = votes[bestLabel]!;
    return Prediction(bestLabel!, confs.reduce((a, b) => a + b) / confs.length);
  }

  void reset() => _recent.clear();
}
