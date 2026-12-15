// The home's "Best teachers" card: the layout harness (320x640 and 1400x900, Arabic and English, textScaler 1.3) with
// long names, no photo and no figures; a tap opens that teacher; no teacher, no card.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/home/student/component/instractor_roe.dart';
import 'package:flutter_education_app/features/home/student/home_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

InstructorData teacher(int id, String name, {double rate = 0, int courses = 0}) => InstructorData.fromJson({
      'doctor_rate': rate,
      'total_courses': courses,
      'teacher': {'id': id, 'name': name, 'created_at': '2026-11-01T10:00:00'},
    });

void main() {
  final list = [
    teacher(1, 'Ahmed Madkour', rate: 4.9, courses: 12),
    teacher(2, 'الأستاذة أميرة عبد الرحمن جمعة عبد المقصود', rate: 4.75, courses: 2),
    teacher(3, 'Gamal'),
  ];

  testWidgets('no layout errors', (t) async {
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: BestTeachersCard(teachers: list)));
  });

  testWidgets('a tap opens that teacher; no teacher draws nothing', (t) async {
    InstructorData? opened;
    await t.pumpWidget(layoutHost(SingleChildScrollView(child: BestTeachersCard(teachers: list, onOpen: (x) => opened = x))));
    await t.tap(find.text('Gamal'));
    expect(opened?.teacher?.id, 3);
    await t.pumpWidget(layoutHost(const BestTeachersCard(teachers: [InstructorData()])));
    expect(find.byType(Text), findsNothing);
  });
}
