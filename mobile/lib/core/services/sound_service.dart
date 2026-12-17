import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sound cues bundled offline in `assets/sounds/`.
enum IronSound {
  intro('sounds/intro.wav', 0.67),
  tick('sounds/tick.wav', 0.32),
  tap('sounds/tap.wav', 0.42),
  success('sounds/success.wav', 0.53),
  timerDone('sounds/timer_done.wav', 0.82),
  message('sounds/message.wav', 0.51),
  send('sounds/send.wav', 0.48),
  key('sounds/key.wav', 0.22),
  login('sounds/login.wav', 0.55),
  setDone('sounds/set.wav', 0.62),
  countdown('sounds/countdown.wav', 0.52),
  workout('sounds/workout.wav', 0.68),
  record('sounds/record.wav', 0.72);

  const IronSound(this.assetPath, this.defaultVolume);

  /// Relative path under `assets/` (used by [AssetSource]).
  final String assetPath;

  /// Balanced default playback volume in `[0.0, 1.0]`.
  final double defaultVolume;
}

/// Centralized offline sound effects service for IRON COACH.
///
/// Uses bundled WAV assets via `audioplayers`, supports a persisted user toggle,
/// throttles high-frequency ruler ticks, and catches browser autoplay or
/// unsupported-platform errors silently so UI flows are never interrupted.
class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  /// Standalone preference key synced alongside `AppSettings`.
  static const String prefKey = 'iron_coach_sound_effects_enabled_v1';

  static const int _tickPoolSize = 3;
  static const Duration _minTickInterval = Duration(milliseconds: 28);

  bool _enabled = true;
  bool typingEnabled = true;
  final _keyClock = Stopwatch();
  static final _context = AudioContext(
    android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );
  bool _disposed = false;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _tickPoolIndex = 0;

  final List<AudioPlayer> _tickPool = <AudioPlayer>[];
  final Map<IronSound, AudioPlayer> _players = <IronSound, AudioPlayer>{};

  bool get isEnabled => _enabled;

  /// Hydrates initial enabled state from [SharedPreferences] if stored.
  void initFromPrefs(SharedPreferences prefs) {
    final stored = prefs.getBool(prefKey);
    if (stored != null) {
      _enabled = stored;
    }
  }

  /// Synchronously updates the in-memory enabled flag without side effects.
  void syncEnabled(bool enabled, {required bool typing}) {
    typingEnabled = typing;
    _enabled = enabled;
  }

  /// Updates the active sound toggle and optionally persists to [prefs].
  Future<void> setEnabled(bool enabled, {SharedPreferences? prefs}) async {
    _enabled = enabled;
    if (prefs != null) {
      try {
        await prefs.setBool(prefKey, enabled);
      } catch (_) {
        // Ignore storage errors; AppSettings repository also persists it.
      }
    }
    if (!enabled) {
      unawaited(stopAll());
    }
  }

  /// Plays a crisp subtle mechanical tick when the ruler crosses a step unit.
  void playTick() {
    if (!_enabled || _disposed) return;
    final now = DateTime.now();
    if (now.difference(_lastTickAt) < _minTickInterval) {
      return;
    }
    _lastTickAt = now;
    unawaited(_playTickInternal());
  }

  /// Plays a soft UI click for buttons, unit toggles, and tab switches.
  void playTap() => play(IronSound.tap);

  /// Plays a soft confirmation for saves such as meals and goals.
  void playSuccess() => play(IronSound.success);

  /// Plays a clear gym alert tone when the rest timer finishes.
  void playTimerDone() => play(IronSound.timerDone);

  bool _canPlay(IronSound sound) =>
      _enabled && !_disposed && (sound != IronSound.key || typingEnabled);

  /// Plays [sound] asynchronously without throwing on web autoplay blocks.
  void play(IronSound sound) {
    if (!_canPlay(sound)) return;
    if (sound == IronSound.key) {
      if (_keyClock.isRunning && _keyClock.elapsedMilliseconds < 45) return;
      _keyClock
        ..reset()
        ..start();
    }
    if (sound == IronSound.tick) {
      playTick();
      return;
    }
    unawaited(_playSingleInternal(sound));
  }

  Future<void> _playTickInternal() async {
    try {
      final player = await _acquireTickPlayer();
      if (player == null || !_enabled || _disposed) return;
      await player.stop();
      await player.play(
        AssetSource(IronSound.tick.assetPath),
        volume: IronSound.tick.defaultVolume,
      );
    } catch (_) {
      // Gracefully ignore Chrome Web autoplay NotAllowedError or test stubs.
    }
  }

  Future<void> _playSingleInternal(IronSound sound) async {
    try {
      final deadline = sound == IronSound.intro ? (Stopwatch()..start()) : null;
      final player = await _acquirePlayer(sound);
      if (player == null || !_canPlay(sound)) return;
      await player.stop();
      if (!_canPlay(sound)) return;
      if (deadline != null) {
        await player.setSource(AssetSource(sound.assetPath));
        if (!_canPlay(sound) || deadline.elapsedMilliseconds > 350) return;
        await player.setVolume(sound.defaultVolume);
        await player.seek(deadline.elapsed);
        if (_canPlay(sound)) await player.resume();
        return;
      }
      await player.play(
        AssetSource(sound.assetPath),
        volume: sound.defaultVolume,
      );
    } catch (_) {
      // Gracefully ignore Chrome Web autoplay NotAllowedError or test stubs.
    }
  }

  Future<AudioPlayer?> _acquireTickPlayer() async {
    if (_disposed) return null;
    try {
      if (_tickPool.length < _tickPoolSize) {
        final player = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setAudioContext(_context);
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          await player.setPlayerMode(PlayerMode.lowLatency);
        }
        _tickPool.add(player);
        return player;
      }
      final player = _tickPool[_tickPoolIndex % _tickPool.length];
      _tickPoolIndex = (_tickPoolIndex + 1) % _tickPool.length;
      return player;
    } catch (_) {
      return null;
    }
  }

  Future<AudioPlayer?> _acquirePlayer(IronSound sound) async {
    if (_disposed) return null;
    final existing = _players[sound];
    if (existing != null) return existing;
    try {
      final player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setAudioContext(_context);
      if (sound == IronSound.key &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        await player.setPlayerMode(PlayerMode.lowLatency);
      }
      _players[sound] = player;
      return player;
    } catch (_) {
      return null;
    }
  }

  /// Stops any currently playing sound cues safely.
  Future<void> stopAll() async {
    for (final player in _tickPool) {
      try {
        await player.stop();
      } catch (_) {}
    }
    for (final player in _players.values) {
      try {
        await player.stop();
      } catch (_) {}
    }
  }

  /// Releases audio player resources.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final player in _tickPool) {
      try {
        await player.dispose();
      } catch (_) {}
    }
    _tickPool.clear();
    for (final player in _players.values) {
      try {
        await player.dispose();
      } catch (_) {}
    }
    _players.clear();
  }
}

final soundServiceProvider = Provider<SoundService>((ref) {
  return SoundService.instance;
});
