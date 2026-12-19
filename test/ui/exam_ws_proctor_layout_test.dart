// Exams redesign P4: the proctor report (T12) lays out at 320 × 640 and 1400 × 900, Arabic and English, text × 1.3 — every
// group, two rounds, the key out, read-only, empty, failed, loading.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_view.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_live_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

void main() {
  setUpAll(loadXwSidecars);
  tearDown(() => AppConfig.lang = 'ar');

  final items = parseProctorAttempts(xwProctorList(twoRounds: true));
  Widget page(ProctorGroup g,
          {List<ProctorAttemptItem>? list, bool loading = false, String? error, Guard guard = const Guard.ok(), bool readOnly = false, int? round}) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        WsProctorView(
          examTitle: 'اختبار الوحدة الثانية في الدوال الأسية واللوغاريتمية للصف الثالث الثانوي',
          stage: ExamStage.live,
          options: ProctorOptions.preset('strict'),
          items: loading || error != null ? null : (list ?? items),
          error: error,
          names: xwNames,
          reports: {for (final i in const [1, 2]) i: ProctorReport.fromJson(xwProctorReport(i))},
          group: g,
          onGroup: (_) {},
          rounds: const [1, 2],
          currentRound: 2,
          round: round,
          onRound: (_) {},
          guard: guard,
          readOnly: readOnly,
          onAction: (_, _) async {},
          onOpen: (_) {},
          onBack: () {},
          onExport: () {},
          onSettings: () {},
          onWithdraw: () {},
        ),
      ]);

  for (final g in ProctorGroup.values) {
    testWidgets('group ${g.name}, all rounds', (t) => expectNoLayoutErrors(t, () => page(g, round: 0)));
    testWidgets('group ${g.name}, empty', (t) => expectNoLayoutErrors(t, () => page(g, list: const [])));
  }
  testWidgets(
      'the key out',
      (t) => expectNoLayoutErrors(
          t, () => page(ProctorGroup.decide, guard: const Guard.no('key_released', 'xw_why_key_released', fix: WsFix.withdrawKey))));
  testWidgets('a cancelled attempt is counted apart, not as «no alerts»', (t) async {
    final list = [for (final (i, s) in ['submitted', 'void', 'graded'].indexed) ProctorAttemptItem.fromJson(xwAttempt(i + 1, s, risk: s == 'void' ? 9 : 0))];
    expect([list.where(proctorClean).length, list.where(proctorCancelled).length], [2, 1]);
    await expectNoLayoutErrors(t, () => page(ProctorGroup.all, list: list), act: (t) async => expect(find.text(xw('xw_p4_s_void')), findsWidgets));
  });
  testWidgets('read-only, loading, failed', (t) async {
    await expectNoLayoutErrors(t, () => page(ProctorGroup.decide, readOnly: true));
    await expectNoLayoutErrors(t, () => page(ProctorGroup.decide, loading: true));
    await expectNoLayoutErrors(t, () => page(ProctorGroup.decide, error: 'تعذّر الاتصال بالخادم'));
  });
}
