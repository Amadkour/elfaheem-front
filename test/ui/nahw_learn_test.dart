// "Learn the rules" (nahw_learn.dart): the step opens by itself before a level test and before a review, Skip goes to
// the test, a level whose rules are all mastered (or were read in this run) shows nothing, a load that fails never
// blocks the test, a mastered rule is folded, a wrong answer opens its rule; and the layout on a phone and a desktop.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/nahw/nahw_learn.dart';
import 'package:flutter_education_app/features/nahw/nahw_review_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_test_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';
import 'nahw_hub_demo.dart';

Future<void> _pumps(WidgetTester tester, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _pumps(tester);
}

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, Widget page) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(layoutHost(page, scaffold: false));
  await _pumps(tester);
}

/// The second level of the demo path: huruf_jarr (learning), idafa and naat (new).
NahwPathLevel _level({bool mastered = false}) {
  final j = nahwPathJson();
  final l = Map<String, dynamic>.from((j['levels'] as List)[1] as Map);
  if (mastered) l['rules'] = [for (var i = 0; i < 3; i++) nahwRuleJson(2, i, state: 'mastered')];
  return NahwPathLevel.fromJson(l);
}

List<Map<String, dynamic>> _details({String first = 'learning', String rest = 'new'}) =>
    [nahwRuleDetailJson(2, 0, state: first), nahwRuleDetailJson(2, 1, state: rest), nahwRuleDetailJson(2, 2, state: rest)];

List<NahwRule> _rules({String first = 'learning'}) => [for (final r in _details(first: first)) NahwRule.fromJson(r)];

