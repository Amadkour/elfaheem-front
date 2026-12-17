// «إعدادات الاختبار» (D-2480): ONE page where the teacher changes a draft's, a running or a finished exam's times,
// access code, attempts, results and shuffles. Pure part: the model, the request body (only what changed), the
// plain sentences of how a change reaches the students, the codes in words and the calls. The page is
// `exam_live_settings_screen.dart`.
//
//   GET /api/v1/exam/exams/{id}/live-settings   → LiveSettings (`editable` says what may change now)
//   PUT /api/v1/exam/exams/{id}/live-settings   {starts_at?, ends_at?, duration_minutes?, extra_minutes?, passcode?,
//        max_attempts?, results_policy?, results_view?, show_explanations?, shuffle_questions?, shuffle_options?,
//        info_fields?, expected_version}  → the same + {changed, moved}
//
// A student sitting the exam gets a later end at once and an earlier one never under now + 2 minutes; the engine tells
// the sitting through `job_updated {kind: exam_settings, id: <attempt id>}` (exam_taking_screen.dart follows it).
// Proctoring is saved on its own route (`PUT /exams/{id}/proctoring`) and reaches the students who start after it.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show engineIso, parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult, ExamEngineApi, engineCall;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart' show examPolicyCodeText;

/// The live event kind a sitting and the owner's open pages follow.
const kExamSettingsEventKind = 'exam_settings';

/// What the engine says about the exam's settings now.
class LiveSettings {
  const LiveSettings({
    required this.examId,
    this.status = 'draft',
    this.version = 0,
    this.startsAt,
    this.endsAt,
    this.durationMinutes,
    this.maxAttempts = 1,
    this.hasPasscode = false,
    this.resultsPolicy = 'when_published',
    this.resultsView = 'score',
    this.showExplanations = false,
    this.resultsPublished = false,
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
    this.hasOnlineSections = true,
    this.sitting = 0,
    this.started = false,
    this.editable = const {},
    this.infoFields = const [],
  });

  final int examId;
  final String status;
  final int version;
  final DateTime? startsAt, endsAt;
  final int? durationMinutes;
  final int maxAttempts;
  final bool hasPasscode;
  final String resultsPolicy, resultsView;
  final bool showExplanations, resultsPublished, shuffleQuestions, shuffleOptions, hasOnlineSections;

  /// Students with an open attempt right now.
  final int sitting;
  final bool started;
  final Set<String> editable;

  /// «بيانات يكتبها الطالب» (back D-2730).
  final List<ExamInfoField> infoFields;

  bool can(String field) => editable.contains(field);
  bool get draft => status == 'draft';
  bool get closed => status == 'closed';
  bool get running => status == 'published' && started && (endsAt == null || endsAt!.isAfter(DateTime.now().toUtc()));

  factory LiveSettings.fromJson(Map<String, dynamic> j) => LiveSettings(
        examId: asInt(j['exam_id']),
        status: '${j['status'] ?? 'draft'}',
        version: asInt(j['version']),
        startsAt: parseEngineUtc(j['starts_at']),
        endsAt: parseEngineUtc(j['ends_at']),
        durationMinutes: j['duration_minutes'] == null ? null : asInt(j['duration_minutes']),
        maxAttempts: j['max_attempts'] == null ? 1 : asInt(j['max_attempts']),
        hasPasscode: j['has_passcode'] == true,
        resultsPolicy: '${j['results_policy'] ?? 'when_published'}',
        resultsView: '${j['results_view'] ?? 'score'}',
        showExplanations: j['show_explanations'] == true,
        resultsPublished: j['results_published_at'] != null,
        shuffleQuestions: j['shuffle_questions'] == true,
        shuffleOptions: j['shuffle_options'] == true,
        hasOnlineSections: j['has_online_sections'] != false,
        sitting: asInt(j['sitting']),
        started: j['started'] == true,
        editable: {for (final f in (j['editable'] as List? ?? const [])) '$f'},
        infoFields: examInfoFieldsOf(j['info_fields']),
      );
}

/// What to do with the access code.
enum CodeChange { keep, set, remove }

/// The teacher's edits, starting from [LiveSettings]; only what differs is sent.
class LiveSettingsDraft {
  LiveSettingsDraft.from(LiveSettings s)
      : startsAt = s.startsAt,
        endsAt = s.endsAt,
        durationMinutes = s.durationMinutes,
        maxAttempts = s.maxAttempts,
        resultsPolicy = s.resultsPolicy,
        resultsView = s.resultsView,
        showExplanations = s.showExplanations,
        shuffleQuestions = s.shuffleQuestions,
        shuffleOptions = s.shuffleOptions,
        infoFields = List.of(s.infoFields);

