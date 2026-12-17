// lib/features/courses/projects/prj_texts.dart — every sentence of the course projects that is not a screen's own copy:
// the server's error codes (ar / en), the state pills, the requirement kinds and the workspace kinds. Inline
// `t(ar, en)` like the org screens; the codes are the contract's (D:/platform/PROJECTS_CONTRACT.md, ../back
// features/courses/projects/texts.py). F6 chains [prjErrorText] into `apiErrorText`.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail, featureDisabledText;

import 'prj_models.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The codes this module can answer (the test checks each has a sentence in both languages).
const kPrjErrorCodes = <String>[
  'project_locked',
  'feature_disabled',
  'not_found',
  'course_forbidden',
  'not_grader',
  'course_closed',
  'stale_version',
  'file_changed',
  'bad_status',
  'invalid',
  'invalid_requirement',
  'deadline_passed',
  'team_too_small',
  'team_full',
  'team_locked',
  'member_locked',
  'join_code_invalid',
  'too_many_attempts',
  'nothing_to_submit',
  'already_graded',
  'has_submissions',
  'runner_busy',
  'run_rate_limited',
  'file_too_large',
  'file_type',
  'quota_exceeded',
  'not_implemented',
  'runner_unavailable',
  'not_in_team',
];

/// The sentence for a project error [code], or null when it is not one of ours (the caller falls back to the server's
/// message). [d] is the `detail` map (`message`, `message_en`, `field`, `current` …).
String? prjErrorText(String? code, [Map<String, dynamic> d = const {}]) => switch (code) {
      'project_locked' => _t('هذا المشروع لم يُفتح لك بعد — أنجز المطلوب أولًا', 'This project is not open to you yet — finish what it asks first'),
      'feature_disabled' => featureDisabledText('${d['feature'] ?? ''}'.isEmpty ? null : '${d['feature']}'),
      'not_found' => _t('المشروع غير موجود أو أُزيل', 'This project does not exist or was removed'),
      'course_forbidden' => _t('لا تملك صلاحية الاطلاع على مشاريع هذه الدورة', 'You do not have access to this course\'s projects'),
      'not_grader' => _t('ليست لديك صلاحية التصحيح في هذه الدورة', 'You are not allowed to grade in this course'),
      'course_closed' => _t('الدورة مغلقة: يمكنك القراءة فقط', 'The course is closed: read-only'),
      'stale_version' =>
        _t('عدّل أحدٌ آخر هذا الأمر قبلك — أُعيد تحميله، راجعه ثم احفظ من جديد', 'Someone else changed this before you — it was reloaded, review it and save again'),
      'file_changed' => _t('تغيّر هذا الملف من زميل في الفريق — اختر النسخة التي تُبقيها', 'A teammate changed this file — choose which copy to keep'),
      'bad_status' => _t('لا يمكن هذا الإجراء في الحالة الحالية للمشروع', 'This action is not possible in the project\'s current state'),
      'invalid' => _invalid(d),
      'invalid_requirement' =>
        _t('أحد شروط الفتح لا يخص هذه الدورة — اختر اختبارًا أو درسًا منها', 'One of the opening conditions is not from this course — pick an exam or lesson of it'),
      'deadline_passed' => _t('انتهى موعد التسليم', 'The deadline has passed'),
      'team_too_small' => _t('فريقك أصغر من الحد الأدنى — أضف زملاء قبل التسليم', 'Your team is smaller than the minimum — add teammates before submitting'),
      'team_full' => _t('هذا الفريق مكتمل', 'This team is full'),
      'team_locked' => _t('الفرق مغلقة الآن، ولا يمكن تغيير الأعضاء', 'Teams are locked, members can no longer change'),
      'member_locked' => _t('لا يمكن تغيير أعضاء الفريق بعد التسليم', 'Team members cannot change after a submission'),
      'join_code_invalid' => _t('رمز الانضمام غير صحيح', 'That join code is not right'),
      'too_many_attempts' => _t('محاولات كثيرة خاطئة — انتظر قليلًا ثم أعد المحاولة', 'Too many wrong attempts — wait a little and try again'),
      'nothing_to_submit' => _t('لا يوجد ما تُسلّمه بعد — أضف ملفًا أو اكتب في مساحة العمل', 'There is nothing to submit yet — add a file or write in the workspace'),
      'already_graded' => _t('نُشرت درجة هذا التسليم، ولا يمكن تسليم آخر إلا إذا أعاده المعلم للتعديل', 'This submission is graded; a new one is possible only if the teacher sends it back'),
      'has_submissions' => _t('لا يمكن هذا بعد أن سلّم الطلاب — أرشِف المشروع بدلًا من ذلك', 'This is not possible once students have submitted — archive the project instead'),
      'runner_busy' => _t('خادم التشغيل مشغول الآن — أعد المحاولة بعد لحظات', 'The runner is busy right now — try again in a moment'),
      'run_rate_limited' => _t('شغّلت كثيرًا في وقت قصير — انتظر قليلًا', 'You ran too many times in a short while — wait a little'),
      'file_too_large' => _t('الملف أكبر من الحد المسموح', 'The file is larger than allowed'),
      'file_type' => _t('نوع الملف غير مسموح به', 'This file type is not allowed'),
      'quota_exceeded' => _t('امتلأت مساحة التخزين المخصصة للمشروع', 'The project\'s storage space is full'),
      'not_implemented' => _t('هذه الخاصية لم تُفعَّل بعد', 'This feature is not switched on yet'),
      'runner_unavailable' => _t('التشغيل غير متاح الآن — احفظ عملك وجرّب لاحقًا', 'Running is not available right now — keep your work and try later'),
      'not_in_team' => _t('انضم إلى فريق أولًا لتفتح مساحة العمل', 'Join a team first to open the workspace'),
      _ => null,
    };

