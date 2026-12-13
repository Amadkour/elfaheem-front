// The student's More page (redesign S-D, P5-M): the plain-values view at 320x640 and 1400x900, Arabic and English,
// text scale 1.3, with the join card in each state and five long groups, and its motion parked under Reduce motion.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/features/org/org_more_entry.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/profile/security_devices_card.dart';
import 'package:flutter_education_app/features/profile/student_profile_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longAr = 'اسم طويل جداً لطالب يختبر التفاف النص في البطاقة الأولى من الصفحة';
const _longEn = 'A very long student name that tests the wrapping of the first card on the page';

Widget _row(String label) => AppSettingsTile(icon: Icons.circle_outlined, label: label, subtitle: '$_longAr $_longEn', onTap: () {});

Widget _view({OrgMoreState state = OrgMoreState.none}) => SdArea(
      area: AppArea.me,
      child: StudentProfileView(
        hero: StudentProfileHero(
          name: '$_longAr $_longEn',
          username: 'faisal.alanazi.long.username',
          role: 'طالب',
          stats: [
            AppHeroStat(icon: Icons.menu_book_outlined, value: '12', label: _longAr, onTap: () {}),
            const AppHeroStat(icon: Icons.local_fire_department_outlined, value: '7', label: _longEn),
            const AppHeroStat(icon: Icons.download_rounded, value: '30', label: 'دروس محفوظة'),
          ],
          onEdit: () {},
        ),
        shortcuts: [
          for (final (i, a) in AppAccent.values.take(4).indexed)
            SdShortcut(id: '$i', accent: a, icon: Icons.star_outline_rounded, title: '$_longAr $i', meta: _longEn, onTap: () {}),
        ],
        org: OrgMoreCard(
          state: state,
          orgName: '$_longAr $_longEn',
          orgCount: 3,
          onTap: () {},
        ),
        orgProminent: state == OrgMoreState.none,
        categories: [
          for (var g = 0; g < 5; g++)
            AppSettingsGroup(
              id: 'g$g',
              section: g < 3 ? 0 : 1,
              badge: g == 1 ? 120 : 0,
              title: '$_longAr $_longEn $g',
              subtitle: '$_longAr $_longEn',
              icon: Icons.tune_rounded,
              children: [for (var i = 0; i < 4; i++) _row('$_longAr $g.$i')],
            ),
        ],
        exits: [_row('exit')],
        exitBox: AppMoreBox(
          id: 'logout',
          key: const ValueKey('profile.logout'),
          icon: Icons.logout,
          title: 'خروج',
          meta: _longAr,
          danger: true,
          featureKeys: const ['profile.logout', 'profile.exit_group'],
          onTap: () {},
        ),
      ),
    );

void main() {
  for (final st in OrgMoreState.values) {
    testWidgets('student more view: no layout errors (org card ${st.name})', (tester) async {
      await expectNoLayoutErrors(tester, () => _view(state: st));
    });
  }

  testWidgets('student more view: every category is listed and opens its rows on a page of its own', (tester) async {
    await tester.pumpWidget(layoutHost(_view(), scale: 1));
    await tester.pump(const Duration(milliseconds: 300));
    for (var g = 0; g < 5; g++) {
      expect(find.byKey(ValueKey('more.cat.g$g'), skipOffstage: false), findsOneWidget);
      expect(find.text('$_longAr $g.3', skipOffstage: false), findsNothing); // the rows are behind the category
    }
    await tester.ensureVisible(find.byKey(const ValueKey('more.cat.g2')));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byKey(const ValueKey('more.cat.g2')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(AppSettingsCategoryPage), findsOneWidget);
    expect(find.text('$_longAr 2.3'), findsOneWidget);
    Navigator.of(tester.element(find.byType(AppSettingsCategoryPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('more.cat.g2')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('student more view: one grid, shortcuts first, Sign out last; more.tiles off keeps the old cards and exits', (tester) async {
    await tester.pumpWidget(layoutHost(_view(), scale: 1));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(AppMoreGrid), findsOneWidget);
    final logout = tester.getTopLeft(find.byKey(const ValueKey('profile.logout'), skipOffstage: false));
    final last = tester.getTopLeft(find.byKey(const ValueKey('more.cat.g4'), skipOffstage: false));
    expect(logout.dy, greaterThanOrEqualTo(last.dy));
    expect(find.byKey(const ValueKey('profile.shortcut.0'), skipOffstage: false), findsNothing);
    AppConfig.setDisableList(const ['more.tiles']);
    addTearDown(() => AppConfig.setDisableList(const []));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(layoutHost(_view(), scale: 1));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(AppMoreGrid), findsNothing);
    expect(find.byKey(const ValueKey('profile.shortcut.0'), skipOffstage: false), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('student profile view: Reduce motion draws the end state at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(layoutHost(_view(), scale: 1));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('more.box.0'), skipOffstage: false), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the security devices card lays out (rows, loading, failed, empty)', (tester) async {
    for (final rows in <List<SecDeviceRow>?>[
      [
        SecDeviceRow(name: 'iPhone, $_longEn', sub: '203.0.113.200 · $_longAr', phone: true, here: true),
        SecDeviceRow(name: 'Windows, Chrome', sub: '203.0.113.7', phone: false),
      ],
      null,
      const [],
    ]) {
      await expectNoLayoutErrors(tester, () => SdArea(area: AppArea.me, child: Padding(padding: const EdgeInsets.all(16), child: SecDevicesView(rows: rows))));
    }
    await expectNoLayoutErrors(tester, () => SdArea(area: AppArea.me, child: const Padding(padding: EdgeInsets.all(16), child: SecDevicesView(rows: null, failed: true))));
  });
}
