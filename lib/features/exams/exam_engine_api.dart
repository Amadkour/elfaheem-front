// Exam Engine client (Phase 5, D-018): the student side of /api/v1/exam/… over the one ApiClient.
//
// Every call returns an [EngineResult]: `ok`, the JSON map, and on failure the ApiException's status / code so
// screens can map codes with `examCodeText`. `unavailable` is true when the engine is not routed yet (a bare 404
// "Not Found" / 405 from the proxy, or no network at all): the legacy exam flow stays in charge then.
import 'dart:typed_data';

import 'package:flutter_education_app/core/api_client.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;

/// Is an attempt marked (back D-2820)? `graded`, or `submitted` / `auto_submitted` with its score: an attempt of only
/// objective questions is marked the moment it is submitted and keeps that state, and the server clears the score while
/// anything of it is open. A paper attempt still needs `graded` (its marks come from the scan review).
bool attemptMarked(String state, num? score, {String? platform}) =>
    score != null && (state == 'graded' || platform != 'paper' && (state == 'submitted' || state == 'auto_submitted'));

class EngineResult {
  EngineResult.ok(this.map) : ok = true, status = 200, code = null, message = '', detail = const {};
  EngineResult.fail(this.status, this.code, this.message, [this.detail = const {}]) : ok = false, map = const {};
  final bool ok;
  final Map<String, dynamic> map;

  /// The server's `detail` object on failure (`reason`, `question_id`, `allowed`, `starts_at`, …); empty when ok.
  final Map<String, dynamic> detail;
  final int status;
  final String? code;
  final String message;

  /// The engine is not deployed / not routed: FastAPI's bare 404 or a 405 from a stranger server.
  bool get unavailable => !ok && (code == null && (status == 404 || status == 405) && (message == 'Not Found' || message.isEmpty || status == 405));
}

/// What to show for a failed call no screen has its own text for (D-1135): never a bare "Not Found" or an Arabic
/// server sentence in the English app. The connection; a gone item; the server's own words in the app's language
/// (`message_en` when English); else [fallback] or a plain "the request failed".
String engineFailText(EngineResult r, {String? fallback}) {
  if (r.status == 0) return t('تعذّر الاتصال بالخادم — تحقق من الاتصال وحاول مرة أخرى', 'Cannot reach the server — check the connection and try again');
  if (r.code == null && (r.status == 404 || r.status == 405)) {
    return t('لم يعد هذا العنصر متاحًا — حدّث الصفحة', 'This item is no longer available — refresh the page');
  }
  final en = '${r.detail['message_en'] ?? ''}'.trim();
  final text = t(r.message, en.isNotEmpty ? en : (fallback ?? '')).trim();
  if (text.isNotEmpty && r.code != null) return text;
  return fallback ?? t('تعذّر الطلب — حاول مرة أخرى', 'The request failed — try again');
}

Future<EngineResult> engineCall(Future<dynamic> Function() fn) async {
  try {
    final r = await fn();
    return EngineResult.ok(r is Map ? asMap(r) : {'value': r});
  } on ApiException catch (e) {
    final body = e.body;
    String? code = e.code;
    String msg = e.message;
    Map<String, dynamic> detail = const {};
    if (body is Map && body['detail'] is Map) {
      detail = asMap(body['detail']);
      code = (detail['code'] ?? code)?.toString();
      msg = '${detail['message'] ?? msg}';
    } else if (body is Map && body['detail'] is String) {
      msg = '${body['detail']}';
    }
    return EngineResult.fail(e.statusCode, code, msg, detail);
  } catch (e) {
    return EngineResult.fail(0, null, ApiException.from(e).message);
  }
}

/// An invited guest's sitting (D-2463, `exam.guest_invites`): while [token] is set, the sitting's calls carry the
/// guest bearer and never the account's (no refresh, no sign-in redirect). Set by the invite page, cleared when it closes.
class ExamGuestPass {
  static String? token;
  static bool get active => token != null;
}

