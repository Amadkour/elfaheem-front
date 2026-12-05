// lib/features/courses/student/student_course_facts.dart — what a student's course card says beyond the course
// itself, read from the home payload already on the device (GET /me/home, MeHomeService): no request of its own.
//
//   studentNextLessonOf(c)   the next lesson's name (`courses_progress[].next_lecture`), null when unknown
//   studentLiveToday(c)      a class of this course is still to come or running today
//   studentLessonsLabel(n)   "24 lessons" / "٢٤ درس" (a student never reads "جلسة", RULES §1.8)
library;

import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;

/// The next lesson of [c] from the home payload; null when the home has not loaded or does not know.
String? studentNextLessonOf(CourseModel c) {
  final id = int.tryParse('${c.id}');
  final x = MeHomeService.instance.home?.coursesProgress.where((p) => p.courseId == id).firstOrNull;
  final name = x?.nextLecture?.name.trim() ?? '';
  return name.isEmpty ? null : name;
}

/// Whether a class of [c] is still to come or running today (the cover's "Live today").
bool studentLiveToday(CourseModel c, [DateTime? nowUtc]) {
  final id = int.tryParse('${c.id}');
  final now = nowUtc ?? DateTime.now().toUtc();
  final today = MeHomeService.instance.home?.today ?? const [];
  return today.any((e) => e.courseId == id && !e.declined && e.source != 'exam' && e.end.isAfter(now));
}

/// "24 lessons" / "٢٤ درس".
String studentLessonsLabel(int n) => countText(n,
    ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درس', en1: '1 lesson', en: '{n} lessons');

