import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';

enum Sound { correct, wrong, complete, badge }

/// Short sound effects (with a matching haptic), muted by the
/// "Sound effects" setting.
class Sfx {
  Sfx._();

  static final _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  /// When [play] last ran, so a tap that already made its own sound (a right
  /// or wrong answer) doesn't also click.
  static DateTime _lastPlayed = DateTime(0);

  // Low-latency pools for the tap sounds, made on first use.
  static Future<AudioPool>? _tapPool;
  static Future<AudioPool>? _tickPool;

  static Future<AudioPool> _pool(String file) => AudioPool.create(
    source: AssetSource('sounds/$file'),
    maxPlayers: 3,
    playerMode: PlayerMode.lowLatency,
    audioContext: AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
  );

  /// Every click played, true for a "tick" (for tests).
  @visibleForTesting
  static final debugTaps = <bool>[];

  /// The click for tapping something: a "pop" for cards and buttons, a
  /// lighter "tick" for [small] things. Waits until the tap has been handled
  /// and stays quiet if that played a sound of its own.
  static void tap({bool small = false}) {
    if (!AppSettings.instance.soundEffects) return;
    final at = DateTime.now();
    scheduleMicrotask(() async {
      if (!_lastPlayed.isBefore(at)) return;
      debugTaps.add(small);
      HapticFeedback.selectionClick();
      try {
        final pool = await (small ? (_tickPool ??= _pool('tick.wav')) : (_tapPool ??= _pool('tap.wav')));
        await pool.start(volume: small ? 0.6 : 0.8);
      } catch (_) {
        // A missing sound should never break the app.
      }
    });
  }

  static Future<void> play(Sound sound) async {
    _lastPlayed = DateTime.now();
    switch (sound) {
      case Sound.wrong:
        HapticFeedback.mediumImpact();
      case Sound.correct || Sound.complete || Sound.badge:
        HapticFeedback.lightImpact();
    }
    if (!AppSettings.instance.soundEffects) return;
    try {
      await _player.stop();
      // Mix with speech/music instead of stealing audio focus from them.
      await _player.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      await _player.play(AssetSource('sounds/${sound.name}.wav'), volume: 0.7);
    } catch (_) {
      // A missing sound should never break the app.
    }
  }
}
