import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/sign.dart';
import '../models/sign_mode.dart';

/// Loads the dictionary from assets. Later this can be swapped for Supabase
/// without changing the screens.
class SignRepository {
  SignRepository._();

  static final SignRepository instance = SignRepository._();

  List<Sign>? _signs;

  Future<List<Sign>> all() async {
    if (_signs != null) return _signs!;
    final raw = await rootBundle.loadString('assets/signs/signs.json');
    final list = jsonDecode(raw) as List<dynamic>;
    return _signs = list.map((e) => Sign.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Sign?> find(SignMode mode, String label) => byKey('${mode.name}:$label');

  Future<Sign?> byKey(String key) async {
    for (final s in await all()) {
      if (s.key == key) return s;
    }
    return null;
  }

  Future<List<Sign>> byMode(SignMode mode) async => (await all()).where((s) => s.mode == mode).toList();
}
