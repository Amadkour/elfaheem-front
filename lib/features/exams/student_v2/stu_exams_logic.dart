// The student's exams list, pure (exams redesign S01): what a row of `GET /student/exams/all` means to the student.
//
//   StuExam             one exam: an engine item (with the timetable slot it was made from, when there is one) or a slot
//                       of a published exam timetable that has no engine exam; its group, its facts, its last result
//   ExamSlot            one exam of `GET /org/public/me/exams` (rooms, seat when the server names it)
//   mergeStuExams       both lists as one: a slot is attached to the engine exam made from it, never listed twice
//   StuExamGroups       open now · upcoming · finished (with results newest first, as the server ordered them)
//   stuWhen / stuIn     "Thursday 9:00 AM" · "22 minutes"
//
// The server's `bucket` says open | upcoming | recent. Two kinds of "recent" are still ahead for the student and are
// moved: an exam sat on paper in class that is not over, and one the teacher paused.
//
// Tests: test/org/stu_exams_logic_test.dart.
library;

import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show PauseState;
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart' show examListPause;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examOpensAt, examParseUtc;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart' show ProctorBrief;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// Whether the list offers a start (or a new attempt) of [exam] now: the server's `can_start`, never on paper, never
/// before the window opens (an older server without `start_block` said can_start true there).
bool engineExamStartable(Map<String, dynamic> exam, {DateTime? now}) =>
    exam['can_start'] == true && exam['paper_only'] != true && examOpensAt(exam, now: now) == null;

enum StuExamGroup { open, upcoming, finished }

String _courseName(Map<String, dynamic> raw, String lang) {
  final c = asMap(raw['course']);
  final ar = '${c['name_ar'] ?? ''}'.trim(), en = '${c['name_en'] ?? ''}'.trim();
  return lang == 'ar' ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
}

String _rooms(Map<String, dynamic> raw) => [for (final r in asMapList(raw['rooms'])) if ('${r['name'] ?? ''}'.trim().isNotEmpty) '${r['name']}'.trim()].join(xw('xw_comma'));

/// One exam of the organization's published timetable the student sits.
class ExamSlot {
  ExamSlot(this.raw);
  final Map<String, dynamic> raw;

  int get id => asInt(raw['id']);
  DateTime? get start => examParseUtc(raw['starts_at']);
  DateTime? get end => examParseUtc(raw['ends_at']);

  String courseName(String lang) => _courseName(raw, lang);
  String get rooms => _rooms(raw);

  /// The seat, when the timetable names one.
  String get seat => '${raw['seat'] ?? raw['seat_number'] ?? ''}'.trim();

  static List<ExamSlot> parse(Object? reply) =>
      [for (final x in asMapList(asMap(reply)['items'])) if ('${x['role'] ?? 'student'}' == 'student') ExamSlot(x)].where((s) => s.start != null).toList();
}

class StuExam {
  const StuExam({this.raw, this.slot}) : assert(raw != null || slot != null);

  /// The engine's item; null for a timetable exam without one.
  final Map<String, dynamic>? raw;
  final ExamSlot? slot;

  Map<String, dynamic> get _r => raw ?? const {};
  bool get engine => raw != null;
  int get id => asInt(_r['id']);
  String get key => engine ? 'e$id' : 's${slot!.id}';
  String title(String lang) => engine ? '${_r['title'] ?? ''}' : slot!.courseName(lang);

  /// The course of mine it shows through (null: an organization-wide or an invited exam).
  int? get courseId {
    final v = engine ? (_r.containsKey('my_course_id') ? _r['my_course_id'] : _r['course_id']) : slot!.raw['course_id'];
    return v == null ? null : asInt(v);
  }

  /// The course, the teacher, the seat and the rooms as the exam's own row names them (D-2847); '' on an older server: the
  /// course and the teacher then come from the caller's courses, the place from the timetable slot.
  String courseName(String lang) => _courseName(_r, lang);
  String get teacher => '${_r['teacher_name'] ?? ''}'.trim();
  String get seat {
    final s = '${_r['seat'] ?? ''}'.trim();
    return s.isNotEmpty ? s : slot?.seat ?? '';
  }

  String get rooms {
    final s = _rooms(_r);
    return s.isNotEmpty ? s : slot?.rooms ?? '';
  }

  bool get paper => _r['paper_only'] == true;
  bool get sitting => _r['open_attempt_id'] != null && !paper;
  bool startable(DateTime now) => engine && engineExamStartable(_r, now: now);
  DateTime? get endsAt => engine ? (examParseUtc(_r['ends_at']) ?? slot?.end) : slot!.end;

  /// The server says it has not opened: it decides, whatever this device's clock reads.
  bool get notOpen => asMap(_r['start_block'])['code'] == 'exam_not_started';

  /// When it opens: told only while it is still closed.
  DateTime? opensAt(DateTime now) {
    if (notOpen) return examOpensAt(_r, now: now);
    final at = engine ? (examOpensAt(_r, now: now) ?? examParseUtc(_r['opens_at']) ?? (paper ? examParseUtc(_r['starts_at']) ?? slot?.start : null)) : slot!.start;
    return at != null && at.isAfter(now) ? at : null;
  }

  int get minutes {
    final d = asInt(_r['duration_minutes']);
    if (d > 0 || slot == null || slot!.end == null) return d;
    return engine ? d : slot!.end!.difference(slot!.start!).inMinutes;
  }

  /// How many questions, when the server says (the offline package always knows).
  int get questions {
    for (final v in [_r['question_count'], _r['questions_count'], asMap(_r['offline_package'])['questions']]) {
      if (v is num && v > 0) return v.toInt();
    }
    return 0;
  }