String _invalid(Map<String, dynamic> d) {
  final m = AppConfig.lang == 'ar' ? '${d['message'] ?? ''}' : '${d['message_en'] ?? d['message'] ?? ''}';
  return m.trim().isNotEmpty ? m.trim() : _t('إحدى القيم غير صحيحة — راجع الحقول', 'One of the values is not valid — check the fields');
}

/// Codes other features answer too (their own sentence, or a generic one, wins outside the projects).
const _kSharedCodes = {'feature_disabled', 'not_found', 'course_forbidden', 'course_closed', 'bad_status', 'invalid', 'too_many_attempts', 'file_too_large', 'file_type', 'not_implemented'};

/// What `apiErrorText` chains in (D-2760): only the codes that belong to the projects alone, so a generic code from
/// another screen keeps its own text. A project screen reads [prjErrorMessage], which knows the shared ones too.
String? courseProjectErrorText(ApiException e) {
  final code = e.code;
  if (code == null || !kPrjErrorCodes.contains(code) || _kSharedCodes.contains(code)) return null;
  return prjErrorText(code, apiErrorDetail(e));
}

/// The sentence for [e]: ours, else the server's own message.
String prjErrorMessage(ApiException e) => prjErrorText(e.code, apiErrorDetail(e)) ?? e.message;

/// The submit button's reason when `can_submit` is false (`submit_block`).
String? prjSubmitBlockText(String? code) => switch (code) {
      null || '' => null,
      'deadline_passed' => _t('انتهى موعد التسليم', 'The deadline has passed'),
      'team_too_small' => _t('أكمل فريقك أولًا', 'Complete your team first'),
      'nothing_to_submit' => _t('أضف عملك أولًا', 'Add your work first'),
      'already_graded' => _t('نُشرت درجتك', 'Your grade is published'),
      'team_locked' => _t('الفريق مغلق', 'The team is locked'),
      'course_closed' => _t('الدورة مغلقة', 'The course is closed'),
      _ => prjErrorText(code),
    };

/// The warning a team save can carry.
String? prjTeamWarningText(String? code) => switch (code) {
      'membership_after_submission' =>
        _t('تغيّر أعضاء الفريق بعد التسليم — راجع الدرجات', 'The team\'s members changed after the submission — review the grades'),
      _ => null,
    };

// ── labels ───────────────────────────────────────────────────────────────────

String prjStateLabel(PrjState s) => switch (s) {
      PrjState.notSubmitted => _t('لم يُسلَّم', 'Not submitted'),
      PrjState.submitted => _t('سُلِّم', 'Submitted'),
      PrjState.returned => _t('أُعيد للتعديل', 'Sent back for edits'),
      PrjState.graded => _t('صُحِّح', 'Graded'),
    };