  DateTime? startsAt, endsAt;
  int? durationMinutes;
  int maxAttempts;
  String resultsPolicy, resultsView;
  bool showExplanations, shuffleQuestions, shuffleOptions;
  List<ExamInfoField> infoFields;

  /// Extra minutes for everyone (0 = none): the duration and the window end move with it.
  int extraMinutes = 0;
  CodeChange code = CodeChange.keep;
  String newCode = '';
}

bool _sameTime(DateTime? a, DateTime? b) => a == null ? b == null : (b != null && a.toUtc().difference(b.toUtc()).inSeconds.abs() < 30);

/// The PUT body: only the editable fields the teacher changed, plus `expected_version`. Empty (no keys but the
/// version) when nothing changed.
Map<String, dynamic> liveSettingsBody(LiveSettings s, LiveSettingsDraft d) {
  final out = <String, dynamic>{};
  void put(String field, Object? value) {
    if (s.can(field)) out[field] = value;
  }

  if (!_sameTime(s.startsAt, d.startsAt)) put('starts_at', engineIso(d.startsAt));
  if (!_sameTime(s.endsAt, d.endsAt)) put('ends_at', engineIso(d.endsAt));
  if (s.durationMinutes != d.durationMinutes) put('duration_minutes', d.durationMinutes);
  if (d.extraMinutes > 0) put('extra_minutes', d.extraMinutes);
  if (s.maxAttempts != d.maxAttempts) put('max_attempts', d.maxAttempts);
  if (d.code == CodeChange.set && d.newCode.trim().isNotEmpty) put('passcode', d.newCode.trim());
  if (d.code == CodeChange.remove && s.hasPasscode) put('passcode', '');
  if (s.resultsPolicy != d.resultsPolicy) put('results_policy', d.resultsPolicy);
  if (s.resultsView != d.resultsView) put('results_view', d.resultsView);
  if (s.showExplanations != d.showExplanations) put('show_explanations', d.showExplanations);
  if (s.shuffleQuestions != d.shuffleQuestions) put('shuffle_questions', d.shuffleQuestions);
  if (s.shuffleOptions != d.shuffleOptions) put('shuffle_options', d.shuffleOptions);
  if (!sameInfoFields(s.infoFields, d.infoFields)) put('info_fields', examInfoFieldsJson(d.infoFields));
  if (out.isEmpty) return out;
  return {...out, 'expected_version': s.version};
}

/// A refusal the page can tell before sending (null: fine).
String? liveSettingsProblem(LiveSettings s, LiveSettingsDraft d) {
  if (s.can('info_fields')) {
    final p = infoFieldsProblem(d.infoFields);
    if (p != null) return p;
  }
  if (d.code == CodeChange.set) {
    final n = d.newCode.trim().length;
    if (n < 3 || n > 32) return t('رمز الدخول لازم يكون من 3 إلى 32 حرف', 'The access code is 3 to 32 characters');
  }
  if (d.startsAt != null && d.endsAt != null && !d.endsAt!.isAfter(d.startsAt!)) {
    return t('موعد النهاية لازم يكون بعد موعد البداية', 'The end must come after the start');
  }
  if (!s.draft && (d.durationMinutes ?? 0) <= 0 && d.endsAt == null) {
    return t('الاختبار المنشور يبي له مدة أو موعد انتهاء', 'A published exam needs a duration or an end time');
  }
  return null;
}

/// Does [body] move the end of the sitting students (shorter or longer)?
bool liveMovesTime(Map<String, dynamic> body) =>
    body.containsKey('duration_minutes') || body.containsKey('ends_at') || body.containsKey('extra_minutes');

/// Is [d] an earlier end than [s] for the students sitting now?
bool liveShortens(LiveSettings s, LiveSettingsDraft d) {
  final dur = (s.durationMinutes != null && d.durationMinutes != null && d.durationMinutes! < s.durationMinutes!) ||
      (s.durationMinutes == null && d.durationMinutes != null);
  final end = (d.endsAt != null && (s.endsAt == null || d.endsAt!.isBefore(s.endsAt!)));
  return dur || end;
}

