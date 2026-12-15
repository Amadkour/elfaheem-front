// The exam hall's face rules (PROCTOR_PLAN C3, §2.4, §3.4): turns the probe's [FaceSample]s into the events the
// engine counts. Pure: no camera, no clock of its own (every decision reads the samples' `at`), so tests script
// a stream of samples and check the events.
//
//   - [FaceCalibration]: the neutral pose from the device check, taken off yaw / pitch (and the eyes) so a camera
//     that sits low or to the side does not read as "looking away" all the time.
//   - [FaceSmoother]: 3 samples; the face count is their median (one missed detection is not "no face"), the
//     angles and the eyes their mean.
//   - [LookAwayTracker]: a look = away in >= 80 % of the samples over `look.seconds`, then nothing until the face
//     is back for 1 s. Away = the head past the sensitivity's angles, or the eyes past its eye limit where the
//     detector gives eyes (the web); phones give no eyes -> head only.
//   - [NoFaceTracker]: no face for `no_face_seconds`, once, until a face is back for 1 s.
//   - [MultiFaceTracker]: 2+ faces for 1 s, once, until one face is back for 1 s.
//   - [FaceWatch]: all of it for one sitting; `add(sample)` answers the events to send.
library;

import 'dart:math' as math;

import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// One event for the engine: `looking_away {yaw, pitch, seconds, via}`, `no_face {seconds}`,
/// `multiple_faces {count}`, `camera_off {}`, `proctoring_unavailable {reason}` (§3.4).
class FaceEvent {
  const FaceEvent(this.kind, [this.meta = const {}]);
  final String kind;
  final Map<String, dynamic> meta;

  static const lookingAway = 'looking_away';
  static const noFace = 'no_face';
  static const multipleFaces = 'multiple_faces';
  static const cameraOff = 'camera_off';
  static const unavailable = 'proctoring_unavailable';

  /// The kinds that may carry an evidence photo (§2.5).
  static const photoKinds = {lookingAway, noFace, multipleFaces};

  @override
  String toString() => 'FaceEvent($kind, $meta)';
}

/// The limits of one sensitivity (`low` | `normal` | `high`); an unknown word reads as `normal`.
class FaceThresholds {
  const FaceThresholds({required this.yaw, required this.pitch, required this.eyes});
  final double yaw;
  final double pitch;
  final double eyes;

  static const low = FaceThresholds(yaw: 35, pitch: 28, eyes: 0.75);
  static const normal = FaceThresholds(yaw: 25, pitch: 20, eyes: 0.6);
  static const high = FaceThresholds(yaw: 18, pitch: 15, eyes: 0.5);

  static FaceThresholds of(String sensitivity) => switch (sensitivity) {
        'low' => low,
        'high' => high,
        _ => normal,
      };
}

/// The neutral pose: subtracted from every sample before the rules read it.
class FaceCalibration {
  const FaceCalibration({this.yaw = 0, this.pitch = 0, this.eyeX = 0, this.eyeY = 0});
  final double yaw;
  final double pitch;
  final double eyeX;
  final double eyeY;

  static const none = FaceCalibration();

  /// The mean pose of [samples]; null unless every sample shows exactly one face and at least [minSamples] have
  /// angles (the device check asks again).
  static FaceCalibration? fromSamples(List<FaceSample> samples, {int minSamples = 3}) {
    if (samples.isEmpty || samples.any((s) => s.faces != 1)) return null;
    final posed = [for (final s in samples) if (s.yaw != null && s.pitch != null) s];
    if (posed.length < minSamples) return null;
    double mean(Iterable<double> xs) => xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
    return FaceCalibration(
      yaw: mean(posed.map((s) => s.yaw!)),
      pitch: mean(posed.map((s) => s.pitch!)),
      eyeX: mean([for (final s in posed) if (s.eyeX != null) s.eyeX!]),
      eyeY: mean([for (final s in posed) if (s.eyeY != null) s.eyeY!]),
    );
  }

