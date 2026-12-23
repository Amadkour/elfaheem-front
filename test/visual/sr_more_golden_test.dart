// Visual review renders of the More grid (D-2326 / D-2327): the profile header, 4 filled shortcut boxes, 6 category
// boxes (colour by id) and Sign out last, through the real `AppSettingsPage(drill: true)` — compared by eye like the
// other test/visual files (NOT a CI suite):
//
//   flutter test test/visual/sr_more_golden_test.dart --update-goldens
//
// → test/visual/goldens/sr_more_<width>_<lang>_<light|dark>.png at 390×844 and 1360×900.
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
import 'package:flutter_education_app/design/app_switch.dart';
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

// the tile sections of the student / teacher More page (settings, account, help) as boxes, one tone per group
List<Widget> _tilesPage() => [
      AppMoreGrid(sections: [
        AppMoreSection(title: _tr('دراستي', 'My study'), tone: 0, boxes: _lead()),
        AppMoreSection.tiles(title: _tr('الإعدادات', 'Settings'), tone: 1, children: [
          AppSettingsTile(
            icon: Icons.notifications_active_rounded,
            label: _tr('الإشعارات', 'Notifications'),
            subtitle: _tr('تنبيهات الحصص والرسائل', 'Session and message alerts'),
            trailing: AppSwitch(value: true, onChanged: (_) {}, semanticLabel: 'n'),
          ),
          AppSettingsTile(
            icon: Icons.tune_rounded,
            label: _tr('المظهر واللغة', 'Appearance and language'),
            subtitle: _tr('اللغة والوضع الداكن وحجم الخط', 'Language, dark mode and text size'),
            onTap: () {},
          ),
          AppSettingsTile(
            icon: Icons.dark_mode_rounded,
            label: _tr('الوضع الداكن', 'Dark mode'),
            trailing: AppSwitch(value: false, onChanged: (_) {}, semanticLabel: 'd'),
          ),
        ]),
        AppMoreSection.tiles(title: _tr('الحساب والأمان', 'Account and security'), tone: 2, children: [
          AppSettingsTile(icon: Icons.lock_reset_rounded, label: _tr('الأمان', 'Security'), subtitle: _tr('كلمة المرور والتحقق بخطوتين والأجهزة', 'Password, two-step verification and devices'), onTap: () {}),
          AppSwitchTile(icon: Icons.person_rounded, title: _tr('الحساب الشخصي', 'Personal account'), subtitle: _tr('فعّله لتحصل على ملف عام', 'Turn on for a public profile'), value: true, onChanged: (_) {}),
          AppSettingsTile(icon: Icons.inventory_2_rounded, label: _tr('تصدير بياناتي', 'Export my data'), onTap: () {}),
        ]),
        AppMoreSection.tiles(title: _tr('المساعدة', 'Help'), tone: 3, children: [
          AppSettingsTile(icon: Icons.auto_awesome_rounded, label: _tr('اسأل عن التطبيق', 'Ask about the app'), subtitle: _tr('مساعد يجيب عن أسئلتك', 'An assistant answers your questions'), onTap: () {}),
          AppSettingsTile(icon: Icons.support_agent_rounded, label: _tr('المساعدة والشكاوى', 'Help and complaints'), badge: 3, onTap: () {}),
          AppSettingsTile(icon: Icons.gavel_rounded, label: _tr('الشروط والخصوصية', 'Terms and privacy'), onTap: () {}),
          AppSettingsTile(icon: Icons.info_rounded, label: _tr('عن التطبيق', 'About the app'), onTap: () {}),
        ]),
        AppMoreSection(title: _tr('المال', 'Money'), tone: 4, boxes: _lead().take(2).toList()),
      ], exit: _exit()),
    ];

class _Scene extends StatelessWidget {
  const _Scene(this.tiles);

  final bool tiles;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: tiles
            ? SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.md), child: Column(children: _tilesPage()))
            : AppSettingsPage(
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

  Widget host({required bool dark, required bool tiles}) {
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
        home: RepaintBoundary(key: _shot, child: _Scene(tiles)),
      ),
    );
  }

  testWidgets('more grid', (tester) async {
    final prevLang = AppConfig.lang;
    debugDisableShadows = false;
    try {
      for (final size in goldenSizes(const [Size(390, 844), Size(1360, 900)])) {
        for (final lang in const ["ar"]) {
          for (final dark in goldenThemes()) {
           for (final tiles in const [false, true]) {
            AppConfig.lang = lang;
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(host(dark: dark, tiles: tiles));
            for (var i = 0; i < 10; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(tester.takeException(), isNull);
            await expectLater(find.byKey(_shot),
                matchesGoldenFile('goldens/sr_more_${tiles ? 'tiles' : 'cats'}_${size.width.toInt()}_${lang}_${dark ? 'dark' : 'light'}.png'));
           }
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
