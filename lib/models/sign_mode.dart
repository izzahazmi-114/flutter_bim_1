/// Recognition mode. Each mode has its own small TFLite model, trained by
/// ml/scripts/train.py (one model per mode is far more accurate than one
/// combined model because some letters and numbers look alike).
enum SignMode {
  alphabet('Alphabet', 'ml/models/alphabet'),
  number('Number', 'ml/models/number'),
  word('Word', 'ml/models/word');

  const SignMode(this.title, this.modelDir);

  final String title;
  final String modelDir;

  String get modelAsset => '$modelDir/model.tflite';
  String get labelsAsset => '$modelDir/labels.txt';
}
