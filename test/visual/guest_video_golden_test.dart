// VISUAL review renders of the guest video page's parts (D-2328 … D-2331), compared by eye like the other test/visual
// files (NOT a CI suite):
//
//   flutter test test/visual/guest_video_golden_test.dart --update-goldens [--plain-name end]
//
// → test/visual/goldens/guest_video_<scene>_<width>_ar_<light|dark>.png at 390×844 and 1360×900, Arabic, with the
//   production theme (test/visual/fixtures/theme_production.json), real fonts and the G1 sidecar strings.
//   player   a frame with the bar (every button), the same in Audio only (the cover + watermark), a stream error
//   end      the end card: course + two next, teacher only, nothing
//   below    under the player: the course card and the next courses row, then the teacher link
//   code     the access-code gate: idle, a wrong code, locked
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
import 'package:flutter_education_app/features/records/guest_video_parts.dart';
import 'package:flutter_education_app/features/records/records_guests_parts.dart' show GuestWatermark;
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

final _shot = GlobalKey();

GuestCourse _course(int id, String name, {double price = 450, double finalPrice = 300, bool free = false}) =>
    GuestCourse.fromJson({
      'id': id,
      'name_ar': name,
      'is_free': free,
      'price': price,
      'final_price': finalPrice,
      'currency': 'EGP',
      'teacher': {'name': 'د. سارة أحمد', 'username': 'dr.sara'},
    })!;

final _main = _course(1, 'التفاضل والتكامل ٢ — الفصل الدراسي الثاني');
final _next = [
  _course(2, 'المعادلات التفاضلية', finalPrice: 450),
  _course(3, 'الجبر الخطي وتطبيقاته الهندسية', free: true, price: 0, finalPrice: 0),
  _course(4, 'التحليل العددي'),
];

Widget _host(Widget Function(BuildContext) page, {required bool dark}) {
  final theme = ThemeConfigProvider(api: ApiClient());
  theme.debugUseColors(
      jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>);
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      darkTheme: theme.materialTheme(dark: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, w) => RepaintBoundary(
        key: _shot,
        child: Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.colors.background,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
                child: page(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A 16:9 player frame: a dark picture stand-in, [over] on it and the bar at the bottom.
Widget _frame(BuildContext context, {Widget? over, Widget? bar}) {
  final c = context.colors;
  return ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.card),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c.heroShade, c.primary], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Center(child: Icon(Icons.functions_rounded, size: AppIconSize.hero * 2, color: c.onHeroMuted)),
        ),
        ?over,
        if (bar != null) Positioned(left: 0, right: 0, bottom: 0, child: bar),
      ]),
    ),
  );
}

Widget _bar({bool playing = true, bool error = false, bool audio = false}) => GuestPlayerControls(
      playing: playing,
      hasError: error,
      audioOnly: audio,
      scrub: const _Scrub(0.38),
      onPlayPause: () {},
      onBack10: () {},
      onForward10: () {},
      onReload: () {},
      onAudioOnly: () {},
      onFullscreen: () {},
    );

/// The scrub slot's stand-in (G2 puts the controller's VideoProgressIndicator here).
class _Scrub extends StatelessWidget {
  const _Scrub(this.value);
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LinearProgressIndicator(value: value, color: c.primary, backgroundColor: c.heroGlass, minHeight: AppSpace.xxs);
  }
}

Widget _list(List<Widget> children) => ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.md), w],
      ],
    );

Future<void> _render(WidgetTester tester, String name, Widget Function(BuildContext) page) async {
  final prevLang = AppConfig.lang;
  debugDisableShadows = false;
  try {
    for (final size in const [Size(390, 844), Size(1360, 900)]) {
      for (final dark in const [false, true]) {
        AppConfig.lang = 'ar';
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_host(page, dark: dark));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        await expectLater(find.byKey(_shot),
            matchesGoldenFile('goldens/guest_video_${name}_${size.width.toInt()}_ar_${dark ? 'dark' : 'light'}.png'));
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
}

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/teacher-home/strings/G1.json').readAsStringSync()) as Map<String, dynamic>);
    await _loadFonts();
  });

  testWidgets('player', (t) async {
    await _render(
      t,
      'player',
      (context) => _list([
        _frame(context, over: const GuestWatermark(text: 'د. سارة أحمد', site: 'alfheemacademy.com'), bar: _bar()),
        _frame(context,
            over: const GuestAudioCover(watermark: 'د. سارة أحمد', site: 'alfheemacademy.com'), bar: _bar(audio: true)),
        _frame(context, bar: _bar(playing: false, error: true)),
      ]),
    );
  });

  testWidgets('end', (t) async {
    await _render(
      t,
      'end',
      (context) => _list([
        _frame(context, over: GuestEndCard(course: _main, next: _next, onOpen: (_) {}, onReplay: () {})),
        _frame(context, over: GuestEndCard(teacherName: 'د. سارة أحمد', onTeacher: () {}, onOpen: (_) {}, onReplay: () {})),
        _frame(context, over: GuestEndCard(onOpen: (_) {}, onReplay: () {})),
      ]),
    );
  });

  testWidgets('below', (t) async {
    await _render(
      t,
      'below',
      (context) => _list([
        GuestCourseCard(course: _main, onOpen: () {}),
        GuestNextCourses(courses: _next, onOpen: (_) {}),
        GuestTeacherLink(name: 'د. سارة أحمد', onOpen: () {}),
      ]),
    );
  });

  testWidgets('code', (t) async {
    final ctl = TextEditingController(text: 'AB12CD'), empty = TextEditingController();
    addTearDown(ctl.dispose);
    addTearDown(empty.dispose);
    await _render(
      t,
      'code',
      (context) => _list([
        GuestCodeGate(title: 'المحاضرة الثالثة — التكامل بالتجزئة', teacherName: 'د. سارة أحمد', controller: empty, onSubmit: () {}),
        GuestCodeGate(title: 'المحاضرة الثالثة — التكامل بالتجزئة', controller: ctl, onSubmit: () {}, error: 'gv_code_wrong'.tr),
        GuestCodeGate(title: 'المحاضرة الثالثة — التكامل بالتجزئة', controller: ctl, onSubmit: () {}, locked: true),
      ]),
    );
  });
}
