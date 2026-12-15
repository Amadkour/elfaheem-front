// Visual review of the teacher's proctoring report (B9), Arabic, 390 and 1360 wide:
//   flutter test test/visual/proctor_report_golden_test.dart --update-goldens
// → test/visual/goldens/proctor_report_<list|report>_<390|1360>.png
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final root = Platform.environment['FLUTTER_ROOT'];
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  final sdk = (root != null && root.isNotEmpty) ? '$root/bin/cache/artifacts/material_fonts' : '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();

final _items = parseProctorAttempts({
  'items': [
    {'attempt_id': 2, 'student_id': 102, 'state': 'locked', 'risk_score': 12, 'lock_reason': 'leave_timeout', 'needs_review': true, 'photos': 3, 'counts': {'leave': 3, 'no_face': 2}},
    {'attempt_id': 3, 'student_id': 103, 'state': 'in_progress', 'risk_score': 4, 'needs_review': true, 'photos': 1, 'counts': {'looking_away': 3}},
    {'attempt_id': 4, 'student_id': 104, 'attempt_no': 2, 'state': 'submitted', 'risk_score': 0, 'photos': 0, 'counts': {}},
  ]
});
const _names = {102: 'عبد الرحمن محمد', 103: 'سارة أحمد', 104: 'يوسف خالد'};

final _report = ProctorReport.fromJson({
  'attempt_id': 2,
  'state': 'locked',
  'risk_score': 12,
  'needs_review': true,
  'lock_reason': 'leave_timeout',
  'student': {'id': 102},
  'proctoring': ProctorOptions.preset('strict').toJson(),
  'timeline': [
    {'id': 1, 'kind': 'leave', 'at': '2026-12-14T10:00:00', 'consequence': 'warn'},
    {'id': 2, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'has_evidence': true, 'evidence_name': 'a.jpg', 'consequence': 'warn'},
    {'id': 3, 'kind': 'leave', 'at': '2026-12-14T10:08:00', 'consequence': 'lock'},
    {'id': 4, 'kind': 'note', 'at': '2026-12-14T10:20:00', 'meta': {'unlocked': true, 'reason': 'انقطع الاتصال عن الطالب'}},
  ],
});

void main() {
  late StorageService storage;
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.disableList = [];
  });

  Widget host(Widget body) {
    final theme = ThemeConfigProvider(api: ApiClient())..debugUseColors(jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
        ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
      ],
      child: ThemeConfigScope(
        provider: theme,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.materialTheme(dark: false),
          builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
          home: RepaintBoundary(
            key: _shot,
            child: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: body)))),
          ),
        ),
      ),
    );
  }

  testWidgets('proctor report', (tester) async {
    final prevLang = AppConfig.lang;
    debugDisableShadows = false;
    try {
      AppConfig.lang = 'ar';
      final pages = <String, Widget>{
        'list': ProctorAttemptsBody(items: _items, names: _names, filter: ProctorFilter.all, onFilter: (_) {}, onOpen: (_) {}),
        'report': ProctorReportBody(report: _report, studentName: _names[102]!, onUnlock: () {}, onRetry: () {}),
      };
      for (final w in const [390.0, 1360.0]) {
        for (final e in pages.entries) {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(w, 1100);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(host(e.value));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/proctor_report_${e.key}_${w.toInt()}.png'));
        }
      }
    } finally {
      AppConfig.lang = prevLang;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