class ExamEngineApi {
  ExamEngineApi([ApiClient? api]) : _api = api ?? ApiClient();
  static bool get _auth => !ExamGuestPass.active;
  final ApiClient _api;
  static const base = '/api/v1/exam';

  Future<EngineResult> studentExams({int? courseId, int? orgId, int? examId}) => engineCall(() => _api.get('$base/student/exams', queryParams: {
        if (courseId != null) 'course_id': courseId,
        if (examId != null) 'exam_id': examId,
        if (orgId != null) 'org_id': orgId,
      }));

  Future<EngineResult> consent(int examId, {required String lang}) => engineCall(() => _api.get('$base/exams/$examId/consent', queryParams: {'lang': lang}));

  Future<EngineResult> acceptConsent(int examId, {required String textHash, required String lang, String? deviceId, required String platform}) =>
      engineCall(() => _api.post('$base/exams/$examId/consent/accept', body: {
            'text_hash': textHash,
            'lang': lang,
            'device_id': deviceId,
            'platform': platform,
          }));

  /// [deviceCheck]: the exam hall's device-check token (`DeviceCheckScreen`); 428 `device_check_required` without it.
  /// [extra]: the companion keys (`companionStartExtras`), only for an engine that knows them.
  Future<EngineResult> start(int examId,
          {required String platform, String? deviceId, String? passcode, String? deviceCheck, Map<String, dynamic> extra = const {}}) =>
      engineCall(() => _api.post('$base/exams/$examId/attempts', body: {
            'platform': platform,
            'device_id': deviceId,
            if (passcode != null && passcode.isNotEmpty) 'passcode': passcode,
            if (deviceCheck != null && deviceCheck.isNotEmpty) 'device_check': deviceCheck,
            ...extra,
          }));

  Future<EngineResult> attempt(int attemptId) => engineCall(() => _api.get('$base/attempts/$attemptId', auth: _auth, headers: _h(null, null)));

  Future<EngineResult> refreshSession(int attemptId, {String? deviceId}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/session', auth: _auth, headers: _h(null, deviceId)));

  Future<EngineResult> save(int attemptId, List<Map<String, dynamic>> items, {required String session, String? deviceId}) =>
      engineCall(() => _api.put('$base/attempts/$attemptId/answers', body: {'items': items}, auth: _auth, headers: _h(session, deviceId)));

  Future<EngineResult> submit(int attemptId, {required String session, String? deviceId}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/submit', auth: _auth, headers: _h(session, deviceId)));

  Future<EngineResult> events(int attemptId, List<Map<String, dynamic>> events, {required String session, String? deviceId}) =>
      engineCall(() => _api.post('$base/attempts/$attemptId/events', body: {'events': events}, auth: _auth, headers: _h(session, deviceId)));

  /// A `file_upload` answer: stored by the server, which saves the answer as {file: {name, content_type, size, sha256}}.
  Future<EngineResult> uploadAnswerFile(int attemptId, int questionId,
          {required String fileName, Uint8List? bytes, String? path, required String session, String? deviceId}) =>
      engineCall(() => _api.postMultipart('$base/attempts/$attemptId/files?question_id=$questionId',
          fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes, filePath: path, auth: _auth, headers: _h(session, deviceId)));

  /// The exam given as a file (settings.paper_file), while the student may sit it.
  Future<Uint8List> paperFile(int examId) => _api.getBytes('$base/exams/$examId/paper-file');

  Future<EngineResult> result(int attemptId) => engineCall(() => _api.get('$base/attempts/$attemptId/result', auth: _auth, headers: _h(null, null)));

  static Map<String, String> _h(String? session, String? deviceId) => {
        if (ExamGuestPass.token != null) 'Authorization': 'Bearer ${ExamGuestPass.token}',
        if (session != null) 'X-Exam-Session': session,
        if (deviceId != null && deviceId.isNotEmpty) 'X-Device-Id': deviceId,
      };
}
