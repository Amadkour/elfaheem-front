import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

TeacherPackage _linked(String mode, {String? place, String subject = ''}) => TeacherPackage.fromJson({
      ...packageJson(),
      'subject': 'quran',
      'course_id': 4,
      'course': {'id': 4, 'name_ar': 'دورة الرياضيات', 'name_en': 'Maths course', 'subject_ar': subject, 'subject_en': subject},
      'mode': mode,
      'place': place,
      'schedule': null,
      'review_status': 'approved',
      'status': 'published',
    });

void main() {
  setUp(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    AppConfig.lang = 'ar';
  });

  test('a linked package reads its course: no default subject, its mode as the kind', () {
    final p = _linked('in_person', place: 'home');
    expect(packageSubjectParts(p), isEmpty);
    expect(packageSubjectParts(_linked('live', subject: 'رياضيات')), ['رياضيات']);
    expect(packageHowLabel(p), 'حضوري · أذهب إلى الطالب', reason: 'the teacher\'s voice');
    // the student reads where the class is, not what the teacher does (D-2480)
    expect(packageHowLabel(p, forStudent: true), 'حضوري · في منزل الطالب');
    expect(packageHowLabel(_linked('in_person', place: 'center'), forStudent: true), 'حضوري · في المركز');
    // an old package is as before
    final old = TeacherPackage.fromJson(packageJson());
    expect(packageSubjectParts(old), [teacherSubjectLabel(old.subject), packageLevelLabel(old.level)]);
    expect(packageHowLabel(old), packageDeliveryLabel(old.delivery));
  });

  testWidgets('the package page: live, in person and recorded', (tester) async {
    for (final p in [_linked('live'), _linked('in_person', place: 'center'), _linked('recorded')]) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(layoutHost(PackageView(package: p, onJoin: () {}), scale: 1, scaffold: false));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('القرآن'), findsNothing, reason: p.mode);
      expect(find.text('فردي'), findsNothing, reason: p.mode);
      expect(find.text('دورة الرياضيات'), findsWidgets);
      expect(find.text(packageHowLabel(p, forStudent: true)), findsOneWidget);
      final agrees = find.text('المواعيد يتفق عليها المعلم مع الطلاب');
      expect(agrees, p.mode == 'recorded' ? findsNothing : findsOneWidget, reason: p.mode);
      if (p.mode == 'recorded') expect(find.text('المواعيد'), findsNothing);
    }
  });
}
