// The teacher's lists (My students, Submissions, Reviews as one card), the course panel, the Quran page and the small
// exam pieces under the layout harness: 320x640 and 1400x900, Arabic and English, text scale 1.3, worst-case text.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/entities/entities_api.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/features/courses/teacher/course_panel.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/home/teacher/classroom/teacher_classroom.dart' show TeacherSpace;
import 'package:flutter_education_app/features/home/teacher/classroom/teacher_space_page.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/redesign/t1_courses_fakes.dart';
import '../support/redesign/t2_fakes.dart';
import 'layout_harness.dart';

const _long = 'عبد الرحمن محمود عبد العزيز مصطفى Abdelrahman Mahmoud Abdelaziz Mostafa';

void main() {
  for (final space in [TeacherSpace.students, TeacherSpace.submissions, TeacherSpace.reviews]) {
    testWidgets('the list of ${space.name}', (t) async {
      await t2SetUp(t1CoursesApi());
      EntitiesApi.instance.invalidate();
      await expectNoLayoutErrors(t, () => T2Scope(child: TeacherSpacePage(space: space, teacherId: 7, onSelect: (_) {})), frames: 8);
    });
  }

  testWidgets('the pager at the first, a middle and the last page', (t) async {
    for (final p in [1, 5, 12]) {
      await expectNoLayoutErrors(t, () => TeacherPager(text: 'يُعرض ٨ من ١٢٣٤ طالبًا', page: p, pages: 12, onPage: (_) {}));
    }
  });

  testWidgets('the course panel: loading, with students, failed', (t) async {
    final course = TeacherCourse.fromJson({'id': 1, 'name_ar': _long, 'name_en': _long, 'type': 'live', 'fees': 450.0, 'is_published': true, 'students_count': 1480});
    Widget panel({List<PanelStudent>? students, String? error}) => T2Scope(
          child: TeacherCoursePanel(
            course: course,
            price: '450 ج.م سنويًا، أو 85 ج.م شهريًا',
            students: students,
            studentsTotal: 1480,
            error: error,
            onRetry: () {},
            onPrev: () {},
            onNext: () {},
            onEdit: () {},
            onOpen: () {},
            onDetails: () {},
            onClose: () {},
            onStudent: (_) {},
          ),
        );
    await expectNoLayoutErrors(t, panel);
    await expectNoLayoutErrors(
        t,
        () => panel(students: [
              for (var i = 0; i < 4; i++) (ref: EntityRef(EntityKind.student, i, label: _long), progress: i * 30.0, lastAt: DateTime(2026, 11, 20)),
            ]));
    await expectNoLayoutErrors(t, () => panel(error: _long));
  });

  testWidgets('the Quran page: students with and without a standing', (t) async {
    final card = QuranTeacher.fromJson({
      'user_id': 7,
      'name': _long,
      'status': 'published',
      'bio': _long,
      'riwaya': 'حفص عن عاصم',
      'goals': ['memorization', 'tajweed'],
      'recitations_7d': 18,
      'juz_done': 3,
      'students': [
        {'student_id': 1, 'name': _long, 'course_id': 24, 'from_surah': 78, 'to_surah': 79, 'percent': 72, 'last_grade': 5, 'last_at': '2026-11-20T10:00:00'},
        {'student_id': 2, 'name': _long, 'course_id': 24},
      ],
      'courses': [
        {'id': 24, 'name_ar': _long, 'name_en': _long, 'fees': 100, 'currency': 'EGP', 'delivery_mode': 'online'},
      ],
    });
    await expectNoLayoutErrors(
      t,
      () => QuranHubView(
        card: card,
        students: card.students,
        form: const SizedBox(height: 40),
        onAddProgram: () {},
        onProgram: (_) {},
        onStudent: (_, _) {},
        onRecord: () {},
        onTeacherProfile: () {},
      ),
      scaffold: false,
    );
  });

  testWidgets('the exam pieces: hero, options, rows, steps, foot', (t) async {
    await expectNoLayoutErrors(
      t,
      () => T2Scope(
        child: SingleChildScrollView(
          child: Column(children: [
            TeaHero(title: _long, kicker: _long, subtitle: _long, stats: const [
              (value: '12480', label: 'اختبارات منشورة'),
              (value: '4', label: 'تنتظر التصحيح'),
              (value: '74%', label: 'متوسط الدرجات'),
              (value: '—', label: 'طلاب'),
            ]),
            TeaStepsBar(labels: const ['الأساسيات', 'المواد والمؤهلات', 'المستندات', 'المراجعة'], index: 1, onTap: (_) {}),
            TeaGrid(children: [
              TeaOption(title: _long, hint: _long, icon: Icons.quiz_outlined, selected: true, onTap: () {}),
              TeaOption(title: _long, hint: _long, icon: Icons.quiz_outlined, selected: false, onTap: () {}),
            ]),
            Row(children: [const TeaFace(name: _long), Expanded(child: TeaTag(_long))]),
          ]),
        ),
      ),
    );
  });
}
