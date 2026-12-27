import 'package:flutter/services.dart';

/// Lightweight audio manager backed by native Android SoundPool + TextToSpeech.
/// Safely no-ops in widget tests and non-Android environments.
class SoundManager {
  static const MethodChannel _channel = MethodChannel('com.taskclash/audio');

  static bool sfxEnabled = true;
  static bool voiceEnabled = true;
  static DateTime _lastVoiceAt = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> playSfx(String name, {double volume = 0.85}) async {
    if (!sfxEnabled) return;
    try {
      await _channel.invokeMethod('playSfx', {'name': name, 'volume': volume});
    } on MissingPluginException {
      // Safe no-op during tests / desktop
    } catch (_) {}
  }

  static Future<void> speak(
    String text, {
    double pitch = 1.0,
    double rate = 1.08,
    bool force = false,
  }) async {
    if (!voiceEnabled || text.trim().isEmpty) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastVoiceAt).inMilliseconds < 1400) {
      return;
    }
    _lastVoiceAt = now;
    try {
      await _channel.invokeMethod('speak', {
        'text': text,
        'pitch': pitch,
        'rate': rate,
      });
    } on MissingPluginException {
      // Safe no-op during tests / desktop
    } catch (_) {}
  }

  static Future<void> stopVoice() async {
    try {
      await _channel.invokeMethod('stopVoice');
    } catch (_) {}
  }
}
