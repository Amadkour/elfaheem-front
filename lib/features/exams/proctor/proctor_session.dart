// The exam hall's face watch during a sitting (PROCTOR_PLAN C3): owns the camera, the face probe and the face
// rules, and hands every event to a sink (the exam screen puts it in its EventBuffer). No screen dependency: the
// screen reads [ProctorSession.state] for the self view and the warnings.
//
//   - Runs only when the frozen options use the camera ([ProctorConfig.usesCamera]); the looking-away rule only
//     when `look.enabled`, no face / several faces whenever the probe runs.
//   - `camera_off {}` once when the camera's track ends by itself; the face rules stop reading (a dead camera is
//     not "no face").
//   - `proctoring_unavailable {reason}` ONCE when the probe cannot run (phones answer `unsupported` today) or the
//     camera does not open; the engine never counts it, it flags the attempt for the reviewer.
//   - Counted face events get an evidence photo through [EvidenceQueue] when the options allow it.
//
// [calibrateFrom] / [ProctorSession.calibrate] are for the device check (C4): a few samples, exactly one face in
// each, → the neutral pose to hand back in as `calibration`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_education_app/features/exams/proctor/face/face_logic.dart';
import 'package:flutter_education_app/features/exams/proctor/face/face_probe.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_camera.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_evidence.dart';

/// One event for the engine, as the session made it.
class ProctorSessionEvent {
  const ProctorSessionEvent(this.kind, this.meta, {required this.at, this.evidenceKey});
  final String kind;
  final Map<String, dynamic> meta;

  /// When it happened (an evidence upload may delay the hand-over by a second or two).
  final DateTime at;
  final String? evidenceKey;

  /// The wire form of one item of `POST /attempts/{aid}/events` (§3.4).
  Map<String, dynamic> toJson() => {
        'kind': kind,
        'client_at': at.toUtc().toIso8601String(),
        'meta': meta,
        'evidence_key': ?evidenceKey,
      };

  @override
  String toString() => 'ProctorSessionEvent($kind, $meta${evidenceKey == null ? '' : ', $evidenceKey'})';
}

typedef ProctorEventSink = void Function(ProctorSessionEvent event);

enum ProctorFaceStatus {
  /// The options use no camera, or the session has not started / has stopped.
  off,
  starting,

  /// The camera and the face rules run.
  running,

  /// The camera runs but the face probe cannot (or the camera did not open).
  unavailable,

  /// The camera's track ended during the sitting.
  cameraLost,
}

/// What the self view and the warnings read.
@immutable
class ProctorSessionState {
  const ProctorSessionState({this.status = ProctorFaceStatus.off, this.faces, this.reason});
  final ProctorFaceStatus status;

  /// The last (smoothed) sample's face count; null before the first one.
  final int? faces;

  /// Why it is unavailable (`unsupported`, `modelLoadFailed`, `camera_denied`, …).
  final String? reason;

  ProctorSessionState copyWith({ProctorFaceStatus? status, int? faces, String? reason}) =>
      ProctorSessionState(status: status ?? this.status, faces: faces ?? this.faces, reason: reason ?? this.reason);

  @override
  bool operator ==(Object other) =>
      other is ProctorSessionState && other.status == status && other.faces == faces && other.reason == reason;

  @override
  int get hashCode => Object.hash(status, faces, reason);

  @override
  String toString() => 'ProctorSessionState($status, faces: $faces, reason: $reason)';
}

/// The neutral pose from [count] samples of [samples] (a started probe's stream): null when any of them shows no
/// face or several, or when they do not come within [timeout].
Future<FaceCalibration?> calibrateFrom(Stream<FaceSample> samples,
    {int count = 4, Duration timeout = const Duration(seconds: 6)}) async {
  final got = <FaceSample>[];
  try {
    await for (final s in samples.timeout(timeout)) {
      if (s.faces != 1) return null;
      got.add(s);
      if (got.length >= count) break;
    }
  } on TimeoutException {
    return null;
  }
  return FaceCalibration.fromSamples(got, minSamples: count);
}

class ProctorSession {
  ProctorSession({
    required this.config,
    required this.camera,
    required this.sink,
    FaceProbe? probe,
    this.evidence,
    this.calibration = FaceCalibration.none,
    this.cameraIsOpen = false,
    this.ownsCamera = true,
  }) : _probe = probe;

  final ProctorConfig config;
  final ProctorCamera camera;
  final ProctorEventSink sink;

  /// Null: no photos.
  final EvidenceQueue? evidence;
  FaceCalibration calibration;

  /// The screen opened [camera] already (e.g. kept from the device check).
  final bool cameraIsOpen;

  /// [stop] disposes [camera].
  final bool ownsCamera;

