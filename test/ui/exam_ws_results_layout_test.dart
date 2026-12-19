// Exams redesign P6 (T07 + T10): the results tab's body, its now card, the archive and the export panel at 320 × 640 and
// 1400 × 900, ar / en, text × 1.3; and that a student's paper and the model answer are one tap away.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/results_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/archive_view.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_view.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _base = '/api/v1/exam';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  Widget page(Widget w) => SingleChildScrollView(padding: const EdgeInsets.all(12), child: w);
  ResultTool tool(String id) => ResultTool(id: id, icon: Icons.key_rounded, label: 'نموذج الإجابة لم يُرسل إلى أحد من الطلاب بعد', action: 'أرسله للطلاب الآن', onTap: () {});

  testWidgets('figures, table, distribution, hardest questions, tools', (t) async {
    await expectNoLayoutErrors(
        t,
        () => page(ResultsView(
              board: xwBoard(open: 2),
              absent: const ['هبة سمير', 'طارق زكي'],
              tools: [tool('key'), tool('lab')],
              moreTools: [tool('log')],
              onOpen: (_, _) {},
              onFixKey: (_) {},
              onQuestions: () {},
            )), act: (t) async {
      await t.ensureVisible(find.byKey(const ValueKey('xw.res.showAll')));
      await t.tap(find.byKey(const ValueKey('xw.res.showAll')));
      await t.pump();
      expect(find.byKey(const ValueKey('xw.res.absent')), findsOneWidget);
    });
  });

  testWidgets('the now card: publish with the parents, the model answer beside it', (t) async {
    await expectNoLayoutErrors(t, () => page(ResultsNowCard(ws: ExamWsContext.fake(raw: xwExam(), now: xwNow))));
    AppConfig.lang = 'ar';
    final log = <String>[];
    await t.pumpWidget(layoutHost(page(ResultsNowCard(ws: ExamWsContext.fake(raw: xwExam(), now: xwNow, log: log)))));
    await t.tap(find.byKey(const ValueKey('xw.now.secondary')));
    await t.pump();
    expect(log, ['sheet:sendKey']);
  });

  testWidgets('the archive: three rounds, periods under the first, the merge note, the export panel', (t) async {
    final info = RoundsInfo.fromJson(xwRounds);
    await expectNoLayoutErrors(
        t,
        () => page(ArchiveView(
              info: info,
              selection: const PeriodSelection({'r1-202611030800', 'r1-202611050800', 'r2-202611100800'}),
              onSelection: (_) {},
              onAction: (_, _) {},
              onShow: () {},
              export: ArchiveExport(onFormat: (_) {}, onColumns: (_) {}, onExport: () {}, onStudio: () {}),
            )), act: (t) async {
      await t.ensureVisible(find.byKey(const ValueKey('xw.arc.menu.1')));
      await t.tap(find.byKey(const ValueKey('xw.arc.menu.1')));
    });
  });

  test('the five bands are in marks for a common full mark, and the export switches drop and sort', () {
    final b = xwBoard();
    expect([for (final x in resultBands(b.stats)) x.label], ['0–9', '10–12', '13–15', '16–18', '19–20']);
    expect([for (final x in resultBands(b.stats)) x.count], [2, 1, 3, 4, 2]);
    final x = archiveExport(b, const ArchiveColumns(info: false, byMark: true));
    expect(x.columns.where((c) => c.id.startsWith('info.')), isEmpty);
    expect((x.rows.first as Map)['student'], 'هنا سامي');
  });

  testWidgets('the tab reads the round; a row tap opens that paper, and the key is one tap away', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1400, 2400);
    addTearDown(t.view.reset);
    final fake = FakeApi({
      'GET $_base/exams/9': (_) => xwExam(),
      'GET $_base/exams/9/attempts': (_) => xwAttempts(),
      'GET $_base/exams/9/analytics': (_) => xwAnalytics,
      'GET $_base/exams/9/degrees': (_) => {'items': []},
      'GET /api/v1/courses/7/students': (_) => [for (final e in xwNameMap.entries) {'id': e.key, 'name': e.value}],
    }, latency: const Duration(milliseconds: 5))
      ..install();
    final log = <String>[];
    final ws = ExamWsContext.fake(raw: xwExam(), now: xwNow, log: log);
    await t.pumpWidget(layoutHost(page(Builder(builder: (c) => const ResultsTab().build(c, ws))), scale: 1));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.tap(find.text('مريم خالد'));
    await t.pump();
    expect(log, ['student:101']);
    expect(PaperOrder.of(9)!.attemptsOf(101).map((a) => a.id), [90, 101]);
    await t.tap(find.byKey(const ValueKey('xw.res.tool.key')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 80));
    }
    expect(find.byKey(const ValueKey('xw.key.send')), findsOneWidget);
    expect(find.text('أرسل إلى ١٢ طالبًا'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    fake.uninstall();
  });
}
