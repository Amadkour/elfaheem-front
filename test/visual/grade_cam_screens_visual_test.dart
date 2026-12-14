// Grade Cam screens (D-2341) rendered to PNG for review by eye: Arabic, 390x844, light (home and the camera chrome
// also dark). Not a CI suite:
//
//   flutter test test/visual/grade_cam_screens_visual_test.dart --update-goldens
//
// The goldens land OUTSIDE the repository, in <nextbrain>/_gradecam_data/ui_shots/.
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_sheet.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_camera_chrome.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_common.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_covers_list.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_finish.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_home.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_mapping.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_problem_dialogs.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_setup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'home_screens_golden_test.dart' show pubspecFonts;

const _out = '../../../../_gradecam_data/ui_shots';
const _subject = 'مبادئ الإحصاء - الفرقة الثالثة';
const _setup = GcSetup(subject: _subject, questions: 6, questionMax: [5, 5, 5, 5, 6, 6], courseworkMax: 20, practical: false, halfMarks: true);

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

/// A paper-like crop image (a white strip with ruled lines and a dark scribble) standing for a photographed cell.
Future<Uint8List> _crop() async {
  final rec = ui.PictureRecorder();
  final cv = Canvas(rec);
  cv.drawRect(const Rect.fromLTWH(0, 0, 240, 80), Paint()..color = const Color(0xFFF4F1E8));
  final line = Paint()..color = const Color(0xFF9AA0A6)..strokeWidth = 1;
  for (var y = 20.0; y < 80; y += 20) {
    cv.drawLine(Offset(0, y), Offset(240, y), line);
  }
  final ink = Paint()..color = const Color(0xFF1B2A6B)..strokeWidth = 4..style = PaintingStyle.stroke;
  cv.drawPath(Path()..moveTo(30, 60)..quadraticBezierTo(60, 5, 90, 55)..quadraticBezierTo(120, 70, 150, 20)..lineTo(200, 58), ink);
  final img = await rec.endRecording().toImage(240, 80);
  return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

final _shot = GlobalKey();

void main() {
  late Uint8List crop;
  setUpAll(() async {
    translation = (await rootBundleJson());
    await _loadFonts();
  });

  Widget host(Widget child, {required bool dark, bool scaffold = true}) {
    final theme = ThemeConfigProvider(api: ApiClient());
    return ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        darkTheme: theme.materialTheme(dark: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(key: _shot, child: scaffold ? Scaffold(body: SafeArea(child: child)) : Material(color: Colors.black, child: child)),
      ),
    );
  }

  Future<void> shot(WidgetTester tester, String name, Widget child, {bool dark = false, bool scaffold = true}) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(child, dark: dark, scaffold: scaffold));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final e = tester.takeException();
    if (e != null) fail('$name: $e');
    await expectLater(find.byKey(_shot), matchesGoldenFile('$_out/$name.png'));
  }

  testWidgets('grade cam screens', (tester) async {
    final prevLang = AppConfig.lang;
    AppConfig.lang = 'ar';
    addTearDown(() {
      AppConfig.lang = prevLang;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    crop = (await tester.runAsync(_crop))!;

    final sessions = [
      for (var i = 0; i < 3; i++)
        GcSessionSummary(id: 's$i', title: 'مبادئ الإحصاء - الفرقة ${i + 1}', mode: GcMode.entry, covers: 120 + i * 30, clean: 110 + i * 28, review: 10 + i, updatedAt: DateTime.utc(2026, 12, 1 + i, 9, 30)),
    ];
    final home = GcHomeBody(mode: GcMode.entry, unfinished: sessions.first, past: sessions.skip(1).toList(), onStart: () {}, onResume: (_) {}, onOpenPast: (_) {});
    await shot(tester, '01_home_ar_light', home);
    await shot(tester, '01_home_ar_dark', home, dark: true);
    await shot(tester, '01_home_empty_ar_light', GcHomeBody(mode: GcMode.review, onStart: () {}, onResume: (_) {}, onOpenPast: (_) {}));

    await shot(tester, '02_setup_entry_ar_light', GcSetupForm(mode: GcMode.entry, initial: _setup, onContinue: (_) {}));
    await shot(tester, '02_setup_review_ar_light', GcSetupForm(mode: GcMode.review, sheetName: 'نتائج_الفرقة_الثالثة.xlsx', initial: _setup, onUploadSheet: () {}, onContinue: (_) {}));

    await shot(
        tester,
        '03_mapping_ar_light',
        GcColumnMappingBody(
          headers: const ['رقم الجلوس', 'اسم الطالب', 'التحريري', 'أعمال السنة', 'المجموع'],
          previewRows: [
            for (var i = 0; i < 3; i++) ['${2024510 + i}', 'محمد أحمد عبد الرحمن', '${40 + i}', '17.5', '${57 + i}'],
          ],
          guess: const GcColumnMap(code: 0, written: 2, coursework: 3, total: 4, name: 1),
          duplicateCodes: const ['2024511'],
          onConfirm: (_) {},
        ));

    Widget camera({GcHint hint = GcHint.none, bool reader = false, bool last = true}) => Stack(fit: StackFit.expand, children: [
          GcCameraChrome(
            preview: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C1F22), Color(0xFF0A0B0C)]))),
            subject: _subject,
            covers: 87,
            clean: 81,
            review: 6,
            hint: hint,
            last: last ? const GcLastResult(seq: 87, seat: '2024511', written: 47.5, coursework: 17.5, total: 65, status: GcCoverStatus.clean) : null,
            acceptedTick: 0,
            torchAvailable: true,
            canUndo: last,
            onPause: () {},
            onTorch: () {},
            onCovers: () {},
            onCapture: () {},
            onUndo: () {},
            onOpenLast: () {},
          ),
          if (reader) const Positioned(top: 120, left: 16, right: 16, child: GcReaderNotice()),
        ]);
    await shot(tester, '04_camera_hint_ar_light', camera(hint: GcHint.noCover, last: false), scaffold: false);
    await shot(tester, '04_camera_last_ar_light', camera(hint: GcHint.reading), scaffold: false);
    await shot(tester, '04_camera_last_ar_dark', camera(hint: GcHint.reading), dark: true, scaffold: false);
    await shot(tester, '04_camera_reader_unavailable_ar_light', camera(reader: true), scaffold: false);
    await shot(
        tester,
        '04_camera_paused_ar_light',
        GcCameraChrome(preview: const ColoredBox(color: Color(0xFF0A0B0C)), subject: _subject, covers: 87, clean: 81, review: 6, paused: true, onResume: () {}, onExit: () {}),
        scaffold: false);

    Widget sheet(Widget w) => SingleChildScrollView(child: w);
    await shot(tester, '05_problem_code_not_found_ar_light', sheet(GcCodeNotFoundBody(code: '2024510', crop: crop, suggestions: const ['2024511', '2024501'], onChoose: (_) {})));
    await shot(tester, '05_problem_mismatch_ar_light', sheet(GcMismatchBody(diff: const GcMarkDiff(GcMark.written, cover: 40, sheet: 41), crop: crop, onChoose: (_) {})));
    await shot(
        tester,
        '05_problem_arith_ar_light',
        sheet(GcArithErrorBody(issues: const [GcArithIssue(GcCheck.sumQuestions, computed: 41, written: 40)], crops: [crop], onMisread: () {}, onCoverError: () {})));
    await shot(tester, '05_problem_duplicate_ar_light', sheet(GcDuplicateBody(seat: '2024511', earlierSeq: 7, onChoose: (_) {})));
    await shot(
        tester,
        '05_problem_needs_look_ar_light',
        sheet(GcNeedsLookBody(
          items: [GcLookItem(cell: const GcCell(GcField.question, 2), crop: crop, cands: const [GcCand(4, .5), GcCand(9, .3), GcCand(4.5, .2)], maxValue: 6)],
          halfMarks: true,
          onDone: (_) {},
        )));

    final covers = [
      for (var i = 0; i < 14; i++)
        GcCoverItem(id: 'c$i', seq: i + 1, seat: '${2024500 + i}', written: 40 + i % 9, coursework: 17.5, total: 57.5 + i % 9, status: GcCoverStatus.values[i % GcCoverStatus.values.length]),
    ];
    await shot(tester, '06_covers_list_ar_light', GcCoversListBody(covers: covers, onOpen: (_) {}));

    await shot(tester, '07_finish_entry_ar_light', GcFinishBody(mode: GcMode.entry, covers: 87, clean: 81, review: 6, onExportSheet: () {}, onExportReport: () {}, onFinish: () {}));
    await shot(
        tester,
        '07_finish_review_ar_light',
        sheet(GcFinishBody(
          mode: GcMode.review,
          covers: 87,
          clean: 81,
          review: 6,
          changes: [for (var i = 0; i < 3; i++) GcReportChange(code: '${2024500 + i}', field: 'written', oldValue: 40, newValue: 41)],
          coverErrors: const [GcReportCoverError(code: '2024503', problem: 'مجموع الأسئلة لا يطابق التحريري')],
          neverScanned: const ['2024590', '2024591'],
          onExportSheet: () {},
          onExportReport: () {},
          onFinish: () {},
        )));
  });
}

Future<Map<String, dynamic>> rootBundleJson() async => jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
