// VISUAL review renders (not a CI suite): the paper stage (T13: now card, roster, side card) and the new-exam step 1 (T02)
// at 390x844 and 1360x900, ar, into test/visual/goldens/xw_p7_*.png, to be put next to the mockups.
//
//   flutter test test/visual/exam_ws_paper_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/hub/create/answer_format.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show NewExamPlace;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_parts.dart' show CreateAnswerBody;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart' show ExamCreateWizard;
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart' show OmrTemplateItem;
import 'package:flutter_education_app/features/exams/workspace/paper/paper_roster.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_stage_widgets.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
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

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (context, w) => RepaintBoundary(key: _shot, child: Directionality(textDirection: TextDirection.rtl, child: w!)),
      home: Scaffold(backgroundColor: const Color(0xFFFAF5EE), body: child),
    ),
  );
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build) async {
  final prevLang = AppConfig.lang;
  debugDisableShadows = false;
  final fake = FakeApi(const {}, latency: const Duration(milliseconds: 5))..install();
  try {
    for (final size in const [Size(390, 844), Size(1360, 900)]) {
      AppConfig.lang = 'ar';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(build()));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/xw_p7_${name}_${size.width.toInt()}.png'));
    }
  } finally {
    fake.uninstall();
    AppConfig.lang = prevLang;
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

final _now = DateTime.utc(2026, 12, 18, 10);
ExamWsFacts _facts() => ExamWsFacts.fromJson({
      'id': 7,
      'title': 'اختبار الكهرباء الساكنة',
      'status': 'published',
      'starts_at': _now.add(const Duration(days: 2)).toIso8601String().replaceAll('Z', ''),
      'settings': {'mode': 'offline'},
    }, printed: true);

void main() {
  setUpAll(() async {
    loadXwSidecars();
    await _loadFonts();
  });

  testWidgets('paper stage', (tester) async {
    await _render(
        tester,
        't13',
        () => ListView(padding: const EdgeInsets.all(16), children: [
              PaperNowCard(spec: paperNowSpec(_facts(), now: _now), onScan: () {}),
              const SizedBox(height: 16),
              PaperRosterView(rows: const [
                PaperRosterRow(name: 'يوسف أحمد', studentId: 1, seat: '14', version: 'أ'),
                PaperRosterRow(name: 'مريم خالد', studentId: 2, seat: '15', version: 'ب'),
                PaperRosterRow(name: 'ليلى نبيل', studentId: 3),
              ], onSetSeat: (_) {}),
              const SizedBox(height: 16),
              PaperSideCard(onPrint: () {}, onStudio: () {}, onMail: () {}, onOffline: () {}, printLine: 'نسختان (أ، ب) · كلاسيكي'),
              const SizedBox(height: 16),
              const PaperNoPauseNote(),
            ]));
  });

  testWidgets('create step 1', (tester) async {
    await _render(
        tester,
        't02',
        () => ListView(padding: const EdgeInsets.all(16), children: [
              CreateAnswerBody(formats: AnswerFormat.values, value: AnswerFormat.online, onPick: (_) {}, onFile: () {}, onMarks: () {}, onCopy: () {}),
            ]));
  });

  testWidgets('wizard', (tester) async {
    await _render(
        tester,
        'wizard',
        () => ExamCreateWizard(
            placesLoader: () async => (<NewExamPlace>[(courseId: 7, orgId: null, name: 'الرياضيات ٣ ثانوي')], const <int, String>{}),
            templatesLoader: () async => (items: const <OmrTemplateItem>[], error: null)));
  });
}
