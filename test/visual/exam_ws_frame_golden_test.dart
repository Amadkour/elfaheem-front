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
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_grading_samples.dart' show batch, gradingApi, gradingWs;
import '../support/xw_live_sample.dart' as live;
import '../support/xw_results_sample.dart' as res;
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

Widget _ws(ExamStage s, {bool paper = false}) => _page(wsSample(s, paper: paper));

/// The whole page as the registry mounts it: the stage's card and the body of its first tab.
Widget _page(ExamWsContext ws) {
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
  // every other stage over a fake server: what the registry puts above the tabs and in them
  Future<void> served(WidgetTester t, String name, Map<String, dynamic Function(dynamic)> routes, ExamWsContext Function() ws) async {
    final fake = FakeApi({for (final e in routes.entries) e.key: (o) => e.value(o)}, latency: Duration.zero)..install();
    addTearDown(fake.uninstall);
    await _render(t, name, () => _page(ws()));
  }

  const ex = '/api/v1/exam/exams';
  for (final paused in [false, true]) {
    testWidgets(paused ? 'page paused' : 'page live', (t) {
      final raw = live.xwExam(paused: paused);
      return served(t, paused ? 'page_paused' : 'page_live', {'GET $ex/${raw['id']}/board': (_) => live.xwBoard(paused: paused)},
          () => ExamWsContext.fake(raw: raw, now: live.xwNow, course: 'الفيزياء ٢ ثانوي'));
    });
  }
  testWidgets('page results', (t) => served(
      t,
      'page_results',
      {
        'GET $ex/9': (_) => res.xwExam(),
        'GET $ex/9/attempts': (_) => res.xwAttempts(),
        'GET $ex/9/analytics': (_) => res.xwAnalytics,
        'GET $ex/9/degrees': (_) => {'items': const []},
        'GET $ex/9/rounds': (_) => res.xwRounds,
        'GET /api/v1/courses/7/students': (_) => [for (final e in res.xwNameMap.entries) {'id': e.key, 'name': e.value}],
      },
      () => ExamWsContext.fake(raw: res.xwExam(), now: res.xwNow, course: 'الرياضيات ٣ ثانوي')));
  testWidgets('page grading', (t) async {
    final api = gradingApi()..install();
    addTearDown(api.uninstall);
    await _render(t, 'page_grading', () => _page(gradingWs()));
  });
  testWidgets('page papers', (t) async {
    final api = gradingApi(batches: [batch()])..install();
    addTearDown(api.uninstall);
    await _render(t, 'page_papers', () => _page(gradingWs(paper: true)));
  });
  for (final s in [ExamStage.printing, ExamStage.sat]) {
    testWidgets('page ${s.name}', (t) => served(t, 'page_${s.name}', {
          'POST $ex/7/print-plan': (_) => {
                'items': [
                  for (final (i, n) in res.xwNameMap.values.indexed)
                    {
                      'copy_no': i + 1,
                      'form': i.isEven ? 'أ' : 'ب',
                      'pages': const [],
                      'student': {
                        'id': i + 1,
                        'name': n,
                        'identifiers': [if (i != 2) {'label_ar': 'رقم الجلوس', 'label_en': 'Seat number', 'value': '${14 + i}'}],
                      },
                    },
                ],
              },
        }, () => wsSample(s, paper: true)));
  }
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
