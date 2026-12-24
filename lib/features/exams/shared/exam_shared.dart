// One exam shared by several courses (SHARED_EXAM_PLAN): the pure side. The exam dict's `course_ids` / `shared`,
// the extras' links, the body of `PUT /exams/{id}/courses`, the words of every refusal and the kill switch.
// The widgets are in exam_shared_parts.dart; both take plain values.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;

/// The Super Admin's switch (`exam.shared_courses`); switched off, the UI hides and the server refuses edits.
const kExamSharedCoursesKey = 'exam.shared_courses';

/// The most courses one exam can be linked to (422 `too_many_courses` above it).
const kExamSharedMaxCourses = 20;

/// Quiet answer: false when the switch is off (use it to hide the UI).
bool examSharedCoursesOn() => !AppConfig.disableList.contains(kExamSharedCoursesKey);

/// False (after a notice) when the switch is off: an action reached another way stops here.
bool examSharedCoursesAllowed() {
  if (examSharedCoursesOn()) return true;
  showAppNotice(t('اختبار الدورات المشتركة موقّف حاليًا من إدارة المنصة', 'Shared exams are switched off by the platform right now'), error: true);
  return false;
}

/// One course of a shared exam; [home] is the exam's own course.
class SharedCourse {
  const SharedCourse({required this.id, required this.title, this.home = false});

  final int id;
  final String title;
  final bool home;

  @override
  bool operator ==(Object other) => other is SharedCourse && other.id == id && other.title == title && other.home == home;

  @override
  int get hashCode => Object.hash(id, title, home);
}

/// What an exam dict (or a student item, or an `exam-links` item) says about sharing.
class SharedInfo {
  const SharedInfo({this.courseIds = const [], this.shared = false, this.sharedCount = 0, this.courses = const []});

  /// `[home, …extras]`; empty when the payload has none (a student item, an older server).
  final List<int> courseIds;
  final bool shared;

  /// How many courses in all (a student sees only their own titles in [courses], so this can be larger).
  final int sharedCount;
  final List<SharedCourse> courses;

  int? get homeId => courseIds.isEmpty ? null : courseIds.first;

  /// Courses to show: the total when the server counted, else the ids it listed, else the titles it sent.
  int get total {
    if (sharedCount > 0) return sharedCount;
    if (courseIds.isNotEmpty) return courseIds.length;
    return courses.length;
  }

  /// Titles the person may see, the home course first.
  List<SharedCourse> get ordered {
    final list = [...courses];
    list.sort((a, b) => (b.home ? 1 : 0) - (a.home ? 1 : 0));
    return list;
  }

  /// Courses the person cannot see by name (a student's other courses).
  int get hidden => total > courses.length ? total - courses.length : 0;
}

/// Reads `course_ids`, `shared`, `shared_count`, `courses: [{id, title, home?}]`; tolerant of every shape
/// (a missing key means "not shared").
SharedInfo parseSharedInfo(Map<String, dynamic>? j) {
  if (j == null) return const SharedInfo();
  final raw = j['course_ids'];
  final ids = raw is List ? [for (final v in raw) if (v != null) asInt(v)] : <int>[];
  final count = j['shared_count'] == null ? 0 : asInt(j['shared_count']);
  final listed = ids.isNotEmpty ? ids.first : null;
  final courses = <SharedCourse>[
    for (final m in asMapList(j['courses']))
      if (m['id'] != null)
        SharedCourse(
          id: asInt(m['id']),
          title: (m['title'] ?? '').toString(),
          home: m['home'] == true || (m['home'] == null && listed != null && asInt(m['id']) == listed),
        ),
  ];
  final shared = j['shared'] == true || ids.length > 1 || count > 1;
  return SharedInfo(courseIds: ids, shared: shared, sharedCount: count, courses: courses);
}

