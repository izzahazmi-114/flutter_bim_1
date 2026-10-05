import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';

enum Sound { correct, wrong, complete, badge }

/// Short sound effects (with a matching haptic), muted by the
/// "Sound effects" setting.
class Sfx {
  Sfx._();

  static final _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  static Future<void> play(Sound sound) async {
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