  int get used => asInt(_r['attempts_used']);
  int get allowed => asInt(_r['attempts_allowed']);
  PauseState? get paused => examListPause(_r);
  ProctorBrief get brief => ProctorBrief.fromItem(_r);
  bool get proctored => brief.any;
  bool? get deviceReady => _r['device_ready'] is bool ? _r['device_ready'] as bool : null;
  bool get offline => _r['offline'] == true;
  List<Map<String, dynamic>> get results => asMapList(_r['results']);
  Map<String, dynamic>? get last => results.isEmpty ? null : results.last;
  bool get keyOut => last?['visible'] == true && (last?['key_sent_at'] != null || last?['results_view'] == 'answers_key');

  StuExamGroup group(DateTime now) {
    if (!engine) return slot!.end != null && !slot!.end!.isAfter(now) ? StuExamGroup.finished : StuExamGroup.upcoming;
    if (sitting) return StuExamGroup.open;
    final over = _r['status'] == 'closed' || (endsAt != null && !endsAt!.isAfter(now));
    // a second attempt is offered on the result's card: an exam already handed in never asks to be "started" again
    if (results.isNotEmpty) return StuExamGroup.finished;
    if (startable(now)) return StuExamGroup.open;
    if (over) return StuExamGroup.finished;
    if (notOpen || opensAt(now) != null || paper || paused != null || '${asMap(_r['start_block'])['code'] ?? ''}' == 'exam_paused') return StuExamGroup.upcoming;
    return StuExamGroup.finished;
  }
}

/// [slots] on the engine exams made from them (`slot_id`), and the others as exams of their own.
List<StuExam> mergeStuExams(List<Map<String, dynamic>> items, [List<ExamSlot> slots = const []]) {
  final byId = {for (final s in slots) s.id: s};
  final out = <StuExam>[];
  for (final e in items) {
    final sid = e['slot_id'] == null ? null : asInt(e['slot_id']);
    out.add(StuExam(raw: e, slot: sid == null ? null : byId.remove(sid)));
  }
  return [...out, for (final s in byId.values) StuExam(slot: s)];
}

class StuExamGroups {
  StuExamGroups._(this.open, this.upcoming, this.finished);

  factory StuExamGroups.of(List<StuExam> all, DateTime now, {int? courseId}) {
    final open = <StuExam>[], upcoming = <StuExam>[], finished = <StuExam>[];
    for (final e in all) {
      if (courseId != null && e.courseId != courseId) continue;
      switch (e.group(now)) {
        case StuExamGroup.open:
          open.add(e);
        case StuExamGroup.upcoming:
          upcoming.add(e);
        case StuExamGroup.finished:
          finished.add(e);
      }
    }
    // the sitting left open first, then what closes first
    final far = DateTime.utc(9999);
    _stable(open, (a, b) {
      if (a.sitting != b.sitting) return a.sitting ? -1 : 1;
      return (a.endsAt ?? far).compareTo(b.endsAt ?? far);
    });
    _stable(upcoming, (a, b) => (a.opensAt(now) ?? far).compareTo(b.opensAt(now) ?? far));
    return StuExamGroups._(open, upcoming, finished);
  }

  final List<StuExam> open, upcoming, finished;
  bool get isEmpty => open.isEmpty && upcoming.isEmpty && finished.isEmpty;

  /// Handed in (with or without its mark yet), newest first.
  List<StuExam> get withResults => [for (final e in finished) if (e.last != null) e];

  /// Opening within seven days.
  int withinWeek(DateTime now) => upcoming.where((e) {
        final at = e.opensAt(now);
        return at != null && at.difference(now).inDays < 7;
      }).length;

  static void _stable(List<StuExam> l, int Function(StuExam a, StuExam b) by) {
    final at = {for (final (i, e) in l.indexed) e: i};
    l.sort((a, b) {
      final k = by(a, b);
      return k != 0 ? k : at[a]!.compareTo(at[b]!);
    });
  }
}

/// "Today 9:00" · "Tomorrow 9:00" · "Thursday 9:00" within a week · "Thursday 5 November 9:00".
String stuWhen(DateTime utc, DateTime now) {
  final w = AppTime.toZone(utc), n = AppTime.toZone(now);
  final days = DateTime.utc(w.year, w.month, w.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  final time = AppTime.time(utc);
  return switch (days) {
    0 => xwFill('xw_p8_today', {'time': time}),
    1 => xwFill('xw_p8_tomorrow', {'time': time}),
    -1 => xwFill('xw_p8_yesterday', {'time': time}),
    > 1 && < 7 => '${AppTime.date(utc, pattern: 'EEEE')} $time',
    _ => '${AppTime.date(utc, pattern: 'EEEE d MMMM')} $time',
  };
}

/// The line over an open exam: when it closes, as a span in its last day.
String stuClosesLine(DateTime? endsAt, DateTime now) {
  if (endsAt == null || !endsAt.isAfter(now)) return '';
  final left = endsAt.difference(now);
  if (left.inMinutes < 60) return xwFill('xw_p8_closes_in', {'span': xwCount(left.inMinutes < 1 ? 1 : left.inMinutes, 'xw_p8_in_minutes')});
  if (left.inHours < 24) return xwFill('xw_p8_closes_in', {'span': xwCount(left.inHours, 'xw_p8_in_hours')});
  return xwFill('xw_p8_closes_at', {'when': stuWhen(endsAt, now)});
}
