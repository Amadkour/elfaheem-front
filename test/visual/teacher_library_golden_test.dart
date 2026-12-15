// VISUAL review render of the teacher's library page (L2): the grand cabinet with face-out covers, 8 + 5 and
// 30 + 30 with long names, at 390x844 and 1360x900, ar, light, into test/visual/goldens/teacher_library_*.png; and
// the home's bookcase (teacher round 2, L3: large leaning spines, status stickers, kind ribbons) into
// teacher_library_bookcase_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/teacher_library_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_extra.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_library_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart' show teacherShelfJson;

/// The pubspec's font families and their files (as home_screens_golden_test.dart reads them; not imported, so this
/// render does not compile every home).
List<(String, List<String>)> _pubspecFonts(String yaml) {
  final out = <(String, List<String>)>[];
  final family = RegExp(r'^\s*- family:\s*(\S+)\s*$');
  final asset = RegExp(r'^\s*- asset:\s*(\S+)\s*$');
  for (final line in const LineSplitter().convert(yaml)) {
    final f = family.firstMatch(line);
    if (f != null) {
      out.add((f.group(1)!, <String>[]));
      continue;
    }
    final a = asset.firstMatch(line);
    if (a != null && out.isNotEmpty) out.last.$2.add(a.group(1)!);
  }
  return out;
}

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

  for (final (family, assets) in _pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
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
    child: RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        builder: (context, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Builder(builder: (context) => Scaffold(backgroundColor: context.colors.background, body: child)),
      ),
    ),
  );
}

const _longAr = 'الجبر والتفاضل والتكامل للصف الثالث الثانوي العلمي، مجموعة التفوق المكثفة';

Widget _page(TeacherShelf s, {int? coursesTotal, int? booksTotal}) => TeacherLibraryView(
      courses: teacherShelfCourses(s, onOpen: (_) {}),
      books: teacherShelfBooks(s, onOpen: (_) {}),
      coursesTotal: coursesTotal,
      booksTotal: booksTotal,
      onNewCourse: () {},
      onAllCourses: () {},
      onStore: () {},
    );

Widget _bookcase(TeacherShelf s) => SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: TeacherShelfSection(shelf: s, onOpenCourse: (_) {}, onOpenBook: (_) {}, onNewCourse: () {}, onStore: () {}),
    );

Future<void> _render(WidgetTester tester, String name, TeacherShelf s, {int? ct, int? bt, bool bookcase = false}) async {
  AppConfig.lang = 'ar';
  AppConfig.disableList = [];
  debugDisableShadows = false;
  try {
    for (final size in const [Size(390, 844), Size(1360, 900)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(bookcase ? _bookcase(s) : _page(s, coursesTotal: ct, booksTotal: bt)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/teacher_library_${name}_${size.width.toInt()}_ar.png'));
    }
  } finally {
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    final l2 = File('D:/platform/_cd_strings/L2.json');
    if (l2.existsSync()) all.addAll(jsonDecode(l2.readAsStringSync()) as Map<String, dynamic>);
    translation = all;
  });

  testWidgets('bookcase', (t) {
    final j = teacherShelfJson(courses: 8, books: 5);
    final cs = j['courses'] as List;
    for (var i = 0; i < cs.length; i++) {
      (cs[i] as Map)['type'] = i % 3 == 0 ? 'live' : (i % 3 == 1 ? 'recorded' : '');
    }
    ((j['books'] as List)[3] as Map)['status'] = 'hidden';
    return _render(t, 'bookcase', TeacherShelf.fromJson(j)!, bookcase: true);
  });

  testWidgets('8 + 5', (t) => _render(t, 'small', TeacherShelf.fromJson(teacherShelfJson(courses: 8, books: 5))!, ct: 120, bt: 45));

  testWidgets('30 + 30, long names', (t) {
    final j = teacherShelfJson(courses: 30, books: 30);
    final cs = j['courses'] as List;
    for (var i = 0; i < cs.length; i++) {
      final m = cs[i] as Map;
      m['type'] = i % 3 == 0 ? 'live' : (i % 3 == 1 ? 'recorded' : '');
      if (i % 4 == 0) m['name_ar'] = _longAr;
    }
    return _render(t, 'full', TeacherShelf.fromJson(j)!, ct: 120, bt: 45);
  });
}
