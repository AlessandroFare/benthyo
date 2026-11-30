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
  final _players = <SoundMoment, AudioPlayer>{};
  final _lastTake = <SoundMoment, int>{};
  final _random = Random();

  bool get enabled => _enabled;

  /// Reads the saved preference and warms one player per moment, so the first
  /// tap is not late. Called once from main() with the binding ready.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_prefKey) ?? true;

    // Ambient: mixes with the diver's music and obeys the Ring/Silent switch.
    await AudioPlayer.global.setAudioContext(
      AudioContext(iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient)),
    );

    for (final moment in SoundMoment.values) {
      final player = _makePlayer();
      _players[moment] = player;
      // Warm the first take in the background; the rest load on first use.
      unawaited(
        player.setSource(AssetSource(_path(moment, 0))).catchError((Object _) {}),
      );
    }
  }

  /// Test-only hook: records the moment a call would play. Audio and haptics
  /// cannot be observed in a widget test, so tests assert this instead.
  @visibleForTesting
  static void Function(SoundMoment moment)? debugOnPlay;

  /// Plays the sound for [moment] and its matching haptic. Safe to call before
  /// [init] (it just does nothing) and synchronous, so taps stay on time.
  static void play(SoundMoment moment) {
    debugOnPlay?.call(moment);
    instance._play(moment);
  }

  static Future<void> setEnabled(bool value) => instance._setEnabled(value);

  void _play(SoundMoment moment) {
    _haptic(moment);
    if (!_enabled) return;
    final player = _players[moment];
    if (player == null) return; // not initialised (hot restart, tests)
    unawaited(
      player
          .play(AssetSource(_path(moment, _nextTake(moment))))
          .catchError((Object _) {}),
    );
  }

  Future<void> _setEnabled(bool value) async {
    _enabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, value);
  }

  AudioPlayer _makePlayer() {
    final player = AudioPlayer();
    player.setReleaseMode(ReleaseMode.stop);
    player.setVolume(_volume);
    // SoundPool on Android: no decode gap on rapid taps. Web and iOS ignore it.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      player.setPlayerMode(PlayerMode.lowLatency);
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
