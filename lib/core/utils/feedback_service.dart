import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Industrial handheld audio & haptic confirmation feedback service.
/// Triggers `HapticFeedback.mediumImpact()` + crisp confirmation beep on scans,
/// with automatic graceful fallback to system sound if audio playback fails.
class FeedbackService {
  FeedbackService._();

  static final FeedbackService instance = FeedbackService._();

  AudioPlayer? _player;
  bool _soundEnabled = true;

  bool get soundEnabled => _soundEnabled;

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
  }

  AudioPlayer _getPlayer() {
    _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    return _player!;
  }

  Future<void> playScanSuccess() async {
    await HapticFeedback.mediumImpact();
    if (!_soundEnabled) return;
    await _playAsset('sounds/scan_beep.wav');
  }

  Future<void> playNewCylinder() async {
    await HapticFeedback.heavyImpact();
    if (!_soundEnabled) return;
    await _playAsset('sounds/scan_new.wav');
  }

  Future<void> playWarning() async {
    await HapticFeedback.vibrate();
    if (!_soundEnabled) return;
    await _playAsset('sounds/scan_error.wav');
  }

  Future<void> _playAsset(String assetPath) async {
    try {
      final player = _getPlayer();
      await player.stop();
      await player.play(AssetSource(assetPath), volume: 0.9);
    } catch (_) {
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {
        // Ignore on platforms/tests without platform audio channels.
      }
    }
  }

  Future<void> dispose() async {
    await _player?.dispose();
    _player = null;
  }
}
