import 'package:flutter/widgets.dart';

import '../config/supabase_config.dart';
import 'sign_mode.dart';

/// One entry of the MSL dictionary (Supabase `signs` table, with
/// assets/signs/signs.json as the offline fallback).
class Sign {
  const Sign({
    required this.label,
    required this.mode,
    required this.malay,
    required this.english,
    required this.image,
    this.description,
    this.topic,
    this.recognizable = true,
  });

  /// From assets/signs/signs.json or the local cache (same format).
  factory Sign.fromJson(Map<String, dynamic> json) => Sign(
        label: json['label'] as String,
        mode: SignMode.values.byName(json['category'] as String),
        malay: json['malay'] as String,
        english: json['english'] as String,
        image: json['image'] as String,
        description: json['description'] as String?,
        topic: json['topic'] as String?,
        recognizable: json['recognizable'] as bool? ?? true,
      );

  /// From a row of the Supabase `signs` table.
  factory Sign.fromRow(Map<String, dynamic> row) => Sign(
        label: row['label'] as String,
        mode: SignMode.values.byName(row['category'] as String),
        malay: row['malay'] as String,
        english: row['english'] as String,
        image: row['image_path'] as String,
        description: row['description'] as String?,
        topic: row['topic'] as String?,
        recognizable: row['recognizable'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'category': mode.name,
        'malay': malay,
        'english': english,
        'image': image,
        'description': description,
        'topic': topic,
        'recognizable': recognizable,
      };

  /// Class label as used by the model (e.g. "A", "3", "MAKAN").
  final String label;
  final SignMode mode;
  final String malay;
  final String english;

  /// Example image: an asset path ("assets/...") or a path in the
  /// 'sign-images' storage bucket. Show it with [imageProvider].
  final String image;

  /// Optional how-to text written by an admin.
  final String? description;

  /// Optional group inside the category, e.g. "Time" or "People".
  final String? topic;

  /// False for words added by an admin that the camera model can't detect yet.
  final bool recognizable;

  /// Topic heading shown in lessons; words without a topic go under "Other".
  String get topicTitle {
    final t = topic?.trim() ?? '';
    return t.isEmpty ? 'Other' : t[0].toUpperCase() + t.substring(1);
  }

  /// False for words added without a picture yet (shown as a text card).
  bool get hasImage => image.trim().isNotEmpty;

  /// Has something to show besides the word itself: a photo, or a moving
  /// figure (the recognisable words are the ones with a BIM-SIGN recording).
  bool get hasPicture => hasImage || (mode == SignMode.word && recognizable);

  ImageProvider get imageProvider =>
      image.startsWith('assets/') ? AssetImage(image) : NetworkImage(SupabaseConfig.signImageUrl(image));

  /// Unique id across modes, e.g. "alphabet:A" (a letter and a number can
  /// share a label in the future, so the mode is part of the key).
  String get key => '${mode.name}:$label';

  /// What text-to-speech should say for this sign (Malay).
  String get spoken => mode == SignMode.alphabet ? label : malay;
}