/// The body of `PUT /exams/{id}/courses`: the home course first, then the extras (no duplicates, at most
/// [kExamSharedMaxCourses]). [links] is `{course_id, session_id?, gates_next?, shown?}` per extra; a null value is left
/// out. [homeShown] is whether the home course's page shows the exam (D-2460; null = unchanged).
Map<String, dynamic> sharedCoursesBody({
  required int homeId,
  required Iterable<int> extraIds,
  List<Map<String, dynamic>>? links,
  bool confirmUnlink = false,
  int? expectedVersion,
  bool? homeShown,
}) {
  final ids = <int>[homeId];
  for (final id in extraIds) {
    if (!ids.contains(id)) ids.add(id);
  }
  return {
    'course_ids': ids.take(kExamSharedMaxCourses).toList(),
    if (links != null) 'links': [for (final l in links) {for (final e in l.entries) if (e.value != null) e.key: e.value}],
    if (confirmUnlink) 'confirm_unlink': true,
    if (expectedVersion != null) 'expected_version': expectedVersion,
    if (homeShown != null) 'home_shown': homeShown,
  };
}

/// The new selection after a tick: the home course never leaves, and the cap holds (false = at the cap, refused).
({Set<int> ids, bool atCap}) toggleSharedCourse(Set<int> current, int homeId, int id,
    {int max = kExamSharedMaxCourses, bool lockHome = true}) {
  if (lockHome && id == homeId) return (ids: {...current, homeId}, atCap: false);
  final next = lockHome ? {...current, homeId} : {...current};
  if (next.contains(id)) {
    if (next.length == 1) return (ids: next, atCap: false);     // an exam keeps one course at least
    next.remove(id);
    return (ids: next, atCap: false);
  }
  if (next.length >= max) return (ids: next, atCap: true);
  next.add(id);
  return (ids: next, atCap: false);
}

/// Words of every refusal of the shared-exam routes (ar + en); null for a code this feature does not own.
String? examSharedCodeText(String? code) => switch (code) {
  'bad_course_ids' => t('قائمة الدورات مو صحيحة', 'The course list is not valid'),
  'shared_needs_course' => t('الاختبار المشترك لازم له دورة أساسية', 'A shared exam needs a home course'),
  'too_many_courses' => t('الحد الأقصى $kExamSharedMaxCourses دورة لكل اختبار', 'An exam can be on $kExamSharedMaxCourses courses at most'),
  'shared_no_entry' => t('اختبار القبول ما يصير مشترك بين دورات.', 'An entry exam cannot be shared between courses.'),   // older servers
  'shared_online_only' => t('الاختبار الورقي ما ينشارك بين دورات، المشاركة بس للاختبارات اللي على الإنترنت', 'Paper exams cannot be shared; only online exams can'),
  'course_not_in_org' => t('وحدة من الدورات مو في نفس مساحة الاختبار', 'One of the courses is not in the exam\'s own space'),
  'shared_course_in_progress' => t('الدورة بدأت خلاص وما تنضاف الحين', 'The course has already started and cannot be added now'),
  'shared_course_has_attempts' => t('طلاب هذي الدورة عندهم محاولات في الاختبار', 'Students of this course already have attempts'),
  'shared_course_rights' => t('لازم يكون عندك صلاحية على كل الدورات المربوطة بالاختبار', 'You need rights on every course linked to the exam'),
  'shared_home_locked' => t('ما تتغير الدورة الأساسية والاختبار مشترك', 'The home course cannot change while the exam is shared'),
  'course_required' => t('اختر دورة عشان تشوف المحاولات', 'Pick a course to see the attempts'),
  'course_not_linked' => t('هذي الدورة مو مربوطة بالاختبار', 'This course is not linked to the exam'),
  _ => null,
};

/// The count line «{n} دورات» of the hub row and the chip's sheet.
String sharedCoursesCount(int n) => countText(n, ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة', en1: '1 course', en: '{n} courses');

/// The sheet's title «اختبار مشترك بين {n} دورات».
String sharedSheetTitle(int n) => countText(n,
    ar1: 'اختبار مشترك بين دورة واحدة', ar2: 'اختبار مشترك بين دورتين', arFew: 'اختبار مشترك بين {n} دورات', arMany: 'اختبار مشترك بين {n} دورة',
    en1: 'Shared across 1 course', en: 'Shared across {n} courses');
