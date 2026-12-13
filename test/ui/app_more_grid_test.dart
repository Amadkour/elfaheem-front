// The More grid (D-2326 / D-2327): layout at 320x640 / 1400x900 in both languages with large text, kill-switched
// boxes leave no hole, the exit is last, `more.tiles` off brings the rows back, a category tap opens once and the
// colours are fixed by id.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longAr = 'عنوان طويل جداً لمربع في صفحة المزيد يختبر التفاف النص على سطرين';
const _longEn = 'A very long box title on the More page that tests wrapping onto two lines';

AppMoreBox _box(String id, {bool filled = false, List<String> keys = const [], int badge = 0, String? title}) =>
    AppMoreBox(
      id: id,
      icon: Icons.star_rounded,
      title: title ?? '$_longAr $_longEn',
      meta: '$_longEn $_longAr',
      badge: badge,
      filled: filled,
      featureKeys: keys,
      onTap: () {},
    );

AppMoreBox _exit() => AppMoreBox(
      id: 'logout',
      key: const ValueKey('profile.logout'),
      icon: Icons.logout_rounded,
      title: 'logout',
      meta: 'more_box_logout_meta',
      danger: true,
      onTap: () {},
    );

AppSettingsTile _tile(String label) => AppSettingsTile(icon: Icons.circle_outlined, label: label, onTap: () {});

List<AppSettingsGroup> _groups() => [
      AppSettingsGroup(id: 'work', title: 'Work', subtitle: 'courses', icon: Icons.work_rounded, children: [_tile('w1')]),
      AppSettingsGroup(id: 'talk', title: 'Talk', badge: 3, icon: Icons.chat_rounded, children: [_tile('t1')]),
      AppSettingsGroup(id: 'prefs', section: 1, title: 'Prefs', icon: Icons.tune_rounded, children: [_tile('p1')]),
    ];

Widget _scroll(Widget child) => SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.all(AppSpace.md), child: child),
    );

