// Visual review renders of the More grid (D-2326 / D-2327): the profile header, 4 filled shortcut boxes, 6 category
// boxes (colour by id) and Sign out last, through the real `AppSettingsPage(drill: true)` — compared by eye like the
// other test/visual files (NOT a CI suite):
//
//   flutter test test/visual/more_grid_golden_test.dart --update-goldens
//
// → test/visual/goldens/more_grid_<width>_<lang>_<light|dark>.png at 390×844 and 1360×900.
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_sizes.dart';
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
String _tr(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

AppSettingsTile _row(String label) => AppSettingsTile(icon: Icons.circle_outlined, label: label, onTap: () {});

List<AppSettingsGroup> _groups() => [
      AppSettingsGroup(id: 'work', title: _tr('عملي', 'My work'), subtitle: _tr('الدورات والإعلانات والمتجر', 'Courses, ads and the store'),
          icon: Icons.work_outline_rounded, children: [_row('a')]),
      AppSettingsGroup(id: 'talk', title: _tr('التواصل', 'Messages'), subtitle: _tr('الرسائل والشكاوى', 'Chats and complaints'),
          icon: Icons.forum_outlined, badge: 4, children: [_row('b')]),
      AppSettingsGroup(id: 'money', title: _tr('المال', 'Money'), subtitle: _tr('الأرباح والمدفوعات', 'Earnings and payments'),
          icon: Icons.account_balance_wallet_outlined, children: [_row('c')]),
      AppSettingsGroup(id: 'prefs', title: _tr('التفضيلات', 'Preferences'), subtitle: _tr('اللغة والمظهر والإشعارات', 'Language, display, notices'),
          icon: Icons.tune_rounded, children: [_row('d')]),
      AppSettingsGroup(id: 'security', title: _tr('الأمان والحساب', 'Security & account'), subtitle: _tr('كلمة المرور والأجهزة', 'Password and devices'),
          icon: Icons.shield_outlined, children: [_row('e')]),
      AppSettingsGroup(id: 'help', title: _tr('المساعدة', 'Help'), subtitle: _tr('الدليل والدعم', 'Guide and support'),
          icon: Icons.help_outline_rounded, children: [_row('f')]),
    ];

List<AppMoreBox> _lead() => [
      AppMoreBox(id: 'courses', icon: Icons.menu_book_rounded, title: _tr('دوراتي', 'My courses'),
          meta: _tr('12 دورة منشورة', '12 published'), filled: true, onTap: () {}),
      AppMoreBox(id: 'wallet', icon: Icons.account_balance_wallet_rounded, title: _tr('المحفظة', 'Wallet'),
          meta: _tr('2,450 ج.م متاح', 'EGP 2,450 available'), filled: true, onTap: () {}),
      AppMoreBox(id: 'requests', icon: Icons.how_to_reg_rounded, title: _tr('طلبات الانضمام', 'Join requests'),
          meta: _tr('بانتظار موافقتك', 'Waiting for you'), badge: 7, filled: true, onTap: () {}),
      AppMoreBox(id: 'certs', icon: Icons.workspace_premium_rounded, title: _tr('الشهادات', 'Certificates'),
          meta: _tr('صمّم وأصدر', 'Design and issue'), filled: true, onTap: () {}),
    ];

AppMoreBox _exit() => AppMoreBox(
      id: 'logout',
      key: const ValueKey('profile.logout'),
      icon: DirIcons.logout,
      title: _tr('تسجيل الخروج', 'Log out'),
      meta: _tr('الخروج من حسابك على هذا الجهاز', 'Sign out of your account on this device'),
      danger: true,
      onTap: () {},
    );

class _Scene extends StatelessWidget {
  const _Scene();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: AppSettingsPage(
          drill: true,
          searchThreshold: 99,
          header: AppSettingsHeader(
            name: _tr('أحمد حمدي', 'Ahmed Hamdy'),
            role: 'teacher',
            email: 'ahmed@example.test',
            username: 'ahmed',
            imageUrl: '',
          ),
          groups: _groups(),
          leadBoxes: _lead(),
          exitBox: _exit(),
        ),
      );
}

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() => AppConfig.disableList = []);

  Widget host({required bool dark}) {
    final theme = ThemeConfigProvider(api: ApiClient());
    final rtl = AppConfig.lang == 'ar';
    return ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme.materialTheme(dark: false),
        darkTheme: theme.materialTheme(dark: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
        home: RepaintBoundary(key: _shot, child: const _Scene()),
      ),
    );
  }

  testWidgets('more grid', (tester) async {
    final prevLang = AppConfig.lang;
    debugDisableShadows = false;
    try {
      for (final size in goldenSizes(const [Size(390, 844), Size(1360, 900)])) {
        for (final lang in const ['ar', 'en']) {
          for (final dark in goldenThemes()) {
            AppConfig.lang = lang;
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(host(dark: dark));
            for (var i = 0; i < 10; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(tester.takeException(), isNull);
            await expectLater(find.byKey(_shot),
                matchesGoldenFile('goldens/more_grid_${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}.png'));
          }
        }
      }
    } finally {
      AppConfig.lang = prevLang;
      debugDisableShadows = true;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });
}