  FaceProbe? _probe;
  FaceWatch? _watch;
  StreamSubscription<FaceSample>? _sub;
  bool _started = false;
  bool _stopped = false;
  bool _sentUnavailable = false;
  bool _sentCameraOff = false;
  final ValueNotifier<ProctorSessionState> _state = ValueNotifier(const ProctorSessionState());

  ValueListenable<ProctorSessionState> get state => _state;

  /// The probe in use (created on [start] when none was given).
  FaceProbe? get probe => _probe;

  /// The face part runs during this sitting.
  bool get watches => config.usesCamera;

  Future<void> start() async {
    if (_started || !watches) return;
    _started = true;
    _set(_state.value.copyWith(status: ProctorFaceStatus.starting));
    if (!cameraIsOpen) {
      try {
        await camera.open();
      } on ProctorCameraException catch (e) {
        _unavailable('camera_${e.issue.name}');
        return;
      } catch (_) {
        _unavailable('camera_inUse');
        return;
      }
    }
    if (_stopped) return;
    camera.onEnded = _cameraEnded;
    final probe = _probe ??= createFaceProbe();
    FaceProbeIssue? issue;
    try {
      issue = await probe.start(camera, perSecond: ProctorRates.faceDetectsPerSecond.toDouble());
    } catch (_) {
      issue = FaceProbeIssue.modelLoadFailed;
    }
    if (_stopped) return;
    if (issue != null) {
      _unavailable(issue.name);
      return;
    }
    _watch = FaceWatch(look: config.look, calibration: calibration, watchLook: config.look.enabled);
    _sub = probe.samples.listen(_onSample, onError: (_) {});
    if (_state.value.status == ProctorFaceStatus.starting) _set(_state.value.copyWith(status: ProctorFaceStatus.running));
  }

  /// A fresh neutral pose from the running probe (exactly one face in each sample); also used from now on.
  Future<FaceCalibration?> calibrate({int count = 4, Duration timeout = const Duration(seconds: 6)}) async {
    final probe = _probe;
    if (probe == null || _state.value.status != ProctorFaceStatus.running) return null;
    final cal = await calibrateFrom(probe.samples, count: count, timeout: timeout);
    if (cal != null) {
      calibration = cal;
      _watch = FaceWatch(look: config.look, calibration: cal, watchLook: config.look.enabled);
    }
    return cal;
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await _sub?.cancel();
    _sub = null;
    camera.onEnded = null;
    try {
      await _probe?.stop();
    } catch (_) {}
    if (ownsCamera) {
      try {
        await camera.dispose();
      } catch (_) {}
    }
    _set(_state.value.copyWith(status: ProctorFaceStatus.off));
  }

  void dispose() {
    unawaited(stop());
    _state.dispose();
  }

  // ── inside ─────────────────────────────────────────────────────────────────────────────────────────────────────

  void _set(ProctorSessionState s) {
    if (_stopped && s.status != ProctorFaceStatus.off) return;
    _state.value = s;
  }

  void _emit(String kind, Map<String, dynamic> meta, {String? evidenceKey, DateTime? at}) {
    sink(ProctorSessionEvent(kind, meta, at: at ?? DateTime.now(), evidenceKey: evidenceKey));
  }

  void _unavailable(String reason) {
    _set(_state.value.copyWith(status: ProctorFaceStatus.unavailable, reason: reason));
    if (_sentUnavailable) return;
    _sentUnavailable = true;
    _emit(FaceEvent.unavailable, {'reason': reason});
  }

  void _cameraEnded() {
    if (_stopped || _sentCameraOff) return;
    _sentCameraOff = true;
    unawaited(_sub?.cancel());
    _sub = null;
    _watch?.reset();
    _set(_state.value.copyWith(status: ProctorFaceStatus.cameraLost));
    _emit(FaceEvent.cameraOff, const {});
  }

  void _onSample(FaceSample s) {
    final watch = _watch;
    if (watch == null || _stopped || _sentCameraOff) return;
    final events = watch.add(s);
    final faces = watch.last?.faces;
    if (faces != _state.value.faces) {
      _set(ProctorSessionState(status: _state.value.status, faces: faces, reason: _state.value.reason));
    }
    for (final e in events) {
      unawaited(_deliver(e, DateTime.now()));
    }
  }

  Future<void> _deliver(FaceEvent e, DateTime at) async {
    String? key;
    final ev = evidence;
    if (ev != null && FaceEvent.photoKinds.contains(e.kind)) {
      try {
        key = await ev.capture(e.kind, camera);
      } catch (_) {
        key = null;
      }
    }
    // sent even after stop(): a counted event is never dropped
    _emit(e.kind, e.meta, evidenceKey: key, at: at);
  }
}
