// Exams redesign P6 (T11): the reopen sheet at 320 × 640 and 1400 × 900, ar / en, × 1.3 — the key is out (the same round
// refused with its link), both answers open, unfinished students, a closing time picked, a server refusal.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/reopen_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'ar');

  Widget sheet(Map<String, dynamic> raw) {
    final p = ReopenPreview.fromJson(raw);
    final g = ExamWsGuards(ExamWsFacts.fromJson(xwExam(published: true, keySent: true)), now: xwNow);
    return Builder(
        builder: (c) => Center(
            child: TextButton(
                onPressed: () => showAppSheet<void>(
                    c,
                    (_) => ReopenPanel(
                          preview: p,
                          sameGuard: g.canReopenContinue(p),
                          newGuard: g.canReopenNewRound(p),
                          now: xwNow,
                          pickEnd: (_, _) async => xwNow.add(const Duration(days: 4)),
                          onSubmit: (_) async => EngineResult.fail(409, 'key_released', ''),
                          onWithdraw: () {},
                        )),
                child: const Text('go'))));
  }

  Future<void> open(WidgetTester t) async {
    await t.tap(find.text('go'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the key is out, unfinished students, the time picked, then a refusal', (t) async {
    await expectNoLayoutErrors(t, () => sheet(xwReopenPreview(unfinished: 3)), act: (t) async {
      await open(t);
      await t.scrollUntilVisible(find.byKey(const ValueKey('xw.reopen.end')), 80, scrollable: find.byType(Scrollable).last);
      await t.tap(find.byKey(const ValueKey('xw.reopen.end')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('xw.reopen.submit')));
      await t.pump();
      await t.pump();
      await t.scrollUntilVisible(find.byKey(const ValueKey('xw.reopen.error')), 80, scrollable: find.byType(Scrollable).last);
    });
  });

  testWidgets('both answers open', (t) async {
    await expectNoLayoutErrors(t, () => sheet(xwReopenPreview(key: false)), act: open);
  });
}
