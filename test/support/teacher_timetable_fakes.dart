// A teacher's week for the timetable's tests and renders (W32), as GET /api/v1/me/teacher/timetable answers it: seven
// packages of four subjects, a booked one-to-one class, free times, a paused package, a draft, a class past midnight.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_api.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

Map<String, dynamic> ttbRow(int day, String start, int minutes, String course, String subject,
        {int id = 1, String kind = 'group', String type = 'group', String state = 'open', String mode = 'live', String? place, String? center, String? student, int? students, String? title}) =>
    {
      'day': day,
      'start': start,
      'end': '${((int.parse(start.split(':')[0]) * 60 + int.parse(start.split(':')[1]) + minutes) ~/ 60 % 24).toString().padLeft(2, '0')}:${((int.parse(start.split(':')[1]) + minutes) % 60).toString().padLeft(2, '0')}',
      'minutes': minutes,
      'kind': kind,
      'package_id': id,
      'package_title': title ?? '$course - ${type == 'group' ? _t('جماعي', 'Group') : _t('انفرادي', 'One-to-one')}',
      'course_id': 40 + id,
      'course_name': course,
      'subject': subject,
      'color_key': null,
      'group_type': type,
      'mode': mode,
      'place': place,
      'center_name': center,
      'students': students,
      'student_name': student,
      'state': state,
    };

Map<String, dynamic> teacherTimetableJson() {
  final maths3 = _t('رياضيات ثالث ثانوي', 'Maths, year 12'), maths = _t('الرياضيات', 'Mathematics');
  final physics2 = _t('فيزياء ثاني ثانوي', 'Physics, year 11'), physics = _t('الفيزياء', 'Physics');
  final qudurat = _t('قدرات كمي', 'Qudurat quantitative'), quduratS = _t('القدرات', 'Qudurat');
  final stats = _t('إحصاء جامعي', 'University statistics'), statsS = _t('الإحصاء', 'Statistics');
  final center = _t('مركز النخبة', 'Elite centre'), home = _t('عبدالله الحربي', 'Abdullah Alharbi');
  return {
    'tz': 'Asia/Riyadh',
    'days': [5, 6, 0, 1, 2, 3, 4],
    'from': '15:00',
    'to': '22:00',
    'items': [
      for (final d in [6, 1, 3]) ttbRow(d, '16:00', 60, maths3, maths, students: 14),
      for (final d in [5, 0]) ttbRow(d, '17:00', 90, physics2, physics, id: 2, mode: 'in_person', place: 'center', center: center, students: 9),
      for (final d in [5, 2]) ttbRow(d, '19:30', 60, qudurat, quduratS, id: 3, students: 22),
      ttbRow(6, '18:00', 60, maths3, maths, id: 4, kind: 'booking', type: 'individual', student: home, mode: 'in_person', place: 'home'),
      ttbRow(2, '17:00', 60, maths3, maths, id: 4, kind: 'booking', type: 'individual', student: _t('سارة القحطاني', 'Sara Alqahtani'), mode: 'in_person', place: 'home'),
      ttbRow(1, '18:00', 60, maths3, maths, id: 4, kind: 'free_slot', type: 'individual', mode: 'in_person', place: 'home'),
      ttbRow(3, '18:00', 60, maths3, maths, id: 4, kind: 'free_slot', type: 'individual', mode: 'in_person', place: 'home'),
      ttbRow(0, '20:00', 90, stats, statsS, id: 5, students: 6),
      ttbRow(3, '20:00', 90, stats, statsS, id: 5, students: 6),
      ttbRow(1, '20:00', 60, physics2, physics, id: 6, state: 'paused'),
      ttbRow(3, '20:30', 60, qudurat, quduratS, id: 7, state: 'draft', title: _t('قدرات مكثّف قبل الاختبار', 'Intensive Qudurat')),
    ],
  };
}

/// Four classes and two free times in one cell on Monday, one past midnight on Thursday, one from 6 am.
Map<String, dynamic> crowdedTimetableJson() => {
      'items': [
        for (var i = 0; i < 4; i++) ttbRow(0, '17:00', 60, 'رياضيات ثالث ثانوي مكثّف Mathematics $i', 'مادة $i', id: 10 + i),
        for (var i = 0; i < 2; i++) ttbRow(0, '17:30', 30, 'Physics $i', 'الفيزياء', id: 20 + i, kind: 'free_slot', type: 'individual'),
        ttbRow(3, '23:00', 90, 'ليلة الاختبار', 'القدرات', id: 30),
        ttbRow(4, '06:00', 45, 'Fajr', 'القرآن', id: 31),
        {'day': 9, 'start': '10:00'},
        {'day': 1, 'start': 'soon'},
        'x',
      ],
    };

class FakeTimetableApi extends TeacherTimetableApi {
  FakeTimetableApi({this.json, this.error});

  Object? json, error;
  int calls = 0;

  @override
  Future<TeacherTimetable> load() async {
    calls++;
    if (error != null) throw error!;
    return TeacherTimetable.fromJson(json ?? teacherTimetableJson());
  }
}
