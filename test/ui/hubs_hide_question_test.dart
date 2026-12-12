// "Hide this question" (lib/features/hubs/question_report.dart): the reasons, what is sent, the done state, the undo, a
// failure that keeps the words; and the "Sources and credits" page.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/hubs/question_report.dart';
import 'package:flutter_education_app/features/hubs/question_report_api.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

class _Api extends QuestionReportsApi {
  _Api() : super(userId: () async => null);
  final sent = <Object?>[];
  bool fail = false, adminHid = false;

  @override
  Future<QuestionHide> hide(QuestionRef q, {required String reason, String? note}) async {
    if (fail) throw const ApiException(statusCode: 429, message: 'x', code: 'too_many_reports');
    sent.addAll([q.source, q.ref, reason, note]);
    return QuestionHide(source: q.source, ref: q.ref, refs: [q.ref, '813']);
  }

  @override
  Future<QuestionHide> undo(QuestionRef q) async {
    sent.add('undo');
    return QuestionHide(source: q.source, ref: q.ref, refs: [q.ref], hidden: adminHid, removed: true);
  }
}

void main() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  setUp(() => AppConfig.lang = 'en');

  late _Api api;
  Object? answer;
  Future<void> open(WidgetTester tester) async {
    api = _Api();
    answer = 'open';
    await tester.pumpWidget(layoutHost(Builder(
      builder: (context) => TextButton(
        onPressed: () async => answer = await showHideQuestion(context, QuestionRef.game(812), api: api),
        child: const Text('go'),
      ),
    )));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(ValueKey('hide_question_$k'));

  testWidgets('a reason is needed; the words are optional; every ref comes back', (tester) async {
    await open(tester);
    await tester.tap(key('send'));
    await tester.pumpAndSettle();
    expect(api.sent, isEmpty);
    await tester.tap(key('typo'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'see line 2');
    await tester.pump();
    await tester.tap(key('send'));
    await tester.pumpAndSettle();
    expect(api.sent, ['game_item', '812', 'typo', 'see line 2']);
    expect(key('done'), findsOneWidget);
    await tester.tap(key('close'));
    await tester.pumpAndSettle();
    expect((answer as QuestionHide).refs, ['812', '813']);
  });

  for (final admin in [false, true]) {
    testWidgets(admin ? 'undo after an admin hid it for everyone: it stays hidden' : 'undo: nothing is hidden any more', (tester) async {
      await open(tester);
      api.adminHid = admin;
      await tester.tap(key('unclear'));
      await tester.pump();
      await tester.tap(key('send'));
      await tester.pumpAndSettle();
      await tester.tap(key('undo'));
      await tester.pumpAndSettle();
      if (admin) {
        await tester.tap(key('close'));
        await tester.pumpAndSettle();
      }
      expect(answer, admin ? isA<QuestionHide>() : isNull);
      await tester.pump(const Duration(seconds: 10));
    });
  }

  testWidgets('a refusal stays in the sheet', (tester) async {
    await open(tester);
    api.fail = true;
    await tester.ensureVisible(key('other'));
    await tester.tap(key('other'));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'kept');
    await tester.tap(key('send'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You hid many questions today'), findsOneWidget);
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('lays out on every size', (tester) async {
    const hidden = QuestionHide(source: 'game_item', ref: '1');
    await expectNoLayoutErrors(tester, () => HideQuestionSheet(question: QuestionRef.game(1), api: _Api()));
    await expectNoLayoutErrors(
        tester, () => HideQuestionSheet(question: QuestionRef.game(1), api: _Api(), state: HideQuestionState()..hidden = hidden));
    await expectNoLayoutErrors(tester, () => const SourcesPage(), scaffold: false);
  });

  test('every source says what it is for', () {
    for (final s in kContentSources) {
      expect('hub_src_${s.key}'.tr, isNot('hub_src_${s.key}'));
      expect(s.url, startsWith('https://'));
    }
    expect(kContentSources.map((s) => s.name), containsAll(['GeoNames', 'Tanzil Project', 'Wikidata']));
  });
}
