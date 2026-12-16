// lib/features/exams/proctor/companion/exam_companion.dart
//
// The phone as the exam's camera / microphone (choice B) and the move to the phone (choice A), the pure part: the core
// calls over `/companion/exam/{id}`, the bodies the engine takes (`via`, `companion_link_id`), and the pulse's
// `companion` block. Contract: back docs/companion/CONTRACT.md §4.3, §4.6, §5.1 C9–C10, §5.2 E1–E5.
//
// The engine's bodies are `extra="forbid"`: an older engine answers 422 to the new keys, so they are only added
// when the engine showed it is v2 ([engineHasCompanion]).
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, engineCall;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';
import 'package:flutter_education_app/features/live/companion/companion_core.dart';

/// The exam hall sends `companion_link_id` / `handoff_link_id` only to an engine that has the companion options.
bool engineHasCompanion({ProctorConfig? config, ProctorBrief? brief}) => (config?.companion != null) || (brief?.companionKnown ?? false);

/// The laptop's own LiveKit pass to watch the private two-person room (never publishes).
class ExamViewer {
  const ExamViewer({required this.token, required this.url, required this.identity});
  final String token;
  final String url;
  final String identity;

  static ExamViewer? maybeFrom(Object? j) =>
      j is Map ? ExamViewer(token: '${j['token'] ?? ''}', url: '${j['ws_url'] ?? ''}', identity: '${j['identity'] ?? ''}') : null;
}

/// The core's answer to C9 / C10: the link and the laptop's pass.
class ExamCompanionLink {
  const ExamCompanionLink({this.request, this.viewer});
  final CompanionRequest? request;
  final ExamViewer? viewer;

  /// C9 puts the request fields at the top level next to `viewer`; C10 nests them under `request`.
  factory ExamCompanionLink.fromJson(Map j) => ExamCompanionLink(
        request: j.containsKey('request') ? CompanionRequest.maybeFrom(j['request']) : CompanionRequest.fromJson(j),
        viewer: ExamViewer.maybeFrom(j['viewer']),
      );
}

class ExamCompanionApi {
  ExamCompanionApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  static String _path(int examId) => '/api/v1/companion/exam/$examId';

  /// C9. [mode] `companion` (default) or `handoff`; only camera / microphone.
  Future<ExamCompanionLink> ask(int examId, Set<CompanionSource> sources, {String? originLabel, String? mode, int? attemptId}) async {
    final s = sources.where((x) => x != CompanionSource.speaker);
    return ExamCompanionLink.fromJson(await _api.post(_path(examId), body: {
      'sources': [for (final x in s) x.wire],
      'origin_label': ?originLabel,
      'mode': ?mode,
      'attempt_id': ?attemptId,
    }) as Map);
  }

  /// C10: the page reloaded; null when there is no link.
  Future<ExamCompanionLink> current(int examId) async => ExamCompanionLink.fromJson(await _api.get(_path(examId)) as Map);
}

/// E1: the device check says the camera / microphone come from the phone. Returns a copy of [body].
Map<String, dynamic> deviceCheckVia(Map<String, dynamic> body, {required int linkId, bool camera = false, bool mic = false}) {
  final out = {...body};
  if (camera) out['camera'] = {'ok': true, 'via': 'companion', 'link_id': linkId};
  if (mic) out['mic'] = {'ok': true, 'via': 'companion', 'link_id': linkId};
  return out;
}

/// E2: what the start adds (nothing for an older engine, or when there is no link / handoff).
Map<String, dynamic> companionStartExtras({int? linkId, int? handoffLinkId, required bool v2Engine}) => {
      if (v2Engine && linkId != null) 'companion_link_id': linkId,
      if (v2Engine && handoffLinkId != null) 'handoff_link_id': handoffLinkId,
    };

/// The reason the engine gives for a failed device check; `companion_not_connected` has its own text.
String? deviceCheckReason(EngineResult r) {
  final v = r.detail['reason'];
  return v == null ? null : '$v';
}

/// E3: the pulse reply's `companion` block; null when the sitting has no phone (or an older engine).
class PulseCompanion {
  const PulseCompanion({required this.status, this.lostSeconds = 0, this.graceLeft = 0});

  /// `active` | `lost` | `ended` | `unknown` (core unreachable) …; read through [CompanionStatus].
  final CompanionStatus status;
  final int lostSeconds;
  final int graceLeft;

  bool get lost => status == CompanionStatus.lost;
  bool get connected => status == CompanionStatus.active;

  /// The grace is running out: tell the student before the engine writes the event.
  bool get inGrace => lost && graceLeft > 0;
  bool get pastGrace => lost && graceLeft <= 0;

  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  static PulseCompanion? maybeFrom(Object? j) {
    if (j is! Map || j.isEmpty) return null;
    return PulseCompanion(status: CompanionStatus.parse(j['status']), lostSeconds: _i(j['lost_seconds']), graceLeft: _i(j['grace_left']));
  }

  /// From the whole pulse reply.
  static PulseCompanion? fromPulse(Map<String, dynamic> reply) => maybeFrom(reply['companion']);
}

/// E4 / E5: swap the phone mid-attempt, or start the move to it. Same headers as the other sitting calls.
class ExamCompanionEngine {
  ExamCompanionEngine({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const _base = '/api/v1/exam';

  static Map<String, String> _h(String session, String? deviceId) => {'X-Exam-Session': session, 'X-Device-Id': ?deviceId};

  /// → `{companion: {status, sources}}`; 422 `companion_not_connected`.
  Future<EngineResult> attach(int attemptId, int linkId, {required String session, String? deviceId}) =>
      engineCall(() => _api.post('$_base/attempts/$attemptId/companion', body: {'link_id': linkId}, headers: _h(session, deviceId)));

  /// → `{until}`; 409 `handoff_limit`.
  Future<EngineResult> handoff(int attemptId, int linkId, {required String session, String? deviceId}) =>
      engineCall(() => _api.post('$_base/attempts/$attemptId/handoff', body: {'link_id': linkId}, headers: _h(session, deviceId)));
}

/// The parsed answer of E5.
DateTime? handoffUntil(EngineResult r) => r.ok ? DateTime.tryParse('${r.map['until'] ?? ''}')?.toUtc() : null;
