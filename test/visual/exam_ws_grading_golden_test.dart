// VISUAL review renders (not a CI suite): the التصحيح tab of the exam workspace (exams redesign P5, T06 / T13) at
// 390 and 1160 (the workspace's body beside the rail of a 1360 window), ar, into test/visual/goldens/exam_ws_grading_*.png.
// Compare by eye with D:/platform/EXAMS_REDESIGN/png/t06_ws_grading_*.png.
//
//   flutter test test/visual/exam_ws_grading_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/xw_grading_samples.dart';
import '../support/xw_strings.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  return '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
}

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
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

Future<void> _render(WidgetTester tester, String name, FakeApi api, ExamWsContext Function() ws, {Future<void> Function()? act}) async {
  mockRequestPlugins();
  api.install();
  addTearDown(api.uninstall);
  addTearDown(tester.view.reset);
  AppConfig.lang = 'ar';
  final theme = ThemeConfigProvider(api: ApiClient());
  for (final (w, h) in const [(390.0, 2300.0), (1208.0, 1250.0)]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(w, h);
    final c = ws();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ThemeConfigScope(
      provider: theme,
      child: RepaintBoundary(
        key: _shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.materialTheme(dark: false),
          builder: (_, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Builder(
            builder: (context) => Scaffold(
              backgroundColor: context.colors.background,
              body: SingleChildScrollView(
                padding: EdgeInsets.all(w < 600 ? 14 : 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const GradingTab().nowCard(context, c)!,
                  const SizedBox(height: 16),
                  const GradingTab().build(context, c),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await act?.call();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/exam_ws_grading_${name}_${w < 600 ? 390 : 1360}.png'));
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    loadXwSidecars();
  });

  testWidgets('queue', (t) => _render(t, 'queue', gradingApi(), gradingWs));
  testWidgets(
      'auto',
      (t) => _render(t, 'auto', gradingApi(items: const [], answers: const {'none': 680}, appeals: const [], attempts: [for (var i = 1; i <= 34; i++) attempt(i, score: 15)]),
          () => gradingWs(open: 0)));
  testWidgets(
      'paper',
      (t) => _render(
          t,
          'paper',
          gradingApi(omrItems: [omrItem(1, 'bubble'), omrItem(2, 'bubble', student: 104, page: 9), omrItem(3, 'identifier', student: null)], batches: [batch(pending: 0)], appeals: const []),
          () => gradingWs(paper: true)));
  testWidgets(
      'appeals',
      (t) => _render(t, 'appeals', gradingApi(), gradingWs, act: () async {
            await t.tap(find.descendant(of: find.byKey(const ValueKey('xw.grading.appeals.504')), matching: find.text('راجِع')));
          }));
}
