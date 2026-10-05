import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A word for the fingerspelling Speed Run.
@immutable
class SpeedRunWord {
  const SpeedRunWord(this.word, [this.meaning]);

  factory SpeedRunWord.fromJson(Map<String, dynamic> j) => SpeedRunWord(j['word'] as String, j['meaning'] as String?);

  /// Upper-case letters only, e.g. 'MAKAN'.
  final String word;

  /// Shown after answering, e.g. 'Eat'. Optional.
  final String? meaning;

  WordLength get length => WordLength.of(word);

  Map<String, dynamic> toJson() => {'word': word, 'meaning': meaning};
}

/// Difficulty group. Short words come first in a run, long ones at high speed.
enum WordLength {
  short('Short', 'Up to 4 letters'),
  medium('Medium', '5–6 letters'),
  long('Long', '7+ letters, or with J / Z');

  const WordLength(this.title, this.description);

  final String title;
  final String description;

  /// J and Z are signed with a movement a photo can't show, so words with
  /// them count as long (hard) whatever their length.
  static WordLength of(String word) {
    if (word.contains(RegExp('[JZ]')) || word.length >= 7) return long;
    return word.length <= 4 ? short : medium;
  }
}

/// Loads Speed Run words from Supabase (managed in Admin → Speed Run words),
/// falling back to the last downloaded copy and then to [defaults] offline.
class SpeedRunWords {
  SpeedRunWords._();

  static final SpeedRunWords instance = SpeedRunWords._();

  static const _table = 'speed_run_words';
  static const _cacheKey = 'speed_run_words_cache';

  Future<List<SpeedRunWord>>? _words;

  Future<List<SpeedRunWord>> all() => _words ??= _load();

  /// Download again on the next [all] (e.g. after an admin edits the list).
  void refresh() => _words = null;

  /// Error message for an invalid word, or null if it's fine.
  static String? validate(String word) {
    if (word.length < 2) return 'At least 2 letters';
    if (word.length > 15) return 'At most 15 letters';
    if (!RegExp(r'^[A-Z]+$').hasMatch(word)) return 'Letters A–Z only, no spaces';
    return null;
  }

  /// Upper case, letters only.
  static String normalize(String s) => s.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');

  Future<List<SpeedRunWord>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      // RLS only returns published words to players.
      final rows = await Supabase.instance.client
          .from(_table)
          .select('word, meaning')
          .eq('published', true)
          .timeout(const Duration(seconds: 8));
      final words = [for (final r in rows) SpeedRunWord.fromJson(r)];
      // An empty list would make the game unplayable; keep the defaults then.
      if (words.isNotEmpty) {
        await prefs.setString(_cacheKey, jsonEncode([for (final w in words) w.toJson()]));
        return words;
      }
    } catch (e) {
      debugPrint('SpeedRunWords: download failed, using offline copy ($e)');
    }
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      return [for (final e in jsonDecode(cached) as List<dynamic>) SpeedRunWord.fromJson(e as Map<String, dynamic>)];
    }
    return defaults;
  }

  /// Built-in list, also seeded into Supabase by supabase/005_speed_run_words.sql.
  static const defaults = [
    SpeedRunWord('API', 'Fire'),
    SpeedRunWord('IBU', 'Mother'),
    SpeedRunWord('AYAH', 'Father'),
    SpeedRunWord('MATA', 'Eye'),
    SpeedRunWord('KAKI', 'Leg'),
    SpeedRunWord('NASI', 'Rice'),
    SpeedRunWord('AIR', 'Water'),
    SpeedRunWord('BUKU', 'Book'),
    SpeedRunWord('ROTI', 'Bread'),
    SpeedRunWord('SUSU', 'Milk'),
    SpeedRunWord('TEH', 'Tea'),
    SpeedRunWord('BOLA', 'Ball'),
    SpeedRunWord('ALI', 'Name'),
    SpeedRunWord('AMIN', 'Name'),
    SpeedRunWord('IPOH', 'City'),
    SpeedRunWord('SAYA', 'I / me'),
    SpeedRunWord('KITA', 'We'),
    SpeedRunWord('BUKA', 'Open'),
    SpeedRunWord('MAAF', 'Sorry'),
    SpeedRunWord('PAGI', 'Morning'),
    SpeedRunWord('GURU', 'Teacher'),
    SpeedRunWord('AWAK', 'You'),
    SpeedRunWord('ADIK', 'Younger sibling'),
    SpeedRunWord('BAS', 'Bus'),
    SpeedRunWord('SAAT', 'Second'),
    SpeedRunWord('RUMAH', 'House'),
    SpeedRunWord('MAKAN', 'Eat'),
    SpeedRunWord('MINUM', 'Drink'),
    SpeedRunWord('MALAM', 'Night'),
    SpeedRunWord('SIANG', 'Daytime'),
    SpeedRunWord('KAWAN', 'Friend'),
    SpeedRunWord('PASAR', 'Market'),
    SpeedRunWord('PANAS', 'Hot'),
    SpeedRunWord('KEDAH', 'State'),
    SpeedRunWord('SABAH', 'State'),
    SpeedRunWord('PERAK', 'State'),
    SpeedRunWord('KASIH', 'Love'),
    SpeedRunWord('TOLONG', 'Help'),
    SpeedRunWord('KERETA', 'Car'),
    SpeedRunWord('NURUL', 'Name'),
    SpeedRunWord('FARHAN', 'Name'),
    SpeedRunWord('BAHASA', 'Language'),
    SpeedRunWord('KUCING', 'Cat'),
    SpeedRunWord('TIDUR', 'Sleep'),
    SpeedRunWord('SEKOLAH', 'School'),
    SpeedRunWord('KELUARGA', 'Family'),
    SpeedRunWord('MELAKA', 'State'),
    SpeedRunWord('PENANG', 'State'),
    SpeedRunWord('TERIMA', 'Receive'),
    SpeedRunWord('SELAMAT', 'Safe / greetings'),
    SpeedRunWord('MALAYSIA', 'Country'),
    SpeedRunWord('ISYARAT', 'Sign'),
    SpeedRunWord('KUANTAN', 'City'),
    SpeedRunWord('AISYAH', 'Name'),
    SpeedRunWord('HAFIZ', 'Name'),
    SpeedRunWord('JOHOR', 'State'),
    SpeedRunWord('ZAKI', 'Name'),
    SpeedRunWord('HUJAN', 'Rain'),
    SpeedRunWord('SEJUK', 'Cold'),
    SpeedRunWord('PUTRAJAYA', 'City'),
    SpeedRunWord('KELANTAN', 'State'),
    SpeedRunWord('SARAWAK', 'State'),
    SpeedRunWord('TERENGGANU', 'State'),
    SpeedRunWord('PERPUSTAKAAN', 'Library'),
  ];
}