void main() {
  setUp(() {
    loadNahwStrings();
    final f = File('_sidecar_strings_nahw.json');
    if (f.existsSync()) translation.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
    SharedPreferences.setMockInitialValues({});
    NahwLearnMemory.reset();
  });

  group('before the level test', () {
    testWidgets('opens by itself, one rule per page, Previous / Next, then Start the test draws it', (tester) async {
      final hub = FakeNahwHub()..levelRuleJson = _details();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(_k('nahw.learn'), findsOneWidget);
      expect(_k('nahw.test.start'), findsNothing);
      expect(hub.levelRuleCalls, 1, reason: 'the level\'s rules in one request');
      expect(find.text(appDigitsFree('nahw_learn_count'.tr, 1, 3)), findsOneWidget);
      expect(find.text('حروف الجر صغيرة الحجم قوية الأثر: ما إن تقف قبل الاسم حتى تجرّه فيُكسر آخره.'), findsOneWidget,
          reason: 'the stored text, as it is');
      expect(_k('nahw.learn.prev'), findsNothing);
      await _tap(tester, _k('nahw.start'));
      expect(find.text(appDigitsFree('nahw_learn_count'.tr, 2, 3)), findsOneWidget);
      await _tap(tester, _k('nahw.learn.prev'));
      expect(find.text(appDigitsFree('nahw_learn_count'.tr, 1, 3)), findsOneWidget);
      await _tap(tester, _k('nahw.start'));
      await _tap(tester, _k('nahw.start'));
      expect(find.text('nahw_learn_start_test'.tr), findsOneWidget);
      expect(hub.draws, 0);
      await _tap(tester, _k('nahw.start'));
      expect(hub.draws, 1);
      expect(find.text('التشبيه'), findsOneWidget, reason: 'the first question');
    });

    testWidgets('Skip goes to the test; read once, not shown again in this run', (tester) async {
      final hub = FakeNahwHub()..levelRuleJson = _details();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      await _tap(tester, _k('nahw.learn.skip'));
      expect(hub.draws, 1);
      expect(find.text('التشبيه'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(_k('nahw.learn'), findsNothing);
      expect(_k('nahw.test.start'), findsOneWidget);
      expect(hub.levelRuleCalls, 1);
    });

    testWidgets('every rule mastered: nothing shown, no request', (tester) async {
      final hub = FakeNahwHub()..levelRuleJson = _details();
      await _open(tester, NahwTestPage(level: _level(mastered: true), api: hub));
      expect(_k('nahw.learn'), findsNothing);
      expect(_k('nahw.test.start'), findsOneWidget);
      expect(hub.levelRuleCalls, 0);
    });

    testWidgets('mastered by the time they load: skipped by itself', (tester) async {
      final hub = FakeNahwHub()..levelRuleJson = _details(first: 'mastered', rest: 'mastered');
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(_k('nahw.learn'), findsNothing);
      expect(_k('nahw.test.start'), findsOneWidget);
    });

    testWidgets('the rules cannot load: the test is there at once', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(hub.levelRuleCalls, 1);
      expect(_k('nahw.learn'), findsNothing);
      await _tap(tester, _k('nahw.test.start'));
      expect(hub.draws, 1);
    });

    testWidgets('a mastered rule is folded and can be read again', (tester) async {
      final hub = FakeNahwHub()..levelRuleJson = _details(first: 'mastered');
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(_k('nahw.learn.folded'), findsOneWidget);
      await _tap(tester, find.text('nahw_learn_read_again'.tr));
      expect(_k('nahw.learn.folded'), findsNothing);
      expect(find.text('حروف الجر صغيرة الحجم قوية الأثر: ما إن تقف قبل الاسم حتى تجرّه فيُكسر آخره.'), findsOneWidget);
    });

    testWidgets('switched off: no step', (tester) async {
      AppConfig.setDisableList(const ['nahw.tests']);
      final hub = FakeNahwHub()..levelRuleJson = _details();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      expect(find.byType(NahwOffView), findsOneWidget);
      expect(hub.levelRuleCalls, 0);
    });
  });

  testWidgets('a wrong answer opens its rule', (tester) async {
    final hub = FakeNahwHub()
      ..result = nahwResultJson(score: 1)
      ..ruleJson = {'huruf_jarr': nahwRuleDetailJson(2, 0, state: 'weak')};
    await _open(tester, NahwTestPage(level: _level(mastered: true), api: hub));
    await _tap(tester, _k('nahw.test.start'));
    await _tap(tester, find.text('التشبيه'));
    await _tap(tester, _k('nahw.next'));
    await _tap(tester, _k('nahw.skip'));
    await _tap(tester, _k('nahw.skip'));
    expect(_k('nahw.result.1.rule'), findsNothing, reason: 'a right answer');
    await _tap(tester, _k('nahw.result.2.rule'));
    expect(hub.ruleCalls, ['huruf_jarr']);
    expect(find.byType(NahwRulePage), findsOneWidget);
    expect(_k('nahw.learn.skip'), findsNothing);
    await _tap(tester, find.text('nahw_learn_back'.tr));
    expect(find.byType(NahwRulePage), findsNothing);
  });

  group('before the review', () {
    testWidgets('the session\'s rules first, then the review', (tester) async {
      final hub = FakeNahwHub()
        ..result = nahwResultJson(review: true)
        ..ruleJson = {'fail': nahwRuleDetailJson(1, 3, state: 'weak'), 'huruf_jarr': nahwRuleDetailJson(2, 0, state: 'learning')};
      await _open(tester, NahwReviewPage(api: hub));
      await _tap(tester, _k('nahw.review.start'));
      expect(_k('nahw.learn'), findsOneWidget);
      expect(hub.ruleCalls.toSet(), {'fail', 'huruf_jarr'});
      await _tap(tester, _k('nahw.start'));
      expect(find.text('nahw_learn_start_review'.tr), findsOneWidget);
      await _tap(tester, _k('nahw.start'));
      expect(find.text('التشبيه'), findsOneWidget);
    });

    testWidgets('the rules cannot load: the review starts', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwReviewPage(api: hub));
      await _tap(tester, _k('nahw.review.start'));
      expect(_k('nahw.learn'), findsNothing);
      expect(find.text('التشبيه'), findsOneWidget);
    });
  });

  testWidgets('layout: a rule, a folded rule, the last page, the rule page', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => NahwLearnView(
            rules: _rules(), index: 1, kicker: 'Intermediate', finishLabel: 'nahw_learn_start_test'.tr, skipLabel: 'nahw_learn_skip_test'.tr, //
            onNext: () {}, onBack: () {}, onSkip: () {}, onSize: (_) {}),
        scaffold: true);
    await expectNoLayoutErrors(
        tester,
        () => NahwLearnView(
            rules: _rules(first: 'mastered'), index: 0, finishLabel: 'nahw_learn_start_review'.tr, //
            onNext: () {}, onSkip: () {}, onOpen: () {}));
    await expectNoLayoutErrors(
        tester, () => NahwLearnView(rules: _rules(), index: 2, sizeStep: kNahwLearnSizes.length - 1, finishLabel: 'nahw_learn_start_test'.tr, onNext: () {}, onBack: () {}));
    await expectNoLayoutErrors(
        tester, () => NahwRulePage(ruleKey: 'huruf_jarr', api: FakeNahwHub()..ruleJson = {'huruf_jarr': nahwRuleDetailJson(2, 0)}),
        scaffold: false);
  });
}

/// "Rule 1 of 3" from the template (Latin digits in the English app).
String appDigitsFree(String template, int n, int t) => template.replaceAll('{n}', '$n').replaceAll('{t}', '$t');
