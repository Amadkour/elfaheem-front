// lib/features/games/templates/rocket_shooter/rocket_shooter_sfx.dart — the shooter's own sounds (Hubs U1).
//
//   ShooterSfx      what the guns and the power-ups sound like; each is one of the games' own synthesized files
//                   (tool/gen_game_sounds.py) that no other game plays
//   ShooterSounds   plays them on a small fixed pool of voices (two for the shots, so a fast gun never cuts itself
//                   off; one each for the rest), made on first use and released with the view
//
// The rules are GameFeedback's (shell/game_sounds.dart `soundAllowed`: the effects switch, the kill switch, a live room, a
// `silent` preview), and so are the voices (`gameEffectVoice`; none under a test binding unless the test passes its own
// [ShooterSounds.voices]). Every failure is swallowed: a sound never fails a round. Part of the deferred half (only the
// view imports it).
library;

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

class ShooterSounds {
  ShooterSounds({GameVoice? Function(ShooterSfx sound)? voices}) : _make = voices ?? _real;

  final GameVoice? Function(ShooterSfx sound) _make;
  final Map<ShooterSfx, List<GameVoice>> _pool = {};
  final Map<ShooterSfx, int> _next = {};
  bool _disposed = false;

  static GameVoice? _real(ShooterSfx s) => gameEffectVoice(s.asset);

  void play(ShooterSfx sound, {bool silent = false}) {
    if (_disposed || !GameFeedback.instance.soundAllowed(silent: silent)) return;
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
