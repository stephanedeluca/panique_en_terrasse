import 'package:flutter/services.dart';
import 'prefs_service.dart';

class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const MethodChannel _channel = MethodChannel('garcon_panique_terrasse/audio');

  bool get muted => PrefsService.instance.muted;

  DateTime _lastWindTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastChatterTime = DateTime.fromMillisecondsSinceEpoch(0);

  double _sfxScale(double baseVolume) => muted ? baseVolume * 0.45 : baseVolume;

  int _currentLevelIndex = 1;

  Future<void> startBgm({int? levelIndex}) async {
    if (levelIndex != null) _currentLevelIndex = levelIndex;
    if (muted) return;
    final trackIdx = ((_currentLevelIndex - 1) % 3) + 1;
    final track = 'assets/audio/bistro_lvl$trackIdx.wav';
    try {
      await _channel.invokeMethod('playBgm', {
        'asset': track,
        'volume': 0.40,
      });
    } catch (_) {}
  }

  Future<void> pauseBgm() async {
    try {
      await _channel.invokeMethod('pauseBgm');
    } catch (_) {}
  }

  Future<void> toggleMute() async {
    await PrefsService.instance.setMuted(!muted);
    if (muted) {
      await pauseBgm();
    } else {
      await startBgm();
    }
  }

  Future<void> playJump() => _playSfx('assets/audio/jump.wav', _sfxScale(0.18));

  Future<void> playFootstep() => _playSfx('assets/audio/footstep.wav', _sfxScale(0.10));

  Future<void> playWindGust() async {
    final now = DateTime.now();
    if (now.difference(_lastWindTime).inMilliseconds < 1400) return;
    _lastWindTime = now;
    await _playSfx('assets/audio/wind.wav', _sfxScale(0.24));
  }

  Future<void> playChatter(double proximity) async {
    final now = DateTime.now();
    if (now.difference(_lastChatterTime).inMilliseconds < 1450) return;
    _lastChatterTime = now;
    // Faible au loin (0.06) -> moyen au passage (0.24) -> faible en s'éloignant
    final vol = (0.06 + proximity.clamp(0.0, 1.0) * 0.18);
    await _playSfx('assets/audio/chatter.wav', _sfxScale(vol));
  }

  Future<void> playCupBreak() async {
    await _playSfx('assets/audio/cup_break.wav', _sfxScale(0.22));
    await _playSfx('assets/audio/grumble.wav', _sfxScale(0.18));
  }

  Future<void> playFinish(int levelIndex) async {
    await _playSfx('assets/audio/finish.wav', _sfxScale(0.24));
    // Hourra ! plus ou moins fort selon la difficulté accomplie (Niv 1 -> 0.25, Niv 2 -> 0.42, Niv 3 -> 0.62)
    final cheerVol = (0.12 + levelIndex * 0.16).clamp(0.25, 0.65);
    await _playSfx('assets/audio/cheer.wav', _sfxScale(cheerVol));
  }

  Future<void> _playSfx(String asset, double volume) async {
    try {
      await _channel.invokeMethod('playSfx', {
        'asset': asset,
        'volume': volume,
      });
    } catch (_) {}
  }
}
