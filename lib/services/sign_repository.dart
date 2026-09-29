import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// Loads the dictionary from Supabase, falling back to the last downloaded
/// copy and then to the bundled assets/signs/signs.json when offline.
class SignRepository {
  SignRepository._();

  static final SignRepository instance = SignRepository._();

  static const _cacheKey = 'signs_cache';

  Future<List<Sign>>? _signs;

  Future<List<Sign>> all() => _signs ??= _load();

  /// Drop the in-memory list so the next [all] downloads again
  /// (e.g. after an admin edits content).
  void refresh() => _signs = null;

  Future<Sign?> find(SignMode mode, String label) => byKey('${mode.name}:$label');

  Future<Sign?> byKey(String key) async {
    for (final s in await all()) {
      if (s.key == key) return s;
    }
    return null;
  }

  Future<List<Sign>> byMode(SignMode mode) async => (await all()).where((s) => s.mode == mode).toList();

  Future<List<Sign>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final signs = await _download();
      await prefs.setString(_cacheKey, jsonEncode([for (final s in signs) s.toJson()]));
      return signs;
    } catch (e) {
      debugPrint('SignRepository: download failed, using offline copy ($e)');
    }
    final cached = prefs.getString(_cacheKey);
    if (cached != null) return _parseJson(cached);
    return _parseJson(await rootBundle.loadString('assets/signs/signs.json'));
  }

  Future<List<Sign>> _download() async {
    // RLS only returns published signs to the app.
    final rows = await Supabase.instance.client
        .from('signs')
        .select()
        .eq('published', true)
        .order('sort_order', ascending: true)
        .timeout(const Duration(seconds: 8));
    final modes = {for (final m in SignMode.values) m.name};
    final signs = [
      for (final row in rows)
        // Skip categories this app version has no model/screens for.
        if (modes.contains(row['category'])) Sign.fromRow(row),
    ];
    if (signs.isEmpty) throw StateError('no signs returned');
    return _sorted(signs);
  }

  List<Sign> _parseJson(String raw) =>
      _sorted([for (final e in jsonDecode(raw) as List<dynamic>) Sign.fromJson(e as Map<String, dynamic>)]);

  // Group by category in SignMode order; stable sort keeps the order within one.
  List<Sign> _sorted(List<Sign> signs) {
    mergeSort(signs, compare: (a, b) => a.mode.index - b.mode.index);
    return signs;
  }
}
