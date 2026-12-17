// The exam hall's settings as the app reads them (PROCTOR_PLAN §2.4, §3.3): the frozen options the engine copies into
// `attempt.proctoring` at start, plus the live part of that object (`pulse_seconds`, `away_since`, `lock_in`,
// `server_now`), and the short `proctoring_brief` of a `GET /student/exams` item.
//
// Pure: no network, no widgets. An older engine sends no `proctoring` at all; that reads as [ProctorConfig.off], so
// the sitting behaves exactly as before. A key the server left out reads as OFF (never demand a sensor the server
// did not ask for); a number it left out takes the §2.4 default.
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show parseEngineUtc;
import 'package:flutter_education_app/features/exams/proctor/capture_facts.dart';

/// Rates the measured spikes fixed (docs/proctor/SPIKES.md on spike/proctor-web §S1 and spike/proctor-mic §S3).
abstract final class ProctorRates {
  /// S1: face detection runs at 2 per second (4 per second made the Flutter page janky on a throttled CPU).
  static const int faceDetectsPerSecond = 2;
  static const Duration faceDetectInterval = Duration(milliseconds: 1000 ~/ faceDetectsPerSecond);

  /// S3: no microphone chunk for 2 s means the microphone is lost (a call, Siri, a route change).
  static const Duration micWatchdog = Duration(seconds: 2);

  /// S3: after this many failed restarts the student is told the microphone stopped.
  static const int micRestartsBeforeTelling = 3;

  /// The heartbeat's period when the server does not say (§2.3).
  static const int pulseSeconds = 5;

  /// The server's grace on top of `leave.seconds` before it locks (§2.3).
  static const int leaveGraceSeconds = 2;
}

/// What happens when a limit is passed: `lock` | `flag` | `warn`.
enum ProctorConsequence {
  lock,
  flag,
  warn;

  static ProctorConsequence parse(dynamic v, {ProctorConsequence fallback = ProctorConsequence.lock}) => switch ('${v ?? ''}') {
        'lock' => ProctorConsequence.lock,
        'flag' => ProctorConsequence.flag,
        'warn' => ProctorConsequence.warn,
        _ => fallback,
      };
}

double _num(dynamic v, double fallback) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? fallback;
}

int _int(dynamic v, int fallback) => _num(v, fallback.toDouble()).round();

bool _bool(dynamic v) => v == true || v == 'true' || v == 1;

/// The leave rule: away longer than [seconds] (+ the server's grace) → [consequence].
/// The strict hall (D-2490): [cumulative] = the seconds count the TOTAL time away of the sitting; [fullscreen] =
/// leaving full screen on the web is a leave too.
class ProctorLeave {
  const ProctorLeave({
    this.enabled = false,
    this.seconds = 10,
    this.consequence = ProctorConsequence.lock,
    this.cumulative = false,
    this.fullscreen = false,
  });
  final bool enabled;
  final int seconds;
  final ProctorConsequence consequence;
  final bool cumulative;
  final bool fullscreen;

  factory ProctorLeave.fromJson(dynamic json) {
    final m = asMap(json);
    return ProctorLeave(
      enabled: _bool(m['enabled']),
      seconds: _int(m['seconds'], 10),
      consequence: ProctorConsequence.parse(m['consequence']),
      cumulative: _bool(m['cumulative']),
      fullscreen: _bool(m['fullscreen']),
    );
  }

  ProctorLeave copyWith({bool? enabled, int? seconds, ProctorConsequence? consequence, bool? cumulative, bool? fullscreen}) =>
      ProctorLeave(
        enabled: enabled ?? this.enabled,
        seconds: seconds ?? this.seconds,
        consequence: consequence ?? this.consequence,
        cumulative: cumulative ?? this.cumulative,
        fullscreen: fullscreen ?? this.fullscreen,
      );
}

/// Looking away / no face: a look counts after [seconds]; the consequence applies ABOVE [max].
class ProctorLook {
  const ProctorLook({
    this.enabled = false,
    this.seconds = 2.0,
    this.max = 2,
    this.consequence = ProctorConsequence.lock,
    this.noFaceSeconds = 5,
    this.sensitivity = 'normal',
  });
  final bool enabled;
  final double seconds;
  final int max;
  final ProctorConsequence consequence;
  final int noFaceSeconds;

  /// `low` | `normal` | `high` (Phase C maps it to angles).
  final String sensitivity;