  FaceSample apply(FaceSample s) => FaceSample(
        faces: s.faces,
        at: s.at,
        yaw: s.yaw == null ? null : s.yaw! - yaw,
        pitch: s.pitch == null ? null : s.pitch! - pitch,
        roll: s.roll,
        eyeX: s.eyeX == null ? null : s.eyeX! - eyeX,
        eyeY: s.eyeY == null ? null : s.eyeY! - eyeY,
      );

  Map<String, dynamic> toJson() => {'yaw': yaw, 'pitch': pitch, 'eye_x': eyeX, 'eye_y': eyeY};

  @override
  String toString() => 'FaceCalibration(yaw: $yaw, pitch: $pitch, eyeX: $eyeX, eyeY: $eyeY)';
}

/// The last 3 samples as one: the median face count, the mean of the angles / eyes that are there.
class FaceSmoother {
  FaceSmoother({this.size = 3});
  final int size;
  final List<FaceSample> _last = [];

  FaceSample add(FaceSample s) {
    _last.add(s);
    if (_last.length > size) _last.removeAt(0);
    final counts = [for (final x in _last) x.faces]..sort();
    final faces = counts[counts.length ~/ 2];
    double? mean(double? Function(FaceSample) f) {
      final xs = [for (final x in _last) if (f(x) != null) f(x)!];
      return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
    }

    // a sample without a face says nothing about the pose: no angles when the smoothed count is 0
    return FaceSample(
      faces: faces,
      at: s.at,
      yaw: faces == 0 ? null : mean((x) => x.yaw),
      pitch: faces == 0 ? null : mean((x) => x.pitch),
      roll: faces == 0 ? null : mean((x) => x.roll),
      eyeX: faces == 0 ? null : mean((x) => x.eyeX),
      eyeY: faces == 0 ? null : mean((x) => x.eyeY),
    );
  }

  void reset() => _last.clear();
}

double _secs(Duration d) => d.inMicroseconds / Duration.microsecondsPerSecond;

double _round1(double v) => (v * 10).roundToDouble() / 10;

/// How long a condition must be gone before its tracker may fire again.
const Duration faceBackFor = Duration(seconds: 1);

class _Mark {
  const _Mark(this.at, {required this.head, required this.eyes});
  final DateTime at;
  final bool head;
  final bool eyes;
  bool get away => head || eyes;
}

/// Looking away: >= [share] of the samples over [seconds] away, then silent until the face is back for 1 s.
class LookAwayTracker {
  LookAwayTracker({required this.seconds, this.thresholds = FaceThresholds.normal, this.share = 0.8});

  factory LookAwayTracker.of(ProctorLook look) =>
      LookAwayTracker(seconds: look.seconds <= 0 ? 2.0 : look.seconds, thresholds: FaceThresholds.of(look.sensitivity));

  final double seconds;
  final FaceThresholds thresholds;
  final double share;

  final List<_Mark> _window = [];
  DateTime? _since; // the first face sample of the current run (the window must have covered [seconds])
  bool _fired = false;
  DateTime? _backSince;

  bool get silent => _fired;

  /// [s] is calibrated and smoothed. A sample without exactly-a-face pose ends the run (the no-face rule owns it).
  FaceEvent? add(FaceSample s) {
    if (s.faces < 1 || s.yaw == null || s.pitch == null) {
      _window.clear();
      _since = null;
      _backSince = null;
      return null;
    }
    final head = s.yaw!.abs() > thresholds.yaw || s.pitch!.abs() > thresholds.pitch;
    final eyes = s.eyeX != null && s.eyeY != null && math.max(s.eyeX!.abs(), s.eyeY!.abs()) > thresholds.eyes;
    final mark = _Mark(s.at, head: head, eyes: eyes);

    if (_fired) {
      if (mark.away) {
        _backSince = null;
      } else {
        _backSince ??= s.at;
        if (s.at.difference(_backSince!) >= faceBackFor) {
          _fired = false;
          _backSince = null;
          _window.clear();
          _since = s.at;
          _window.add(mark);
        }
      }
      return null;
    }

    _since ??= s.at;
    _window.add(mark);
    final span = Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());
    final from = s.at.subtract(span);
    _window.removeWhere((m) => m.at.isBefore(from));
    if (s.at.difference(_since!) < span || _window.isEmpty) return null;