/// The plain sentences under the Save button: how the changes reach the students (none when nothing changed).
List<String> liveApplyLines(LiveSettings s, LiveSettingsDraft d, Map<String, dynamic> body) {
  if (body.isEmpty) return const [];
  final out = <String>[t('اللي ما بدأ للحين بيشوف الإعدادات الجديدة أول ما يبدأ.', 'Students who have not started get the new settings when they start.')];
  if (s.sitting > 0 && liveMovesTime(body)) {
    out.add(liveShortens(s, d) && d.extraMinutes == 0
        ? t('اللي يختبر الحين ما ينقص وقته فجأة: أقصى نقص يخلي له دقيقتين على الأقل.',
            'Students sitting now are never cut short: an earlier end leaves them at least two minutes.')
        : t('اللي يختبر الحين ياخذ الوقت الإضافي على طول ويتحدّث عدّاده.', 'Students sitting now get the extra time at once; their timer updates.'));
  }
  if (s.sitting > 0 && body.containsKey('passcode')) {
    out.add(t('تغيير رمز الدخول ما يطلّع اللي دخلوا الاختبار.', 'Changing the access code does not stop anyone already in.'));
  }
  if (s.sitting > 0 && (body.containsKey('shuffle_questions') || body.containsKey('shuffle_options'))) {
    out.add(t('ترتيب الأسئلة يتغير للمحاولات الجديدة بس.', 'The new order applies to new attempts only.'));
  }
  if (s.sitting > 0 && body.containsKey('info_fields')) {
    out.add(t('البيانات الجديدة تنطلب من اللي يبدأ بعد الحفظ، وبيانات اللي بدأ تبقى مثل ما هي.',
        'The new details are asked of students who start after saving; what others already wrote stays.'));
  }
  return out;
}

/// Server codes in words (null: unknown, show the server's message).
String? liveSettingsCodeText(String? code) => switch (code) {
      'exam_started' => t('الاختبار بدأ: موعد بدايته ما يتغير، غيّر موعد النهاية أو المدة', 'The exam has started: change its end or duration instead of its start'),
      'exam_closed' => t('الاختبار مغلق: تُعدَّل إعدادات النتائج فقط', 'The exam is closed: only its results settings change'),
      'exam_archived' => t('ما تقدر تعدّل اختبار مؤرشف', 'An archived exam cannot be edited'),
      'stale_version' => t('انعدّل الاختبار من جهاز ثاني، حدّث الصفحة', 'The exam was changed elsewhere: reload the page'),
      'ends_in_past' => t('موعد النهاية راح: اختر موعد بعده', 'That end time has passed: pick a later one'),
      'bad_window' => t('موعد النهاية لازم يكون بعد موعد البداية', 'The end must come after the start'),
      'bad_minutes' => t('الوقت الإضافي لازم يكون من 1 إلى 600 دقيقة', 'Extra time is 1 to 600 minutes'),
      'bad_passcode' => t('رمز الدخول لازم يكون من 3 إلى 32 حرف', 'The access code is 3 to 32 characters'),
      'bad_attempts' => t('عدد المحاولات من 1 إلى 100، أو 0 لمحاولات غير محدودة', 'Attempts: 1 to 100, or 0 for unlimited'),
      'bad_duration' => t('المدة بالدقائق لازم تكون أكبر من صفر', 'The duration must be positive'),
      'duration_required' => t('الاختبار المنشور يبي له مدة أو موعد انتهاء', 'A published exam needs a duration or an end time'),
      'answers_key_needs_end' => t('إظهار الإجابات النموذجية بعد التسليم على طول يبي له موعد انتهاء', 'Showing the answer key right after submitting needs an end time'),
      'live_field_unknown' => t('هذي الإعدادات ما تتعدّل من هنا', 'These settings are not changed here'),
      'bad_info_fields' => infoFieldsCodeText(code),
      null => null,
      _ => examPolicyCodeText(code),
    };

String liveSettingsError(EngineResult r) =>
    liveSettingsCodeText(r.code) ?? (r.message.isNotEmpty ? r.message : t('ما قدرنا نحفظ الإعدادات، جرّب مرة ثانية', 'The settings could not be saved: try again'));

/// The calls (injectable for tests).
class ExamLiveSettingsApi {
  ExamLiveSettingsApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = ExamEngineApi.base;

  Future<EngineResult> load(int examId) => engineCall(() => _api.get('$base/exams/$examId/live-settings'));
  Future<EngineResult> save(int examId, Map<String, dynamic> body) => engineCall(() => _api.put('$base/exams/$examId/live-settings', body: body));
}

/// The sitting's side: the event that says this attempt's clock moved.
bool isExamSettingsEventFor(Map<String, dynamic> data, int attemptId) =>
    '${data['kind']}' == kExamSettingsEventKind && asInt(data['id']) == attemptId;
