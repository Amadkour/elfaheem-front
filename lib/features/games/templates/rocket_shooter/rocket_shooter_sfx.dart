// lib/features/games/templates/rocket_shooter/rocket_shooter_sfx.dart — the shooter's own sounds (Hubs U1).
//
//   ShooterSfx      what the guns and the power-ups sound like; each is one of the games' own synthesized files
//                   (tool/gen_game_sounds.py) that no other game plays
//   ShooterSounds   plays them on a small fixed pool of voices (two for the shots, so a fast gun never cuts itself
//                   off; one each for the rest), made on first use and released with the view
//
// The rules are GameFeedback's (shell/game_sounds.dart), read from it and never copied into a second switch: the
// device's mute, the `games.sounds` kill switch, a live room that owns the sound, a `silent` preview. Under a test
// binding there is no audio plugin, so no voice is made unless the test passes its own [ShooterSounds.voices]. Every
// failure is swallowed: a sound never fails a round. Part of the deferred half (only the view imports it).
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';

enum ShooterSfx {
  /// A volley of the twin or the triple gun (gun 1 keeps the games' `tap`).
  shot('lane', voices: 2),

  /// A bubble comes in.
  power('chime'),

  /// The shield is taken.
  shield('coin'),

  /// Slow time starts.
  slow('whoosh'),

  /// The shield takes a hit and goes.
  saved('pop'),

  /// A new gun.
  gunUp('level_up');

  const ShooterSfx(this.file, {this.voices = 1});
  final String file;
  final int voices;

  /// Under the `assets/` prefix the audio package adds.
  String get asset => 'sounds/games/$file.mp3';
}

/// One voice of the pool: starts its sound again from the beginning.
abstract class ShooterVoice {
  Future<void> play();
  Future<void> dispose();
}

class _PlayerVoice implements ShooterVoice {
  _PlayerVoice(this.asset);
  final String asset;
  Future<AudioPlayer>? _player;

  Future<AudioPlayer> _make() async {
    final p = AudioPlayer();
    if (!kIsWeb) {
      // the same session as the games' other effects: it mixes with music and follows the silent switch
      await p.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
      await p.setPlayerMode(PlayerMode.lowLatency);
    }
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setSource(AssetSource(asset));
    return p;
  }

  @override
  Future<void> play() async {
    final p = await (_player ??= _make());
    await p.stop();
    await p.resume();
  }

  @override
  Future<void> dispose() async {
    final f = _player;
    _player = null;
    if (f != null) await (await f).dispose();
  }
}

class ShooterSounds {
  ShooterSounds({ShooterVoice? Function(ShooterSfx sound)? voices}) : _make = voices ?? _real;

  final ShooterVoice? Function(ShooterSfx sound) _make;
  final Map<ShooterSfx, List<ShooterVoice>> _pool = {};
  final Map<ShooterSfx, int> _next = {};
  bool _disposed = false;

  static ShooterVoice? _real(ShooterSfx s) => WidgetsBinding.instance is WidgetsFlutterBinding ? _PlayerVoice(s.asset) : null;

  /// True when a sound may be heard now (GameFeedback's rules).
  static bool allowed({bool silent = false}) {
    final f = GameFeedback.instance;
    if (silent || f.muted.value || gameSoundsOff()) return false;
    try {
      return !f.mediaBusy();
    } catch (_) {
      return true;
    }
  }

  void play(ShooterSfx sound, {bool silent = false}) {
    if (_disposed || !allowed(silent: silent)) return;
    try {
      final voices = _pool[sound] ??= [
        for (var i = 0; i < sound.voices; i++) ?_make(sound),
      ];
      if (voices.isEmpty) return;
      final k = (_next[sound] ?? 0) % voices.length;
      _next[sound] = k + 1;
      voices[k].play().catchError((Object _) {});
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    for (final voices in _pool.values) {
      for (final v in voices) {
        try {
          v.dispose().catchError((Object _) {});
        } catch (_) {}
      }
    }
    _pool.clear();
  }
}