  factory ProctorLook.fromJson(dynamic json) {
    final m = asMap(json);
    return ProctorLook(
      enabled: _bool(m['enabled']),
      seconds: _num(m['seconds'], 2.0),
      max: _int(m['max'], 2),
      consequence: ProctorConsequence.parse(m['consequence']),
      noFaceSeconds: _int(m['no_face_seconds'], 5),
      sensitivity: '${m['sensitivity'] ?? 'normal'}',
    );
  }
}

/// Sustained speech: counts after [sustainSeconds]; the consequence applies ABOVE [max].
class ProctorAudio {
  const ProctorAudio({this.enabled = false, this.sustainSeconds = 4, this.max = 2, this.consequence = ProctorConsequence.flag});
  final bool enabled;
  final int sustainSeconds;
  final int max;
  final ProctorConsequence consequence;

  factory ProctorAudio.fromJson(dynamic json) {
    final m = asMap(json);
    return ProctorAudio(
      enabled: _bool(m['enabled']),
      sustainSeconds: _int(m['sustain_seconds'], 4),
      max: _int(m['max'], 2),
      consequence: ProctorConsequence.parse(m['consequence'], fallback: ProctorConsequence.flag),
    );
  }
}

/// Evidence photos at counted face events.
class ProctorEvidence {
  const ProctorEvidence({this.photos = false, this.maxPhotos = 20});
  final bool photos;
  final int maxPhotos;

  factory ProctorEvidence.fromJson(dynamic json) {
    final m = asMap(json);
    return ProctorEvidence(photos: _bool(m['photos']), maxPhotos: _int(m['max_photos'], 20));
  }
}

/// `options.companion` (CONTRACT §4.6): may the phone be the camera, and what a long loss costs.
class ProctorCompanionOptions {
  const ProctorCompanionOptions({this.allowed = false, this.graceSeconds = 20, this.max = 3, this.consequence = ProctorConsequence.flag});
  final bool allowed;
  final int graceSeconds;
  final int max;
  final ProctorConsequence consequence;

  factory ProctorCompanionOptions.fromJson(dynamic json) {
    final m = asMap(json);
    return ProctorCompanionOptions(
      allowed: _bool(m['allowed']),
      graceSeconds: _int(m['grace_seconds'], 20).clamp(10, 60),
      max: _int(m['max'], 3),
      consequence: ProctorConsequence.parse(m['consequence'], fallback: ProctorConsequence.flag),
    );
  }
}

/// `attempt.proctoring`: the frozen options + the live part.
class ProctorConfig {
  const ProctorConfig({
    this.preset = 'off',
    this.deviceCheck = false,
    this.cameraRequired = false,
    this.micRequired = false,
    this.fullscreen = false,
    this.leave = const ProctorLeave(),
    this.look = const ProctorLook(),
    this.audio = const ProctorAudio(),
    this.evidence = const ProctorEvidence(),
    this.capture = CaptureFacts.unknown,
    this.companion,
    this.warnEach = false,
    this.rulesAck = false,
    this.pinScreen = false,
    this.pulseSeconds = ProctorRates.pulseSeconds,
    this.awaySince,
    this.lockIn,
    this.awayLeft,
    this.serverNow,
  });

  /// No hall rules: an older engine, or an exam without proctoring.
  static const off = ProctorConfig();

  /// `off` | `standard` | `strict` | `custom`.
  final String preset;
  final bool deviceCheck;
  final bool cameraRequired;
  final bool micRequired;

  /// Web only; ignored on phones.
  final bool fullscreen;
  final ProctorLeave leave;
  final ProctorLook look;
  final ProctorAudio audio;
  final ProctorEvidence evidence;

  /// What the sitting keeps (`capture`); [CaptureFacts.unknown] from an older engine.
  final CaptureFacts capture;

  /// The companion options; null from an older engine (so the start never sends `companion_link_id`).
  final ProctorCompanionOptions? companion;

  /// Every counted event under its limit comes back as a warn action with `count` / `max`.
  final bool warnEach;

  /// The strict hall (D-2490): the rules page was required before the start; the phone's screen is pinned.
  final bool rulesAck;
  final bool pinScreen;

  /// The heartbeat period (`POST /attempts/{aid}/pulse`).
  final int pulseSeconds;

  /// The server says the student is away since this instant (UTC), or null.
  final DateTime? awaySince;

  /// Seconds until the server locks for leaving, as of [serverNow]; null when not away.
  final int? lockIn;

  /// With `leave.cumulative`: the seconds of time away the sitting still has (away now or not); null otherwise.
  final int? awayLeft;
  final DateTime? serverNow;

