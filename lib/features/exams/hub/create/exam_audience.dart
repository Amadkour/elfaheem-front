// The "New exam" wizard, multi-course round (D-2463), pure part: where the exam shows (the «الظهور» step), who may
// take it, what it is for, and the invitations. No widget and no call lives here; the widgets are in
// exam_audience_step.dart. The server's side is D-2460 / D-2461 (`settings.audience`, `settings.purpose`,
// `settings.home_shown`, the links' `shown`, `POST /exams/{id}/audience/students`).
library;

import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// The Super Admin's switch of invitations to people without an account (`exam.guest_invites`).
const kExamGuestInvitesKey = 'exam.guest_invites';

/// Where the exam shows inside the course pages' «الاختبارات» tab (it always shows in the student's Exams section).
enum ExamVisibility { all, some, none }

/// Who may take the exam.
enum AudienceKind { all, course, group, students }

/// What the exam is for: nothing in particular, the course's entry exam, or its final exam.
enum ExamPurpose { none, entry, finalExam }

/// A student picked by name (the teacher sees only what the course roster already shows them).
class AudienceStudent {
  const AudienceStudent({required this.id, required this.name, this.hint});
  final int id;
  final String name;

  /// What tells two people of the same name apart (@username, a masked email).
  final String? hint;

  @override
  bool operator ==(Object other) => other is AudienceStudent && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Who may take the exam (`settings.audience`).
class ExamAudience {
  AudienceKind kind = AudienceKind.all;
  int? courseId;
  int? groupNo;
  String? groupLabel;
  final List<AudienceStudent> students = [];

  /// People without an account, invited by email (`exam.guest_invites`).
  final List<String> emails = [];

  /// The choice can be saved: a course for "one course", a course and a group for "a group", someone for "students".
  bool get ready => switch (kind) {
        AudienceKind.all => true,
        AudienceKind.course => courseId != null,
        AudienceKind.group => courseId != null && groupNo != null,
        AudienceKind.students => students.isNotEmpty || emails.isNotEmpty,
      };

  /// `settings.audience`; the guests' emails travel through the audience route, not here.
  Map<String, dynamic> toJson() => switch (kind) {
        AudienceKind.all => {'kind': 'all'},
        AudienceKind.course => {'kind': 'course', 'course_id': courseId},
        AudienceKind.group => {'kind': 'group', 'course_id': courseId, 'group_no': groupNo},
        AudienceKind.students => {'kind': 'students', 'user_ids': [for (final s in students) s.id]},
      };

  /// Keeps the choice inside the exam's courses ([courseIds], home first); a course that left falls back to "all".
  void fit(List<int> courseIds) {
    if ((kind == AudienceKind.course || kind == AudienceKind.group) && !courseIds.contains(courseId)) {
      kind = AudienceKind.all;
      courseId = null;
      groupNo = null;
      groupLabel = null;
    }
    if (kind == AudienceKind.course && courseIds.length < 2) kind = AudienceKind.all;
  }
}

/// A plain email check, the same as the identity inputs use for a hint (the server checks again).
bool looksLikeEmail(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());

String visibilityLabel(ExamVisibility v) => switch (v) {
      ExamVisibility.all => t('في كل الدورات المختارة', 'In every chosen course'),
      ExamVisibility.some => t('في دورات محددة', 'In some courses'),
      ExamVisibility.none => t('لا يظهر في صفحات الدورات', 'Not on the course pages'),
    };

String visibilityHint(ExamVisibility v) => switch (v) {
      ExamVisibility.all => t('يظهر في تبويب «الاختبارات» بصفحة كل دورة', 'It shows in the Exams tab of each course page'),
      ExamVisibility.some => t('تختار الدورات التي يظهر في صفحاتها', 'You pick the courses whose pages show it'),
      ExamVisibility.none => t('يجده الطلاب في قسم «الاختبارات» فقط', 'Students find it in their Exams section only'),
    };

String audienceLabel(AudienceKind k) => switch (k) {
      AudienceKind.all => t('كل طلاب الدورات المختارة', 'Every student of the chosen courses'),
      AudienceKind.course => t('طلاب دورة واحدة', 'The students of one course'),
      AudienceKind.group => t('مجموعة من دورة', 'A group of a course'),
      AudienceKind.students => t('طلاب محددون', 'Specific students'),
    };

String purposeLabel(ExamPurpose p) => switch (p) {
      ExamPurpose.none => t('بدون', 'None'),
      ExamPurpose.entry => t('بداية دورة', 'Course start'),
      ExamPurpose.finalExam => t('نهاية دورة', 'Course end'),
    };

String purposeHint(ExamPurpose p, {required bool shared}) => switch (p) {
      ExamPurpose.none => t('اختبار عادي', 'A regular exam'),
      ExamPurpose.entry => shared
          ? t('تبقى كل دورة من الدورات المختارة مغلقة حتى ينجح الطالب فيه', 'Each chosen course stays locked until the student passes it')
          : t('تبقى الدورة مغلقة حتى ينجح الطالب فيه', 'The course stays locked until the student passes it'),
      ExamPurpose.finalExam => t('يُؤدّى في ختام الدورة، ويمكن أن يمنح شهادة', 'Taken at the end of the course; it can award a certificate'),
    };

/// `settings.purpose`.
String purposeWire(ExamPurpose p) => switch (p) {
      ExamPurpose.none => 'none',
      ExamPurpose.entry => 'entry',
      ExamPurpose.finalExam => 'final',
    };

String invitedCountText(int n) => countText(n,
    ar1: 'دعوة واحدة', ar2: 'دعوتان', arFew: '{n} دعوات', arMany: '{n} دعوة', en1: '1 invitation', en: '{n} invitations');

String moreAddressesText(int n) => countText(n,
    ar1: 'وعنوان واحد آخر', ar2: 'وعنوانان آخران', arFew: 'و{n} عناوين أخرى', arMany: 'و{n} عنوانًا آخر', en1: 'and 1 more address', en: 'and {n} more addresses');

String audienceStudentsCount(int n) => countText(n,
    ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

/// Words of the audience / access-code refusals (ar + en); null for a code this round does not own.
String? examAudienceCodeText(String? code) => switch (code) {
      'bad_audience' => t('اختيار «من يؤدي الاختبار» غير صحيح', 'The "who can take it" choice is not valid'),
      'bad_purpose' => t('غرض الاختبار غير صحيح', 'The exam purpose is not valid'),
      'not_eligible' => t('هذا الاختبار غير متاح لك', 'This exam is not open to you'),
      'access_code_required' => t('أدخل رمز الدخول لبدء الاختبار', 'Enter the access code to start the exam'),
      'access_code_invalid' => t('رمز الدخول غير صحيح', 'The access code is not correct'),
      'entry_exam_exists' => t('لإحدى الدورات المختارة اختبار بداية منشور بالفعل', 'One of the chosen courses already has a published entry exam'),
      _ => null,
    };
