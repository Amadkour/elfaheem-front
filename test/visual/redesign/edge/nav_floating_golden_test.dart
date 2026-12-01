// Review renders of the floating phone bar (MobileShell): the student's real shell around the home page at 390x844,
// Arabic, light and dark, with the bar shown and halfway out (a finger mid-scroll). Not a CI suite.
//
//   flutter test test/visual/redesign/edge/nav_floating_golden_test.dart --update-goldens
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
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_area.dart';
import 'package:flutter_education_app/design/app_fold_head.dart';
import 'package:flutter_education_app/design/app_hero.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/chrome_button.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/home/student/home_hero.dart';
import 'package:flutter_education_app/features/home/student/home_screen.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../home_screens_golden_test.dart' show pubspecFonts;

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

final _now = DateTime.utc(2026, 11, 25, 16, 42);

bool get _ar => AppConfig.lang == 'ar';

MeHome _homeData() => MeHome.fromJson({
      'courses_progress': [
        {
          'course_id': 1,
          'name_ar': 'الرياضيات',
          'name_en': 'Mathematics',
          'progress': 38,
          'next_lecture': {'id': 11, 'name': _ar ? 'الدوال الأسية' : 'Exponential functions'},
        },
        {
          'course_id': 2,
          'name_ar': 'الفيزياء',
          'name_en': 'Physics',
          'progress': 64,
          'next_lecture': {'id': 21, 'name': _ar ? 'قوانين نيوتن' : "Newton's laws"},
        },
        {
          'course_id': 3,
          'name_ar': 'الإنجليزي من الصفر',
          'name_en': 'English from zero',
          'progress': 81,
          'next_lecture': {'id': 31, 'name': 'Unit 4: Daily routines'},
        },
        {'course_id': 4, 'name_ar': 'القدرات: القسم الكمي', 'name_en': 'Qudurat: quantitative', 'progress': 100},
      ],
    });

List<MeLiveRoom> _live() => [
      MeLiveRoom.fromJson({
        'id': 7,
        'kind': 'session',
        'title': _ar ? 'الرياضيات: الدوال الأسية' : 'Maths: exponential functions',
        'course_id': 1,
        'host': {'id': 9, 'name': _ar ? 'أ. ماجد الشهري' : 'Mr. Majed Al-Shehri'},
        'live_started_at': '2026-11-25T16:30:00',
      })!,
    ];

Widget _icon(IconData i, [int badge = 0]) => ChromeIconButton(icon: i, label: 'x', badge: badge, onTap: () {});

/// The home tab: wide, the shell's bar over a carved hero and the cards riding on it; phone, the folding head.
Widget _home(bool phone) {
  final h = _homeData();
  const name = 'فيصل';
  final hero = StudentHomeHero(
    name: name,
    home: h,
    now: _now,
    surface: !phone,
    line: studentHeroLine(live: _live(), featured: h.coursesProgress.first),
    daySummary: 'بعدها اختبار الدوال، يقفل ٩ المساء',
  );
  final body = StudentHomeBody(data: StudentHomeData(home: h, now: _now, liveNow: _live()), onTab: (_) {});
  return BasePage(
    child: AppAreaScope(
      area: AppArea.home,
      child: phone
          ? AppFoldHead(
              maxWidth: 1440,
              bottomGap: 900,
              hero: hero,
              body: body,
              toolbar: (context, fold) => Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs),
                child: Row(children: [
                  Image.asset('assets/images/logo_mark_on_dark.png', width: AppIconSize.xl, height: AppIconSize.xl),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: AppFoldTitle(open: 'الرئيسية', folded: studentGreetingKicker(name, _now), fold: fold)),
                  _icon(Icons.chat_bubble_outline_rounded, 2),
                  _icon(Icons.notifications_none_rounded, 5),
                ]),
              ),
            )
          : CustomScrollView(slivers: [
              SliverToBoxAdapter(child: AppHeroOverlap(hero: hero, body: body)),
              const SliverToBoxAdapter(child: SizedBox(height: 900)),
            ]),
    ),
  );
}

const _tabs = [
  ('الرئيسية', Icons.home_outlined, Icons.home_rounded, AppArea.home),
  ('دوراتي', Icons.menu_book_outlined, Icons.menu_book_rounded, AppArea.learn),
  ('جدولي', Icons.calendar_month_outlined, Icons.calendar_month_rounded, AppArea.sched),
  ('العب وتعلّم', Icons.sports_esports_outlined, Icons.sports_esports_rounded, AppArea.games),
  ('حسابي', Icons.person_outline_rounded, Icons.person_rounded, AppArea.me),
];

void main() {
  late StorageService storage;

  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    ShellBadge.source = () => ValueNotifier(0);
    ShellBadge.countOf = (_, _) => 0;
  });
  tearDown(() {
    ViewAsState.instance.stop();
  });

  {
    testWidgets('nav floating, shown and mid-hide', (tester) async {
      AppConfig.lang = 'ar';
      const size = Size(390, 844);
      for (final dark in const [false, true]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        final auth = MyAuthProvider(storage: storage);
        ViewAsState.instance.start(id: 7, name: 'فيصل العنزي', role: 'student');
        await auth.saveUserLocally(UserModel(
            id: 7, name: 'فيصل العنزي', gmail: 'demo@example.com', role: 'student', lastLogin: DateTime(2026, 11, 25)));
        final items = [
          for (var i = 0; i < _tabs.length; i++)
            DashboardItem(_tabs[i].$2, _tabs[i].$3, _tabs[i].$1, () async {}, i == 0 ? _home(true) : const SizedBox(),
                area: _tabs[i].$4, badge: i == 2 ? 3 : 0),
        ];
        final theme = ThemeConfigProvider(api: ApiClient())..isDark = dark;
        final shot = GlobalKey();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(ThemeConfigScope(
          provider: theme,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.materialTheme(dark: false),
              darkTheme: theme.materialTheme(dark: true),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              builder: (context, w) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    textScaler: TextScaler.noScaling,
                    padding: const EdgeInsets.only(top: 47, bottom: 34),
                    viewPadding: const EdgeInsets.only(top: 47, bottom: 34)),
                child: Directionality(textDirection: TextDirection.rtl, child: w!),
              ),
              home: RepaintBoundary(
                key: shot,
                child: AppShell(width: size.width, currentIndex: 0, onTap: (_) {}, items: items),
              ),
            ),
          ),
        ));
        await tester.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final tone = dark ? 'dark' : 'light';
        await expectLater(find.byKey(shot), matchesGoldenFile('goldens/nav_floating_390_${tone}_shown.png'));
        // a finger mid-scroll: the bar halfway out, following it
        final bar = tester.getSize(find.byKey(const ValueKey('app.shell.bottom'))).height;
        final g = await tester.startGesture(const Offset(195, 600));
        await g.moveBy(const Offset(0, -20));
        await tester.pump();
        await g.moveBy(Offset(0, -bar / 2));
        await tester.pump();
        await expectLater(find.byKey(shot), matchesGoldenFile('goldens/nav_floating_390_${tone}_mid.png'));
        await g.up();
        await tester.pumpAndSettle();
        ViewAsState.instance.stop();
      }
      await tester.pumpWidget(const SizedBox());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }
}