  /// Reads `attempt['proctoring']`; anything that is not a non-empty map is [off].
  factory ProctorConfig.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) return off;
    final m = asMap(json);
    final pulse = _int(m['pulse_seconds'], ProctorRates.pulseSeconds);
    return ProctorConfig(
      preset: '${m['preset'] ?? 'custom'}',
      deviceCheck: _bool(m['device_check']),
      cameraRequired: _bool(m['camera_required']),
      micRequired: _bool(m['mic_required']),
      fullscreen: _bool(m['fullscreen']),
      leave: ProctorLeave.fromJson(m['leave']),
      look: ProctorLook.fromJson(m['look']),
      audio: ProctorAudio.fromJson(m['audio']),
      evidence: ProctorEvidence.fromJson(m['evidence']),
      capture: CaptureFacts.fromJson(m['capture']),
      companion: m['companion'] is Map ? ProctorCompanionOptions.fromJson(m['companion']) : null,
      warnEach: _bool(m['warn_each']),
      rulesAck: _bool(m['rules_ack']),
      pinScreen: _bool(m['pin_screen']),
      pulseSeconds: pulse < 1 ? ProctorRates.pulseSeconds : pulse,
      awaySince: parseEngineUtc(m['away_since']),
      lockIn: m['lock_in'] == null ? null : _int(m['lock_in'], 0),
      awayLeft: m['away_left'] == null ? null : _int(m['away_left'], 0),
      serverNow: parseEngineUtc(m['server_now']),
    );
  }

  /// From a start reply / `GET /attempts/{aid}` attempt map.
  factory ProctorConfig.fromAttempt(Map<String, dynamic> attempt) => ProctorConfig.fromJson(attempt['proctoring']);

  /// Any hall rule is on: the sitting needs the pulse and the leave watch.
  bool get active =>
      preset != 'off' || deviceCheck || cameraRequired || micRequired || fullscreen || leave.enabled || look.enabled || audio.enabled;

  /// The camera runs during the sitting (required, or the look rule needs it).
  bool get usesCamera => cameraRequired || look.enabled;

  /// The microphone runs during the sitting.
  bool get usesMic => micRequired || audio.enabled;

  /// Evidence photos may be taken (the policy has them on and the camera runs).
  bool get takesPhotos => evidence.photos && usesCamera;

  /// The student is away right now as far as the server knows.
  bool get away => awaySince != null;

  /// Leaving full screen starts the leave countdown (web, strict hall).
  bool get fullscreenIsLeave => fullscreen && leave.enabled && leave.fullscreen;
}

/// `proctoring_brief` of a `GET /student/exams` item: what the sitting will need, before it starts.
class ProctorBrief {
  const ProctorBrief({
    this.deviceCheck = false,
    this.camera = false,
    this.mic = false,
    this.fullscreen = false,
    this.companion = false,
    this.handoff = false,
    this.companionKnown = false,
    this.rulesAck = false,
    this.pinScreen = false,
    this.rules = const [],
  });

  static const none = ProctorBrief();

  final bool deviceCheck;
  final bool camera;
  final bool mic;
  final bool fullscreen;

  /// The exam lets the phone be the camera / take the exam; [companionKnown]: the engine reported it at all.
  final bool companion;
  final bool handoff;
  final bool companionKnown;

  /// The strict hall (D-2490): the rules page before the start, its rules with the server's numbers (raw maps, read
  /// by `ExamRule.fromJson`), and the pinned phone screen.
  final bool rulesAck;
  final bool pinScreen;
  final List<Map<String, dynamic>> rules;

  /// Reads `item['proctoring_brief']`; missing (an older engine) is [none].
  factory ProctorBrief.fromJson(dynamic json) {
    if (json is! Map || json.isEmpty) return none;
    final m = asMap(json);
    return ProctorBrief(
      deviceCheck: _bool(m['device_check']),
      camera: _bool(m['camera']),
      mic: _bool(m['mic']),
      fullscreen: _bool(m['fullscreen']),
      companion: _bool(m['companion']),
      handoff: _bool(m['handoff']),
      companionKnown: m.containsKey('companion'),
      rulesAck: _bool(m['rules_ack']),
      pinScreen: _bool(m['pin_screen']),
      rules: [for (final r in (m['rules'] is List ? m['rules'] as List : const [])) if (r is Map) asMap(r)],
    );
  }

  factory ProctorBrief.fromItem(Map<String, dynamic> item) => ProctorBrief.fromJson(item['proctoring_brief']);

  bool get any => deviceCheck || camera || mic || fullscreen;
}
