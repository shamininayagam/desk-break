import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Provides hands-free spoken and haptic cues during pose-guided workouts.
class AudioCueService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool isMuted = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.52);
      await _tts.setPitch(1.0);
      _initialized = true;
    } catch (e) {
      debugPrint('AudioCueService init skipped: $e');
    }
  }

  Future<void> onRepCounted(int count) async {
    await HapticFeedback.lightImpact();
    await _speak('$count');
  }

  Future<void> onShallowWarning(String message) async {
    await HapticFeedback.mediumImpact();
    await _speak(message);
  }

  Future<void> onStepCompleted() async {
    await HapticFeedback.heavyImpact();
    await _speak('Step complete');
  }

  Future<void> _speak(String text) async {
    if (isMuted || !_initialized) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // Ignore TTS errors on unsupported test/headless environments.
    }
  }

  Future<void> dispose() async {
    if (!_initialized) return;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
