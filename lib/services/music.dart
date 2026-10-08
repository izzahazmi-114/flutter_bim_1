import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

import 'app_settings.dart';

/// The theme song (assets/sounds/theme.wav, made by tool/make_theme_song.py),
/// looping quietly under everything while the app is open. Follows the
/// "Theme song" setting and its volume, stops in the background, and dips
/// while a word is spoken.
class Music with WidgetsBindingObserver {
  Music._();

  static final Music instance = Music._();

  /// Made once, on first play (a second call waits for the same one).
  Future<AudioPlayer>? _player;
  bool _foreground = true;
  bool _ducked = false;

  void init() {
    WidgetsBinding.instance.addObserver(this);
    AppSettings.instance.addListener(_update);
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _update();
  }

  /// Quieter while text-to-speech talks, so the word is easy to hear.
  void duck(bool on) {
    if (_ducked == on) return;
    _ducked = on;
    _update();
  }

  double get _volume => AppSettings.instance.musicVolume * (_ducked ? 0.3 : 1);

  Future<void> _update() async {
    final play = AppSettings.instance.music && _foreground;
    try {
      if (!play) {
        await (await _player)?.pause();
        return;
      }
      final player = await (_player ??= _create());
      await player.setVolume(_volume);
      if (player.state != PlayerState.playing) await player.resume();
    } catch (e) {
      // Music is a nice-to-have; never let it break the app.
      debugPrint('Music: $e');
    }
  }

  Future<AudioPlayer> _create() async {
    final player = AudioPlayer();
    // Its own audio context: mixes with the sound effects and speech rather
    // than stopping them.
    await player.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    await player.setReleaseMode(ReleaseMode.loop);
    await player.setSource(AssetSource('sounds/theme.wav'));
    return player;
  }
}
