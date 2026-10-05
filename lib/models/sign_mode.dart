/// Recognition mode. Each mode has its own small TFLite model. Letters and
/// numbers are still handshapes, trained by ml/scripts/train.py (one model
/// per mode is far more accurate than one combined model because some
/// letters and numbers look alike). Words move, so their model looks at a
/// clip of frames; it's trained on the BIM-SIGN Pose dataset by
/// ml/scripts/train_motion.py.
enum SignMode {
  alphabet('Alphabet', 'ml/models/alphabet'),
  number('Number', 'ml/models/number'),
  word('Word', 'ml/models/word_motion');

  const SignMode(this.title, this.modelDir);

  final String title;
  final String modelDir;

  String get modelAsset => '$modelDir/model.tflite';
  String get labelsAsset => '$modelDir/labels.txt';
}
