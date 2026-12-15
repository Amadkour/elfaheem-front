// The frozen exam page's cards (sweep st3): no overflow on any size, language or 1.3x text.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/legacy/student/student_exam_frozen_screen.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificate_model.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_provider.dart';
import 'package:flutter_education_app/features/certificates/student/my_certificates_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'layout_harness.dart';

void main() {
  certificatesPushedPage();
  testWidgets('frozen score card and facts', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(children: [
          const FrozenScoreCard(percentage: 55, passed: false, marks: '22 / 40'),
          AppSpace.gapMd,
          const AppCard(
            child: FrozenFacts(rows: [
              (Icons.event_busy_rounded, 'The deadline was on', 'Sunday 13 December 2026, 11:30 PM', AppTone.danger),
              (Icons.repeat_rounded, 'Attempts used', '3 / 3', AppTone.brand),
            ]),
          ),
        ]),
      ),
    );
  });
}

void certificatesPushedPage() {
  testWidgets('certificates pushed page wears the hero', (tester) async {
    MyCertificate c(int id, String state) => MyCertificate.fromJson({
          'certificate_id': id,
          'course_id': id,
          'course_name_ar': 'دورة طويلة جدا في الإدارة',
          'course_name_en': 'A long course about management',
          'title': 'Certificate of completion of the long course',
          'progress': 40,
          'state': state,
          'can_request': state == 'available',
        });
    await expectNoLayoutErrors(
      tester,
      scaffold: false,
      () => ChangeNotifierProvider<MyCertificatesProvider>.value(
        value: MyCertificatesProvider()..items = [c(1, 'available'), c(2, 'pending'), c(3, 'rejected')],
        child: const MyCertificatesView(),
      ),
    );
  });
}
