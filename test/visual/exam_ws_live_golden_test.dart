// VISUAL review renders (not a CI suite): exams redesign P4 — T05 live, T05b paused, T12 the proctor report and the
// student sheet — at 390 and 1360, Arabic, into test/visual/goldens/xw_p4_*.png. Compared by eye with
// D:/platform/EXAMS_REDESIGN/png/t05*, t12*.
//
//   flutter test test/visual/exam_ws_live_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_view.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_bar.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_student_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_live_sample.dart';
import '../support/xw_strings.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  final root = Platform.environment['FLUTTER_ROOT'] ?? exe.substring(0, exe.indexOf('/bin/cache/'));
  await load('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
}

final _shot = GlobalKey();

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (context, w) => RepaintBoundary(key: _shot, child: Directionality(textDirection: TextDirection.rtl, child: w!)),
      home: child,
    ),
  );
}

Future<void> _render(WidgetTester t, String name, Widget Function() build, {double phone = 1900, double wide = 900}) async {
  AppConfig.lang = 'ar';
  debugDisableShadows = false;
  try {
    for (final size in [Size(390, phone), Size(1248, wide)]) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_host(Scaffold(
          body: SingleChildScrollView(padding: EdgeInsets.all(size.width < 600 ? 14 : 44), child: build()))));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/xw_p4_${name}_${size.width < 600 ? 390 : 1360}.png'));
    }
  } finally {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 4));
    debugDisableShadows = true;
    t.view.reset();
  }
}

/// T05's five rows, with the counts of 62 in the bar.
Widget _live({bool paused = false}) {
  final b = ExamBoard.fromJson(xwBoard(paused: paused));
  final five = ExamBoard.fromJson(xwBoard(paused: paused, rows: [
    xwRow(1, 'سارة محمود', 'locked', answered: 7, flags: 3, lock: 'policy:leave'),
    xwRow(3, 'يوسف أحمد', paused ? 'paused' : 'sitting', answered: 16, flags: 2),
    xwRow(5, 'عمر حسن', paused ? 'paused' : 'sitting', answered: 9),
    xwRow(4, 'مريم خالد', 'submitted', answered: 20, submitted: xwNow.subtract(const Duration(minutes: 10))),
    xwRow(6, 'ليلى نبيل', 'not_started'),
  ]));
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    LiveControlBarView(
      counts: b.counts,
      endsAt: xwNow.add(const Duration(minutes: 22, seconds: 14)),
      paused: paused,
      pausedAt: paused ? xwNow.subtract(const Duration(minutes: 3)) : null,
      now: () => xwNow,
      canExtend: paused ? const Guard.no('exam_paused', 'xw_why_paused') : const Guard.ok(),
      onPause: () async {},
      onResume: () async {},
      onExtend: () async {},
      onEnd: () async {},
    ),
    const SizedBox(height: 24),
    LiveStudentsView(
      board: five,
      stage: paused ? ExamStage.paused : ExamStage.live,
      endsAt: xwNow.add(const Duration(minutes: 22)),
      onFilter: (_) {},
      onRow: (_) {},
      onUnlock: (_) async {},
      onReport: () {},
      onPick: () {},
      onGrade: () {},
      onSettings: () {},
    ),
  ]);
}

Widget _report(ProctorGroup g) => WsProctorView(
      examTitle: 'الدوال الأسية',
      stage: ExamStage.live,
      options: ProctorOptions.fromJson((xwExam()['settings'] as Map)['proctoring']),
      items: parseProctorAttempts(xwProctorList()),
      names: xwNames,
      reports: {for (final i in const [1, 2]) i: ProctorReport.fromJson(xwProctorReport(i))},
      group: g,
      onGroup: (_) {},
      rounds: const [1, 2],
      currentRound: 2,
      onRound: (_) {},
      onAction: (_, _) async {},
      onOpen: (_) {},
      onBack: () {},
      onExport: () {},
      onSettings: () {},
    );

void main() {
  setUpAll(() async {
    loadXwSidecars();
    await _loadFonts();
  });
  testWidgets('t05 live', (t) => _render(t, 't05', _live));
  testWidgets('t05b paused', (t) => _render(t, 't05b', () => _live(paused: true)));
  testWidgets('t12 report', (t) => _render(t, 't12', () => _report(ProctorGroup.decide), phone: 1400));
  testWidgets('t12 alerts', (t) => _render(t, 't12_alerts', () => _report(ProctorGroup.alerts), phone: 1500));
  testWidgets('sheets', (t) => _render(t, 'sheets', () {
        final row = ExamBoard.fromJson(xwBoard()).rows.first;
        return Wrap(spacing: 24, runSpacing: 24, children: [
          SizedBox(width: 362, height: 760, child: LiveStudentSheet(row: row, guard: const Guard.ok())),
          SizedBox(width: 362, height: 560, child: LiveExtendSheet(title: 'الدوال الأسية', onSubmit: (_) async => null)),
          const SizedBox(width: 362, height: 560, child: LiveEndSheet(title: 'الدوال الأسية', sitting: 24)),
        ]);
      }));
}
