// VISUAL review renders (not a CI suite): exams redesign P6 next to the mock-ups t07 – t11 (Arabic, 390 and 1360 wide),
// into test/visual/goldens/xw_p6_*.png. Compared by eye.
//
//   flutter test test/visual/exam_ws_p6_golden_test.dart --update-goldens [--plain-name t08]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show keyViewAnswers;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/workspace/results/student_paper_page.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/reopen_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/results_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/archive_view.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

const _base = '/api/v1/exam';
final _shot = GlobalKey();

Future<void> _fonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }

  for (final (f, a) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(f, a);
  }
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  final sdk = '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (c, w) => RepaintBoundary(key: _shot, child: Directionality(textDirection: TextDirection.rtl, child: w!)),
      home: child,
    ),
  );
}

Future<void> _render(WidgetTester t, String name, Widget Function() build, {double phone = 2000, double wide = 1300, Future<void> Function(WidgetTester)? act}) async {
  debugDisableShadows = false;
  final fake = FakeApi({
    'GET $_base/exams/9': (_) => xwExam(round: 3),
    'GET $_base/exams/9/attempts': (_) => xwAttempts(round: 3),
    'GET $_base/exams/9/analytics': (_) => xwAnalytics,
    'GET $_base/exams/9/degrees': (_) => {'items': []},
    'GET $_base/exams/9/rounds': (_) => xwRounds,
    'GET /api/v1/courses/7/students': (_) => [for (final e in xwNameMap.entries) {'id': e.key, 'name': e.value}],
    'GET $_base/attempts/101/review': (_) => xwReview(),
    'GET $_base/attempts/101/key-view': (_) => xwKeyView,
  }, latency: const Duration(milliseconds: 5))
    ..install();
  PaperOrder.remember(9, PaperOrder.fromBoard(xwBoard().stats.entries, xwSources().siblings));
  try {
    for (final size in [Size(390, phone), Size(1360, wide)]) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_host(build()));
      await _settle(t);
      if (act != null) await act(t);
      expect(t.takeException(), isNull, reason: '$name ${size.width}');
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/xw_p6_${name}_${size.width.toInt()}.png'));
    }
  } finally {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    fake.uninstall();
    debugDisableShadows = true;
    t.view.reset();
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 25; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
}

/// The frame's job (P3): the canvas, the gutter, the now card above the body.
Widget _page(Widget Function(BuildContext) body) => T2Scope(
    child: Builder(
        builder: (c) => Scaffold(
            backgroundColor: c.colors.background,
            body: SingleChildScrollView(padding: EdgeInsets.all(AppSpace.gutter(MediaQuery.sizeOf(c).width)), child: Builder(builder: body)))));

Widget _sheet(Widget Function() sheet) => _page((c) => Center(child: TextButton(onPressed: () => showWsSheet<void>(c, (_) => sheet()), child: const Text('go'))));
Future<void> _go(WidgetTester t) async {
  await t.tap(find.text('go'));
  await _settle(t);
}

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    loadXwSidecars();
    await _fonts();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  ExamWsContext ws() => ExamWsContext.fake(raw: xwExam(round: 3), now: xwNow);

  testWidgets('t07', (t) => _render(t, 't07', () => _page((c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [ResultsNowCard(ws: ws()), AppSpace.gapLg, const ResultsTab().build(c, ws())]))));

  testWidgets('t08', (t) => _render(t, 't08', () => StudentPaperPage(facts: ExamWsFacts.fromJson(xwExam()), attemptId: 101, now: xwNow)));

  testWidgets('t09', (t) {
    final people = KeyPerson.of(xwBoard(open: 2));
    return _render(t, 't09', () => _sheet(() => KeySendPanel(subtitle: 'اختبار الوحدة الثانية · الدفعة الحالية', people: people, publishes: true, onPreview: (_, _) {})),
        phone: 900, wide: 900, act: _go);
  });

  testWidgets('t09 preview', (t) {
    final people = KeyPerson.of(xwBoard());
    return _render(t, 't09b', () => _sheet(() => KeyPreviewSheet(people: people, first: people.first, load: (_) async => (answers: keyViewAnswers(xwKeyView), error: null))),
        phone: 1100, wide: 900, act: _go);
  });

  testWidgets('t10', (t) => _render(
      t,
      't10',
      () => _page((c) => ArchiveView(
          info: RoundsInfo.fromJson(xwRounds),
          selection: const PeriodSelection({'r1-202611030800', 'r1-202611050800', 'r2-202611100800'}),
          onSelection: (_) {},
          onAction: (_, _) {},
          onShow: () {},
          export: ArchiveExport(onFormat: (_) {}, onColumns: (_) {}, onExport: () {}, onStudio: () {}))),
      phone: 1300,
      wide: 800));

  testWidgets('t11', (t) {
    final p = ReopenPreview.fromJson(xwReopenPreview(unfinished: 0));
    final g = ExamWsGuards(ExamWsFacts.fromJson(xwExam(published: true, keySent: true)), now: xwNow);
    return _render(
        t,
        't11',
        () => _sheet(() => ReopenPanel(
            preview: p,
            sameGuard: g.canReopenContinue(p),
            newGuard: g.canReopenNewRound(p),
            now: xwNow,
            pickEnd: (_, _) async => DateTime.utc(2026, 12, 23, 18),
            onSubmit: (_) async => EngineResult.ok(const {}),
            onWithdraw: () {})),
        phone: 1200,
        wide: 1100, act: (t) async {
      await _go(t);
      await t.tap(find.byKey(const ValueKey('xw.reopen.end')));
      await _settle(t);
    });
  });
}
