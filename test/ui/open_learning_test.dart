import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/features/hubs/open_learning.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AppConfig.setDisableList(const []));

  test('a student-tab id maps to its section', () {
    expect(learningSectionOfTab('games'), LearningSection.games);
    expect(learningSectionOfTab('quran'), LearningSection.quran);
    expect(learningSectionOfTab('nahw'), LearningSection.nahw);
    expect(learningSectionOfTab('store'), isNull);
    expect(learningSectionOfTab(null), isNull);
  });

  test('hub URLs name their section', () {
    expect(learningSectionOfTab(AppRoutes.hubTabOf('/games/wardrobe')), LearningSection.games);
    expect(learningSectionOfTab(AppRoutes.hubTabOf('/quran/teachers/5')), LearningSection.quran);
    expect(learningSectionOfTab(AppRoutes.hubTabOf('/nahw/levels')), LearningSection.nahw);
  });

  test('the kill switches are the student_tab_* keys, one for both roles', () {
    for (final s in LearningSection.values) {
      expect(learningSectionOff(s), isFalse);
    }
    AppConfig.setDisableList(const ['student_tab_quran', 'student_tab_self_learning']);
    expect(learningSectionOff(LearningSection.quran), isTrue);
    expect(learningSectionOff(LearningSection.daily), isTrue);
    expect(learningSectionOff(LearningSection.games), isFalse);
  });

  testWidgets('LearningPushed is seen only below the frame', (tester) async {
    late bool inside, outside;
    await tester.pumpWidget(Builder(builder: (c) {
      outside = LearningPushed.of(c);
      return LearningPushed(child: Builder(builder: (c2) {
        inside = LearningPushed.of(c2);
        return const SizedBox();
      }));
    }));
    expect(outside, isFalse);
    expect(inside, isTrue);
  });
}
