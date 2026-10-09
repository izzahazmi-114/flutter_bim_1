import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

import '../models/shop_item.dart';
import 'app_settings.dart';

/// Loops the selected shop song under the app. Respects the music setting,
/// volume, app lifecycle, and speech ducking. The original theme is free.
class Music with WidgetsBindingObserver {
  Music._();

  static final Music instance = Music._();

  Future<AudioPlayer>? _player;
  Future<void> _pending = Future<void>.value();
  Timer? _previewTimer;
  String? _currentAsset;
  String? _previewSong;
  bool _previewing = false;
  bool _foreground = true;
  bool _ducked = false;

  void init() {
    WidgetsBinding.instance.addObserver(this);
    AppSettings.instance.addListener(_update);
    wornSong.addListener(_update);
    _update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _previewTimer?.cancel();
      _previewing = false;
    }
    _update();
  }

  /// Quieter while text-to-speech talks, so the word is easy to hear.
  void duck(bool on) {
    if (_ducked == on) return;
    _ducked = on;
    _update();
  }

  /// Hear eight seconds of a song in the shop, then restore the equipped one.
  /// Passing null previews the original Bimo theme.
  void preview(String? songId) {
    if (!AppSettings.instance.music || !_foreground) return;
    _previewTimer?.cancel();
    _previewSong = songId;
    _previewing = true;
    _update();
    _previewTimer = Timer(const Duration(seconds: 8), stopPreview);
  }

  void stopPreview() {
    if (!_previewing) return;
    _previewTimer?.cancel();
    _previewing = false;
    _update();
  }

  double get _volume => AppSettings.instance.musicVolume * (_ducked ? 0.3 : 1);

  String _assetFor(String? id) => switch (id) {
    'song_sunny' => 'sounds/song_sunny.wav',
    'song_calm' => 'sounds/song_calm.wav',
    'song_arcade' => 'sounds/song_arcade.wav',
    _ => 'sounds/theme.wav',
  };

  // Audio source changes are serialized so rapid previews and tab changes
  // cannot leave an older request playing over the latest selection.
  void _update() {
    _pending = _pending.then((_) => _apply()).catchError((Object error) {
      debugPrint('Music: $error');
    });
  }

  Future<void> _apply() async {
    if (!AppSettings.instance.music || !_foreground) {
      await (await _player)?.pause();
      return;
    }
    final player = await (_player ??= _create());
    final asset = _assetFor(_previewing ? _previewSong : wornSong.value);
    if (_currentAsset != asset) {
      await player.stop();
      await player.setSource(AssetSource(asset));
      _currentAsset = asset;
    }
    await player.setVolume(_volume);
    if (player.state != PlayerState.playing) await player.resume();
  }

  Future<AudioPlayer> _create() async {
    final player = AudioPlayer();
    // Mix with sound effects and speech rather than stopping them.
    await player.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    await player.setReleaseMode(ReleaseMode.loop);
    return player;
  }
}
