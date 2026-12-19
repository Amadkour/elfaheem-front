// The exam hall's engine calls (PROCTOR_PLAN §3.3), all through `engineCall` → `EngineResult`:
// the student's heartbeat, device check and evidence photo, and the teacher's report, list, unlock and retake.
//
// The sitting's calls carry `X-Exam-Session` (and `X-Device-Id` when known) like the other taking calls.
import 'dart:typed_data';

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, engineCall;

/// The body of `POST /exams/{id}/device-check`.
Map<String, dynamic> deviceCheckBody({
  required String platform,
  required String deviceId,
  required bool cameraOk,
  required bool micOk,
  double? levelDb,
  bool? faceOk,
  int? faceCount,
  bool? fullscreen,
}) =>
    {
      'platform': platform,
      'device_id': deviceId,
      'camera': {'ok': cameraOk},
      'mic': {'ok': micOk, 'level_db': ?levelDb},
      if (faceOk != null) 'face': {'ok': faceOk, 'count': ?faceCount},
      'fullscreen': ?fullscreen,
    };

/// The device check's answer: the token, or what is missing.
class DeviceCheckReply {
  const DeviceCheckReply({this.token, this.expiresIn = 0, this.missing = const []});
  final String? token;
  final int expiresIn;

  /// `camera` | `mic` | `face` (422 `device_check_failed`).
  final List<String> missing;

  bool get ok => token != null && token!.isNotEmpty;

  factory DeviceCheckReply.of(EngineResult r) {
    if (r.ok) {
      final token = '${r.map['token'] ?? ''}';
      return DeviceCheckReply(token: token.isEmpty ? null : token, expiresIn: asInt(r.map['expires_in']));
    }
    final missing = r.detail['missing'];
    return DeviceCheckReply(missing: [if (missing is List) for (final m in missing) '$m']);
  }
}

/// The token held for a start, with its expiry counted on the device (only to know when to check again; the
/// server decides).
class DeviceCheckToken {
  DeviceCheckToken(this.token, {required int expiresIn, DateTime? receivedAt})
      : expiresAt = (receivedAt ?? DateTime.now()).add(Duration(seconds: expiresIn));
  final String token;
  final DateTime expiresAt;

  /// Still worth sending (with a small margin so it does not expire on the way).
  bool validAt(DateTime now, {Duration margin = const Duration(seconds: 15)}) => now.add(margin).isBefore(expiresAt);
}

class ProctorApi {
  ProctorApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = '/api/v1/exam';

  // ── the student's sitting ──────────────────────────────────────────────────────────────────────────────────────

  /// The heartbeat, every `pulse_seconds` while the sitting is open → `PulseReply.fromJson(r.map)`.
  Future<EngineResult> pulse(int attemptId,
          {required bool focused, bool? camera, bool? mic, required String session, String? deviceId, DateTime? clientAt}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/pulse',
          body: {
            'focused': focused,
            'camera': ?camera,
            'mic': ?mic,
            'client_at': (clientAt ?? DateTime.now()).toUtc().toIso8601String(),
          },
          headers: _h(session, deviceId)));

  /// The pre-flight result → `DeviceCheckReply.of(r)`; [body] from [deviceCheckBody].
  Future<EngineResult> deviceCheck(int examId, Map<String, dynamic> body) =>
      engineCall(() => _api.post('$base/exams/$examId/device-check', body: body));

  /// One evidence photo (JPEG, ≤ 300 KB) for an event [kind] (or `start`) → `{evidence_key}`.
  Future<EngineResult> uploadEvidence(int attemptId,
          {required String kind, required Uint8List jpeg, required String session, String? deviceId}) =>
      engineCall(() => _api.postMultipart('$base/attempts/$attemptId/evidence?kind=${Uri.encodeQueryComponent(kind)}',
          fields: const {}, fileField: 'file', fileName: '$kind.jpg', fileBytes: jpeg, headers: _h(session, deviceId)));

  // ── the teacher's report ───────────────────────────────────────────────────────────────────────────────────────

  /// The exam's proctored attempts → `{items: [{attempt_id, student, state, risk_score, counts, …}]}`.
  Future<EngineResult> proctoringAttempts(int examId) => engineCall(() => _api.get('$base/exams/$examId/proctoring/attempts'));

  /// One attempt's timeline, counts, frozen settings and student.
  Future<EngineResult> report(int attemptId) => engineCall(() => _api.get('$base/attempts/$attemptId/report'));

  /// Reopen a locked attempt (the student continues).
  Future<EngineResult> unlock(int attemptId, {required String reason}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/unlock', body: {'reason': reason}));

  /// Allow the student another attempt.
  Future<EngineResult> grantRetry(int attemptId, {required String reason}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/retry', body: {'reason': reason}));

  /// More minutes for this attempt only, while it is open.
  Future<EngineResult> extraTime(int attemptId, {required int minutes, required String reason}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/extra-time', body: {'minutes': minutes, 'reason': reason}));

  /// Cancel the attempt: it and its mark no longer count.
  Future<EngineResult> voidAttempt(int attemptId, {required String reason}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/void', body: {'reason': reason}));

  /// An evidence photo's bytes (managers only, never cached).
  Future<Uint8List> evidencePhoto(int attemptId, String name) =>
      _api.getBytes('$base/attempts/$attemptId/evidence/${Uri.encodeComponent(name)}');

  static Map<String, String> _h(String? session, String? deviceId) => {
        if (session != null) 'X-Exam-Session': session,
        if (deviceId != null && deviceId.isNotEmpty) 'X-Device-Id': deviceId,
      };
}

/// The report list's item counts (`counts`) as a plain map of kind → n.
Map<String, int> proctorCounts(dynamic counts) => {for (final e in asMap(counts).entries) e.key: asInt(e.value)};
