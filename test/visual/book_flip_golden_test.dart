// VISUAL review renders of the book reader (D-1926): the closed cover, the cover half open on its hinge, a page
// mid-curl and the resting spread at 1360x900, and the same on a 390x844 phone, in Arabic (a right-to-left book),
// into test/visual/goldens/book_*.png. Not a CI suite; compared by eye.
//
//   flutter test test/visual/book_flip_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/book/book_flip_view.dart';
import 'package:flutter_test/flutter_test.dart';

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

const _para = 'العلم نور، والقراءة مفتاحه. في هذا الفصل نتعرّف على أساسيات الموضوع خطوة بخطوة، '
    'ونضرب الأمثلة من الحياة اليومية حتى تتضح الفكرة، ثم نختم بأسئلة قصيرة للمراجعة. ';

/// A printed page: running head, chapter title on odd pages, body text, folio.
Widget _page(BuildContext context, int i) {
  if (i == 0) {
    return Container(
      color: const Color(0xFF16424A),
      padding: const EdgeInsets.all(28),
      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.auto_stories_rounded, size: 64, color: Color(0xFFF2B33D)),
        SizedBox(height: 24),
        Text('أساسيات الفيزياء', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'tajawal', fontSize: 30, color: Color(0xFFFFF7E8), fontWeight: FontWeight.w800)),
        SizedBox(height: 10),
        Text('الصف الثالث الثانوي', style: TextStyle(fontFamily: 'tajawal', fontSize: 15, color: Color(0xFFF2B33D))),
      ]),
    );
  }
  return LayoutBuilder(builder: (context, box) {
    final s = box.maxWidth / 300;
    return Padding(
      padding: EdgeInsets.fromLTRB(26 * s, 22 * s, 26 * s, 16 * s),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('الفصل ${(i + 1) ~/ 2}', style: TextStyle(fontFamily: 'tajawal', fontSize: 7 * s, color: const Color(0xFF8A8172))),
          SizedBox(height: 10 * s),
          if (i.isOdd) ...[
            Text('الحركة والقوة', style: TextStyle(fontFamily: 'tajawal', fontSize: 17 * s, fontWeight: FontWeight.w800, color: const Color(0xFF1E2A2E))),
            SizedBox(height: 8 * s),
          ],
          Expanded(
            child: Text(_para * 8,
                overflow: TextOverflow.fade,
                textAlign: TextAlign.justify,
                style: TextStyle(fontFamily: 'tajawal', fontSize: 8.6 * s, height: 1.55, color: const Color(0xFF26302F))),
          ),
          SizedBox(height: 6 * s),
          Text('$i', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'tajawal', fontSize: 7.5 * s, color: const Color(0xFF8A8172))),
        ]),
      ),
    );
  });
}

Future<void> _shot(WidgetTester tester, String name, Size size, void Function(BookFlipController c) pose,
    {int initial = 3}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final c = BookFlipController();
  await tester.pumpWidget(ThemeConfigScope(
    provider: ThemeConfigProvider(api: ApiClient()),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(child: Directionality(
        textDirection: TextDirection.rtl,
        child: BookFlipView(
          key: ValueKey(name),
          pageCount: 40,
          pageAspect: 0.7,
          initialPage: initial,
          startOpen: initial > 0,
          controller: c,
          rtl: true,
          pageBuilder: _page,
        ),
      )),
    ),
  ));
  await tester.pump();
  pose(c);
  await tester.pump();
  await expectLater(find.byType(BookFlipView), matchesGoldenFile('goldens/book_$name.png'));
}

void main() {
  setUpAll(() async {
    AppConfig.lang = 'ar';
    await _loadFonts();
  });

  const wide = Size(1360, 900), phone = Size(390, 844);
  for (final (tag, size) in [('wide', wide), ('phone', phone)]) {
    testWidgets('book $tag', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      await _shot(tester, '${tag}_closed', size, (c) => c.debugPose(cover: 0), initial: 0);
      await _shot(tester, '${tag}_cover_half', size, (c) => c.debugPose(cover: 0.42), initial: 0);
      await _shot(tester, '${tag}_spread', size, (c) => c.debugPose());
      await _shot(tester, '${tag}_first', size, (c) => c.debugPose(), initial: 1);
      await _shot(tester, '${tag}_curl40', size, (c) => c.debugPose(turn: 0.4));
      await _shot(tester, '${tag}_curl15', size, (c) => c.debugPose(turn: 0.15));
      await _shot(tester, '${tag}_back70', size, (c) => c.debugPose(turn: 0.7, forward: false));
    });
  }
}
