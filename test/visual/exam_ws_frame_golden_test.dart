// VISUAL review renders (not a CI suite): the exam workspace of P3 beside png/t03*, t04*, t14* — the draft, the
// scheduled exam, the settings and the send sheet, at 390 and 1360 wide in Arabic, into test/visual/goldens/exam_ws_*.
//
//   flutter test test/visual/exam_ws_frame_golden_test.dart --update-goldens [--plain-name draft]
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/publish_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/settings_page.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import 'home_screens_golden_test.dart' show pubspecFonts;

final _shot = GlobalKey();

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
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll(r'\', '/');
  await load('MaterialIcons', ['${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
}

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (context, w) => RepaintBoundary(key: _shot, child: Directionality(textDirection: TextDirection.rtl, child: w!)),
      home: T2Scope(child: child),
    ),
  );
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build, {double phoneH = 1900, double wideH = 1130}) async {
  debugDisableShadows = false;
  try {
    for (final size in [Size(390, phoneH), Size(1360, wideH)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(build()));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/exam_ws_${name}_${size.width.toInt()}.png'));
    }
  } finally {
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    tester.view.reset();
  }
}

Widget _ws(ExamStage s, {bool paper = false}) {
  final ws = wsSample(s, paper: paper);
  return Builder(
      builder: (context) => Scaffold(
          backgroundColor: context.colors.background,
          body: SafeArea(child: ExamWorkspaceView(ws: ws, tab: examFirstTab(ws.stage), onTab: (_) {}, onAction: (_) {}, onBack: () {}))));
}

void main() {
  setUpAll(() async {
    loadXwSidecars();
    await _loadFonts();
  });
  setUp(() {
    mockRequestPlugins();
    AppConfig.disableList = [];
    AppConfig.lang = 'ar';
  });

  testWidgets('draft', (t) => _render(t, 'draft', () => _ws(ExamStage.draft)));
  testWidgets('scheduled', (t) => _render(t, 'scheduled', () => _ws(ExamStage.scheduled), phoneH: 1540));
  testWidgets('results', (t) => _render(t, 'results', () => _ws(ExamStage.results), phoneH: 900, wideH: 800));
  testWidgets('settings', (t) async {
    final fake = FakeApi({
      'GET /api/v1/exam/exams/7/live-settings': (_) => wsLiveSettings(),
      'GET /api/v1/exam/exams/7/proctoring': (_) => {
            'exam_id': 7,
            'options': {'preset': 'standard'},
            'effective': {'limits': const <String, dynamic>{}},
          },
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    await _render(t, 'settings', () => WsSettingsPage(ws: wsSample(ExamStage.live)), phoneH: 1700, wideH: 1500);
  });
  testWidgets('publish', (t) async {
    final view = wsExamView(wsExam(ExamStage.draft))!;
    await _render(t, 'publish', () => Scaffold(body: WsPublishSheet(view: view, students: 34, now: wsNow, onSend: (_) async => null)), phoneH: 844, wideH: 844);
  });
}
