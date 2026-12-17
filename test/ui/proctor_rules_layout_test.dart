// The strict exam hall's rules page (D-2490): no overflow at 320 and 1400 wide, Arabic and English, text at 130 %, with
// the web's rules and a phone's, nothing ticked, some and all ticked, and a lone unknown rule.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _raw = <Map<String, dynamic>>[
  {'id': 'fullscreen', 'platforms': ['web'], 'seconds': 20, 'total': true, 'consequence': 'lock'},
  {'id': 'no_leave', 'seconds': 20, 'total': true, 'consequence': 'lock'},
  {'id': 'camera', 'look': true, 'seconds': 5.0, 'no_face_seconds': 6, 'max': 1, 'consequence': 'lock'},
  {'id': 'mic', 'sound': true, 'seconds': 3, 'max': 1, 'consequence': 'lock'},
  {'id': 'pin_screen', 'platforms': ['mobile', 'android', 'ios']},
];

void main() {
  for (final web in [true, false]) {
    final rules = examRulesFor(_raw, web: web);
    final where = web ? 'web' : 'phone';
    testWidgets('rules page ($where): nothing ticked', (tester) async {
      await expectNoLayoutErrors(tester,
          () => ExamRulesBody(rules: rules, ticked: const {}, examTitle: 'اختبار الوحدة الثالثة في الكيمياء العضوية', onToggle: (_) {}, onStart: () {}, onBack: () {}));
    });
    testWidgets('rules page ($where): two ticked', (tester) async {
      await expectNoLayoutErrors(tester, () => ExamRulesBody(rules: rules, ticked: {rules[0].id, rules[1].id}, onToggle: (_) {}, onStart: () {}));
    });
    testWidgets('rules page ($where): all ticked', (tester) async {
      await expectNoLayoutErrors(tester, () => ExamRulesBody(rules: rules, ticked: {for (final r in rules) r.id}, onToggle: (_) {}, onStart: () {}, onBack: () {}));
    });
  }

  testWidgets('rules page: one unknown rule, a one-stretch flag', (tester) async {
    final rules = [
      ExamRule.fromJson({'id': 'future_rule'}),
      ExamRule.fromJson({'id': 'no_leave', 'seconds': 15, 'total': false, 'consequence': 'flag'}),
    ];
    await expectNoLayoutErrors(tester, () => ExamRulesBody(rules: rules, ticked: const {'future_rule'}));
  });

  testWidgets('a tap ticks the rule; start opens only when every rule is ticked', (tester) async {
    final rules = examRulesFor(_raw, web: true);
    final ticked = <String>{};
    var started = false;
    late StateSetter set;
    await tester.pumpWidget(layoutHost(StatefulBuilder(builder: (context, s) {
      set = s;
      return ExamRulesBody(
          rules: rules, ticked: ticked, onToggle: (id) => set(() => ticked.contains(id) ? ticked.remove(id) : ticked.add(id)), onStart: () => started = true);
    }), scale: 1));
    await tester.pumpAndSettle();
    Future<void> tapStart() async {
      await tester.scrollUntilVisible(find.byKey(const ValueKey('rules.start')), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('rules.start')));
      await tester.pumpAndSettle();
    }

    await tapStart();
    expect(started, isFalse);
    for (final r in rules) {
      await tester.scrollUntilVisible(find.byKey(ValueKey('rules.${r.id}')), -200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(ValueKey('rules.${r.id}')));
      await tester.pumpAndSettle();
    }
    expect(ticked.length, rules.length);
    // one round tick per rule, never two
    expect(rules.every((r) => ticked.contains(r.id)), isTrue);
    expect(find.byType(Checkbox), findsNothing);
    await tapStart();
    expect(started, isTrue);
  });
}
