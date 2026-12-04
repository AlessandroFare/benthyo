import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The seven moments of the /sound library. One world, "keys", ships all seven.
enum SoundMoment { tap, toggle, send, success, error, notify, open }

/// One world for the whole app: a soft felt upright. Benthyo is a logbook —
/// few, deliberate actions — so the sound is warm and calm rather than playful.
/// To change the world, drop `assets/sounds/<world>/` in and edit [_world].
const _world = 'keys';
const _takes = 4;
const _volume = 0.6;

/// UI sound and haptics. [play] does both in one call; [setEnabled] — the
/// Settings switch — silences the audio only, since haptics follow the OS.
class AppSound {
  AppSound._();

  static final AppSound instance = AppSound._();

  static const _prefKey = 'sound_enabled';

  bool _enabled = true;
  bool _initialized = false;
  bool _audioReady = false;
  final _players = <SoundMoment, AudioPlayer>{};
  final _lastTake = <SoundMoment, int>{};
  final _random = Random();

  bool get enabled => _enabled;

  /// Reads the saved preference. The audio session and the players are set up
  /// on the first sound: a cold start used to fetch seven audio files before
  /// the first frame, which on the web is most of the boot traffic after the
  /// engine.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_prefKey) ?? true;
    _initialized = true;
  }

  /// Test-only hook: records the moment a call would play. Audio and haptics
  /// cannot be observed in a widget test, so tests assert this instead.
  @visibleForTesting
  static void Function(SoundMoment moment)? debugOnPlay;

  /// Plays the sound for [moment] and its matching haptic. Safe to call before
  /// [init] (it does nothing) and synchronous, so taps stay on time.
  static void play(SoundMoment moment) {
    debugOnPlay?.call(moment);
    instance._play(moment);
  }

  static Future<void> setEnabled(bool value) => instance._setEnabled(value);

  void _play(SoundMoment moment) {
    _haptic(moment);
    if (!_enabled || !_initialized) return;
    unawaited(_playAsync(moment));
  }

  /// Builds the player on first use. The one-off audio session call is retried
  /// only once: a blocked session must not silence every later tap.
  Future<void> _playAsync(SoundMoment moment) async {
    if (!_audioReady) {
      _audioReady = true;
      try {
        // Ambient: mixes with the diver's music and obeys the Ring/Silent switch.
        await AudioPlayer.global.setAudioContext(
          AudioContext(
            iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          ),
        );
      } catch (_) {
        // A blocked audio session must not stop the haptic or the tap.
      }
    }
    try {
      final player = _players[moment] ??= _makePlayer();
      await player.play(AssetSource(_path(moment, _nextTake(moment))));
    } catch (_) {
      // A missing or blocked asset stays silent.
    }
  }

  Future<void> _setEnabled(bool value) async {
    _enabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, value);
  }

  AudioPlayer _makePlayer() {
    final player = AudioPlayer();
    unawaited(player.setReleaseMode(ReleaseMode.stop).catchError((Object _) {}));
    unawaited(player.setVolume(_volume).catchError((Object _) {}));
    // SoundPool on Android: no decode gap on rapid taps. Web and iOS ignore it.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(player.setPlayerMode(PlayerMode.lowLatency).catchError((Object _) {}));
    }
    return player;
  }

  String _path(SoundMoment moment, int take) =>
      'sounds/$_world/${moment.name}-${take + 1}.m4a';

  /// A random take, never the same one twice in a row.
  int _nextTake(SoundMoment moment) {
    final last = _lastTake[moment];
    var take = _random.nextInt(_takes);
    if (_takes > 1 && take == last) take = (take + 1) % _takes;
    _lastTake[moment] = take;
    return take;
  }

  void _haptic(SoundMoment moment) {
    // Haptics stop when the OS asks for reduced motion; the sound does not.
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      return;
    }
    unawaited(
      switch (moment) {
        SoundMoment.tap || SoundMoment.notify => HapticFeedback.lightImpact(),
        SoundMoment.toggle || SoundMoment.open =>
          HapticFeedback.selectionClick(),
        SoundMoment.send || SoundMoment.success => HapticFeedback.mediumImpact(),
        SoundMoment.error => HapticFeedback.heavyImpact(),
      },
    );
  }
}

/// The Sounds switch in Settings: mirrors [AppSound.enabled] and writes through.
class SoundEnabledNotifier extends StateNotifier<bool> {
  SoundEnabledNotifier() : super(AppSound.instance.enabled);

  Future<void> set(bool value) async {
    state = value;
    await AppSound.setEnabled(value);
  }
}

final soundEnabledProvider =
    StateNotifierProvider<SoundEnabledNotifier, bool>(
  (ref) => SoundEnabledNotifier(),
);