    final away = _window.where((m) => m.away).toList();
    if (away.length < share * _window.length) return null;

    _fired = true;
    _backSince = null;
    final heads = away.where((m) => m.head).length;
    final via = heads * 2 >= away.length ? 'head' : 'eyes';
    final event = FaceEvent(FaceEvent.lookingAway, {
      'yaw': _round1(s.yaw!),
      'pitch': _round1(s.pitch!),
      'seconds': _round1(_secs(s.at.difference(away.first.at))),
      'via': via,
    });
    _window.clear();
    return event;
  }

  void reset() {
    _window.clear();
    _since = null;
    _fired = false;
    _backSince = null;
  }
}

/// A condition held for a while fires once, then waits until it is gone for [faceBackFor].
class _HoldTracker {
  _HoldTracker(this.hold);
  final Duration hold;
  DateTime? _since;
  bool _fired = false;
  DateTime? _goneSince;

  /// The time the condition has held when it fires now; null otherwise.
  Duration? add(bool on, DateTime at) {
    if (on) {
      _goneSince = null;
      if (_fired) return null;
      _since ??= at;
      final held = at.difference(_since!);
      if (held < hold) return null;
      _fired = true;
      return held;
    }
    _since = null;
    if (_fired) {
      _goneSince ??= at;
      if (at.difference(_goneSince!) >= faceBackFor) {
        _fired = false;
        _goneSince = null;
      }
    }
    return null;
  }

  void reset() {
    _since = null;
    _fired = false;
    _goneSince = null;
  }
}

/// No face for [seconds]; once, until a face is back for 1 s.
class NoFaceTracker {
  NoFaceTracker({this.seconds = 5}) : _t = _HoldTracker(Duration(seconds: seconds < 1 ? 5 : seconds));
  final int seconds;
  final _HoldTracker _t;

  FaceEvent? add(FaceSample s) {
    final held = _t.add(s.faces == 0, s.at);
    return held == null ? null : FaceEvent(FaceEvent.noFace, {'seconds': _round1(_secs(held))});
  }

  void reset() => _t.reset();
}

/// Two or more faces for [hold]; once, until one face is back for 1 s.
class MultiFaceTracker {
  MultiFaceTracker({this.hold = const Duration(seconds: 1)}) : _t = _HoldTracker(hold);
  final Duration hold;
  final _HoldTracker _t;
  int _most = 0;

  FaceEvent? add(FaceSample s) {
    final on = s.faces >= 2;
    _most = on ? math.max(_most, s.faces) : 0;
    final held = _t.add(on, s.at);
    return held == null ? null : FaceEvent(FaceEvent.multipleFaces, {'count': _most});
  }

  void reset() {
    _t.reset();
    _most = 0;
  }
}

/// Every face rule of one sitting: calibrate, smooth, track.
class FaceWatch {
  FaceWatch({
    required ProctorLook look,
    this.calibration = FaceCalibration.none,
    this.watchLook = true,
  })  : _look = LookAwayTracker.of(look),
        _noFace = NoFaceTracker(seconds: look.noFaceSeconds);

  final FaceCalibration calibration;

  /// The looking-away rule is on (`look.enabled`); no face / several faces run whenever the probe does.
  final bool watchLook;
  final FaceSmoother _smooth = FaceSmoother();
  final LookAwayTracker _look;
  final NoFaceTracker _noFace;
  final MultiFaceTracker _multi = MultiFaceTracker();

  /// The last smoothed sample (for the self view's face count).
  FaceSample? last;

  List<FaceEvent> add(FaceSample raw) {
    final s = _smooth.add(calibration.apply(raw));
    last = s;
    return [
      ?_multi.add(s),
      ?_noFace.add(s),
      if (watchLook && s.faces == 1) ?_look.add(s),
      if (watchLook && s.faces != 1) ?_look.add(FaceSample(faces: 0, at: s.at)),
    ];
  }

  void reset() {
    _smooth.reset();
    _look.reset();
    _noFace.reset();
    _multi.reset();
    last = null;
  }
}
