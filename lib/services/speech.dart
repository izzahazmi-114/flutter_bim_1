import 'package:flutter_tts/flutter_tts.dart';

import 'app_settings.dart';
import 'music.dart';

/// Text-to-speech in Malay (falls back to the device default voice if no
/// Malay voice is installed).
class Speech {
  Speech._();

  static final Speech instance = Speech._();

  final _tts = FlutterTts();
  bool _ready = false;

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    if (!_ready) {
      if (await _tts.isLanguageAvailable('ms-MY') == true) {
        await _tts.setLanguage('ms-MY');
      }
      // The theme song dips while a word is spoken.
      _tts.setStartHandler(() => Music.instance.duck(true));
      _tts.setCompletionHandler(() => Music.instance.duck(false));
      _tts.setCancelHandler(() => Music.instance.duck(false));
      _tts.setErrorHandler((_) => Music.instance.duck(false));
      _ready = true;
    }
    await _tts.setSpeechRate(AppSettings.instance.speechRate);
    await _tts.stop();
    await _tts.speak(text);
  }
}