void main() {
  tearDown(() => AppConfig.disableList = []);

  for (final n in const [1, 4, 11]) {
    testWidgets('layout: $n boxes with long titles, a badge and an exit', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => _scroll(AppMoreGrid(
          boxes: [for (var i = 0; i < n; i++) _box('b$i', filled: i < 2, badge: i == 0 ? 120 : 0)],
          exit: _exit(),
        )),
      );
    });
  }

  testWidgets('a kill-switched box leaves no hole; all hidden draws nothing', (tester) async {
    AppConfig.disableList = ['k.off'];
    await tester.pumpWidget(layoutHost(_scroll(AppMoreGrid(boxes: [
      _box('a', title: 'A'),
      _box('b', title: 'B', keys: ['x', 'k.off']),
      _box('c', title: 'C'),
    ])), scale: 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('more.box.b')), findsNothing);
    final a = tester.getRect(find.byKey(const ValueKey('more.box.a')));
    final c = tester.getRect(find.byKey(const ValueKey('more.box.c')));
    expect(c.top, a.top, reason: 'c moved up into b\'s place, on the same row');
    expect(a.height, c.height);

    AppConfig.disableList = ['k.off', 'all.off'];
    await tester.pumpWidget(layoutHost(_scroll(AppMoreGrid(
      boxes: [_box('a', keys: ['all.off'])],
      exit: AppMoreBox(id: 'logout', icon: Icons.logout_rounded, title: 'x', featureKeys: const ['k.off'], onTap: () {}),
    )), scale: 1));
    await tester.pump();
    expect(find.byType(AppCard), findsNothing);
    expect(find.byKey(const ValueKey('more.box.a')), findsNothing);
    expect(find.byKey(const ValueKey('more.box.logout')), findsNothing);
  });

  testWidgets('the exit is the last box', (tester) async {
    await tester.pumpWidget(layoutHost(_scroll(AppMoreGrid(
      boxes: [for (var i = 0; i < 5; i++) _box('b$i', title: 'B$i')],
      exit: _exit(),
    )), scale: 1));
    await tester.pump();
    final exit = tester.getRect(find.byKey(const ValueKey('profile.logout')));
    for (var i = 0; i < 5; i++) {
      final r = tester.getRect(find.byKey(ValueKey('more.box.b$i')));
      expect(r.top <= exit.top, isTrue);
      if (r.top == exit.top) expect(r.right < exit.left || r.left > exit.right, isTrue);
    }
    expect(exit.top > tester.getRect(find.byKey(const ValueKey('more.box.b0'))).top, isTrue);
  });

  testWidgets('the list draws the lead, the categories and the exit as boxes; a tap opens once', (tester) async {
    final opened = <String?>[];
    await tester.pumpWidget(layoutHost(_scroll(AppSettingsCategoryList(
      groups: _groups(),
      onOpen: (g) => opened.add(g.id),
      lead: [_box('lead', title: 'Lead', filled: true)],
      exit: _exit(),
    )), scale: 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('more.box.lead')), findsOneWidget);
    expect(find.byKey(const ValueKey('more.cat.work')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile.logout')), findsOneWidget);
    expect(find.byType(AppSettingsTile), findsNothing);
    expect(find.text(appCountText(3)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('more.cat.talk')));
    await tester.pumpAndSettle();
    expect(opened, ['talk']);
  });

  testWidgets('more.tiles off draws the rows; lead and exit are ignored', (tester) async {
    AppConfig.disableList = [kMoreTilesFeatureKey];
    expect(moreTilesOn, isFalse);
    await tester.pumpWidget(layoutHost(_scroll(AppSettingsCategoryList(
      groups: _groups(),
      onOpen: (_) {},
      lead: [_box('lead', title: 'Lead', filled: true)],
      exit: _exit(),
    )), scale: 1));
    await tester.pump();
    expect(find.byType(AppMoreGrid), findsNothing);
    expect(find.byType(AppSettingsTile), findsNWidgets(3));
    expect(find.byKey(const ValueKey('more.cat.work')), findsOneWidget);
    expect(find.byKey(const ValueKey('more.box.lead')), findsNothing);
    expect(find.byKey(const ValueKey('profile.logout')), findsNothing);
  });

  testWidgets('a page with an exit box drops its danger groups while the grid is on', (tester) async {
    final groups = [
      ..._groups(),
      AppSettingsGroup(title: 'Danger', danger: true, children: [_tile('danger-row')]),
    ];
    await tester.pumpWidget(layoutHost(AppSettingsPage(drill: true, groups: groups, exitBox: _exit()), scale: 1));
    await tester.pump();
    expect(find.text('danger-row'), findsNothing);
    expect(find.byKey(const ValueKey('profile.logout')), findsOneWidget);

    await tester.pumpWidget(layoutHost(AppSettingsPage(drill: true, groups: groups), scale: 1));
    await tester.pump();
    expect(find.text('danger-row'), findsOneWidget);
  });

  test('accentFor is fixed per id and never grape', () {
    expect(AppMoreBox.accentFor('work', 0), AppAccent.sky);
    expect(AppMoreBox.accentFor('work', 3), AppAccent.sky);
    expect(AppMoreBox.accentFor('talk', 1), AppAccent.pink);
    expect(AppMoreBox.accentFor('money', 9), AppAccent.mint);
    expect(AppMoreBox.accentFor('prefs', 2), AppAccent.sun);
    expect(AppMoreBox.accentFor('security', 0), AppAccent.lime);
    expect(AppMoreBox.accentFor('help', 4), AppAccent.sky);
    expect(AppMoreBox.accentFor('other', 7), AppMoreBox.accentFor('other', 7));
    for (var i = 0; i < 12; i++) {
      expect(AppMoreBox.accentFor('x$i', i), isNot(AppAccent.grape));
      expect(AppMoreBox.accentFor(null, i), isNot(AppAccent.grape));
    }
  });
}
