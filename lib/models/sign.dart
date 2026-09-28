import 'sign_mode.dart';

/// One entry of the MSL dictionary (assets/signs/signs.json).
class Sign {
  const Sign({
    required this.label,
    required this.mode,
    required this.malay,
    required this.english,
    required this.image,
  });

  factory Sign.fromJson(Map<String, dynamic> json) => Sign(
        label: json['label'] as String,
        mode: SignMode.values.byName(json['category'] as String),
        malay: json['malay'] as String,
        english: json['english'] as String,
        image: json['image'] as String,
      );

  /// Class label as used by the model (e.g. "A", "3", "MAKAN").
  final String label;
  final SignMode mode;
  final String malay;
  final String english;

  /// Asset path of the example image.
  final String image;

  /// Unique id across modes, e.g. "alphabet:A" (a letter and a number can
  /// share a label in the future, so the mode is part of the key).
  String get key => '${mode.name}:$label';

  /// What text-to-speech should say for this sign (Malay).
  String get spoken => mode == SignMode.alphabet ? label : malay;
}