/// «الدرجة 18 من 20».
String prjGradeLabel(double got, double max) => _t('الدرجة ${prjNum(got)} من ${prjNum(max)}', 'Grade ${prjNum(got)} of ${prjNum(max)}');

String prjTeamStatusLabel(PrjTeamStatus s) => switch (s) {
      PrjTeamStatus.notSubmitted => _t('لم يُسلّم', 'Not submitted'),
      PrjTeamStatus.submitted => _t('بانتظار التصحيح', 'Awaiting grading'),
      PrjTeamStatus.returned => _t('أُعيد للتعديل', 'Sent back'),
      PrjTeamStatus.graded => _t('صُحِّح، لم تُنشر الدرجة', 'Graded, not published'),
      PrjTeamStatus.published => _t('نُشرت الدرجة', 'Grade published'),
    };

String prjGradeStateLabel(PrjGradeState s) => switch (s) {
      PrjGradeState.awaiting => _t('بانتظار التصحيح', 'Awaiting grading'),
      PrjGradeState.returned => _t('أُعيد للتعديل', 'Sent back'),
      PrjGradeState.graded => _t('صُحِّح', 'Graded'),
      PrjGradeState.published => _t('منشور', 'Published'),
      PrjGradeState.notSubmitted => _t('لم يُسلّم', 'Not submitted'),
    };

String prjStatusLabel(PrjStatus s) => switch (s) {
      PrjStatus.draft => _t('مسودة', 'Draft'),
      PrjStatus.published => _t('منشور', 'Published'),
      PrjStatus.closed => _t('مغلق', 'Closed'),
      PrjStatus.archived => _t('مؤرشف', 'Archived'),
    };

String prjModeLabel(PrjMode m) => m == PrjMode.group ? _t('جماعي', 'Group') : _t('فردي', 'Individual');

String prjFormationLabel(PrjTeamFormation f) => switch (f) {
      PrjTeamFormation.teacher => _t('يكوّنها المعلم', 'The teacher forms them'),
      PrjTeamFormation.self => _t('الطلاب يكوّنونها برمز', 'Students form them with a code'),
      PrjTeamFormation.random => _t('عشوائيًا', 'Randomly'),
    };

String prjLatePolicyLabel(PrjLatePolicy p) => switch (p) {
      PrjLatePolicy.none => _t('لا يُقبل بعد الموعد', 'Nothing after the deadline'),
      PrjLatePolicy.accept => _t('يُقبل بعد الموعد', 'Accepted after the deadline'),
      PrjLatePolicy.penalty => _t('يُقبل مع خصم', 'Accepted with a penalty'),
    };

String prjKindLabel(String kind) => switch (kind) {
      'python' => _t('بايثون', 'Python'),
      'cpp' => _t('سي++', 'C++'),
      'document' => _t('مستند', 'Document'),
      'files' => _t('ملفات', 'Files'),
      _ => kind,
    };

String prjRequirementKindLabel(PrjRequirementKind k) => switch (k) {
      PrjRequirementKind.examFinished => _t('إنهاء اختبار', 'Finish an exam'),
      PrjRequirementKind.examPassed => _t('اجتياز اختبار', 'Pass an exam'),
      PrjRequirementKind.sessionCompleted => _t('إنهاء درس', 'Finish a lesson'),
      PrjRequirementKind.materialCompleted => _t('إكمال مادة', 'Complete a material'),
      PrjRequirementKind.opensAt => _t('موعد الفتح', 'Opening time'),
    };

/// «١ من ٢» for a locked card (digits follow the app's setting through the caller's formatter; plain here).
String prjUnlockedOf(int done, int total) => _t('$done من $total', '$done of $total');

String prjLateDaysLabel(int days) => days <= 0
    ? ''
    : AppConfig.lang == 'ar'
        ? (days == 1 ? 'متأخر يومًا' : days == 2 ? 'متأخر يومين' : days <= 10 ? 'متأخر $days أيام' : 'متأخر $days يومًا')
        : (days == 1 ? '1 day late' : '$days days late');

/// A grade number without a trailing `.0`.
String prjNum(num v) {
  final d = v.toDouble();
  if (d == d.roundToDouble()) return d.toInt().toString();
  var s = d.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}
