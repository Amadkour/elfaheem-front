// The exam hall's sound rule during a sitting (D-2491): turns the microphone's levels into the `speech` events the
// engine counts. The app only REPORTS a sustained sound; the engine counts it against `audio.max` and locks (only the
// server locks). Pure: no microphone, no clock of its own (every decision reads the samples' `at`), so tests script
// a stream of levels.
//
// Thresholds (stated in D-2491):
//   - "loud": at least [kSoundLoudDb] (-35 dBFS, with echo cancel / noise suppress / auto gain OFF) AND at least
//     [kSoundAboveFloorDb] (15 dB) over the room's own quiet level, which follows the quiet samples slowly — a fan or a
//     street outside raises the floor instead of firing. Normal speech at a laptop is -30 … -15 dBFS, a quiet room
//     -60 … -45.
//   - "sustained": the room loud in at least 70 % of the samples over `audio.sustain_seconds` (3 s in the strict hall),
//     pauses between words included; a gap of more than 1 s with no loud sample ends the run. A cough, a sneeze, a
//     dropped pen or a door are under 1.5 s and never fire.
//   - after one event, nothing until the room has been quiet for 2 s (one long talk is one event, not one per 3 s).
// The event: `speech {seconds, level_db}` with the run's real length (>= the rule's seconds) and its mean loud level.
library;

import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// The lowest level that may count as loud (dBFS).
const double kSoundLoudDb = -35;

/// How far over the room's quiet floor a level must be to count as loud (dB).
const double kSoundAboveFloorDb = 15;

class SoundWatch {
  SoundWatch({
    required this.seconds,
    this.loudDb = kSoundLoudDb,
    this.aboveFloorDb = kSoundAboveFloorDb,
    this.share = 0.7,
    this.maxGap = const Duration(seconds: 1),
    this.quietFor = const Duration(seconds: 2),
    double floorDb = -55,
  }) : _floor = floorDb;

  factory SoundWatch.of(ProctorAudio audio) => SoundWatch(seconds: audio.sustainSeconds <= 0 ? 3 : audio.sustainSeconds.toDouble());

  /// How long the sound must last.
  final double seconds;
  final double loudDb;
  final double aboveFloorDb;
  final double share;
  final Duration maxGap;
  final Duration quietFor;

  double _floor;
  final List<({DateTime at, bool loud, double db})> _window = [];
  DateTime? _since;
  DateTime? _lastLoud;
  bool _fired = false;
  DateTime? _quietSince;

  /// The room's quiet level as the watch follows it.
  double get floorDb => _floor;

  /// One event was sent and the room has not been quiet for [quietFor] since.
  bool get silent => _fired;

  bool isLoud(double db) => db >= loudDb && db >= _floor + aboveFloorDb;

  /// One level ([db], dBFS) at [at] → the `speech` event's meta to send, or null.
  Map<String, dynamic>? add(double db, DateTime at) {
    final loud = isLoud(db);
    if (!loud) _floor += 0.05 * (db.clamp(-90.0, 0.0) - _floor); // the quiet room, followed slowly
    if (_fired) {
      if (loud) {
        _quietSince = null;
      } else {
        _quietSince ??= at;
        if (at.difference(_quietSince!) >= quietFor) _reset();
      }
      return null;
    }
    if (loud) _lastLoud = at;
    if (_since == null) {
      if (!loud) return null;
      _since = at;
    }
    if (!loud && _lastLoud != null && at.difference(_lastLoud!) > maxGap) {
      _reset();
      return null;
    }
    _window.add((at: at, loud: loud, db: db));
    final span = Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());
    _window.removeWhere((m) => m.at.isBefore(at.subtract(span)));
    if (at.difference(_since!) < span || _window.isEmpty) return null;
    final louds = _window.where((m) => m.loud).toList();
    if (louds.length / _window.length < share) return null;
    _fired = true;
    _quietSince = null;
    final mean = louds.map((m) => m.db).reduce((a, b) => a + b) / louds.length;
    final ran = at.difference(_since!).inMilliseconds / 1000;
    return {'seconds': (ran * 10).roundToDouble() / 10, 'level_db': (mean * 10).roundToDouble() / 10};
  }

  void _reset() {
    _fired = false;
    _quietSince = null;
    _since = null;
    _lastLoud = null;
    _window.clear();
  }
}
