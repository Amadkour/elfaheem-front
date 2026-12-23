// The admin's More page shape (R2-E) on plain values: the services part as boxes, the account part as rows in one
// card, Sign out last as the page's only danger box;no overflow at 320x640 / 1400x900, ar / en, text 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'عنوان طويل جداً لمجموعة خدمات في صفحة المزيد A very long service group title that wraps';

AppSettingsTile _tile(String label) => AppSettingsTile(icon: Icons.circle_outlined, label: label, onTap: () {});

List<AppSettingsGroup> _groups() => [
      for (var i = 0; i < 5; i++)
        AppSettingsGroup(
          id: 'svc$i',
          title: '$_long $i',
          subtitle: '$_long $_long',
          badge: i == 0 ? 1200 : 0,
          icon: Icons.groups_outlined,
          children: [for (var j = 0; j < 3; j++) _tile('s$i$j')],
        ),
      for (final id in ['account', 'prefs', 'legal'])
        AppSettingsGroup(id: id, section: 1, title: '$_long $id', subtitle: _long, icon: Icons.settings_outlined,
            children: [_tile('$id-row')]),
    ];

AppMoreBox _exit() => AppMoreBox(
      id: 'logout',
      key: const ValueKey('profile.logout'),
      icon: Icons.logout_rounded,
      title: 'logout',
      meta: _long,
      danger: true,
      featureKeys: const ['profile.logout'],
      onTap: () {},
    );

Widget _page() => AppSettingsPage(
      drill: true,
      groups: _groups(),
      exitBox: _exit(),
      moreSections: {
        0: AppMoreCategorySection(title: 'services', countLabel: (n) => '$n waiting'),
        1: const AppMoreCategorySection(title: 'account', rows: true),
      },
    );

void main() {
  setUp(() => AppConfig.lang = 'ar');
  tearDown(() => AppConfig.disableList = []);

  testWidgets('layout', (t) async {
    await expectNoLayoutErrors(t, _page);
  });

  testWidgets('services are boxes, the account part is rows, Sign out is last', (t) async {
    await t.pumpWidget(layoutHost(_page(), scale: 1));
    await t.pump();
    final services = find.byKey(const ValueKey('more.section.0'));
    final account = find.byKey(const ValueKey('more.section.1'));
    expect(services, findsOneWidget);
    expect(account, findsOneWidget);
    // the services part is five boxes (cards), the account part ONE card of rows
    expect(find.descendant(of: services, matching: find.byType(AppCard)), findsNWidgets(5));
    for (final id in ['account', 'prefs', 'legal']) {
      expect(find.descendant(of: account, matching: find.byKey(ValueKey('more.cat.$id'))), findsOneWidget);
    }
    expect(find.descendant(of: account, matching: find.byType(AppCard)), findsOneWidget);
    expect(find.textContaining('waiting'), findsOneWidget); // the count goes through appDigits

    final exit = t.getRect(find.byKey(const ValueKey('profile.logout')));
    expect(exit.top >= t.getRect(account).bottom, isTrue);
    expect(t.getRect(services).bottom <= t.getRect(account).top, isTrue);
    // a box of the grid (owner, 2026-12-23), not a full-width row: after a card of rows it opens a grid row of its own
    expect(exit.width < t.getRect(services).width * .75, isTrue);
    final all = t.getRect(services);
    expect((exit.left - all.left).abs() < 1 || (exit.right - all.right).abs() < 1, isTrue, reason: '$exit in $all');
  });

  testWidgets('every box has the same decoration; only Sign out is in the danger colour', (t) async {
    await t.pumpWidget(layoutHost(_page(), scale: 1));
    await t.pump();
    final cards = find.descendant(of: find.byKey(const ValueKey('more.section.0')), matching: find.byType(AppCard));
    expect(cards, findsNWidgets(5));
    final shapes = {
      for (final e in cards.evaluate())
        (e.widget as AppCard).variant.name +
            (e.widget as AppCard).tone.toString() +
            (e.widget as AppCard).highlight.toString() +
            (e.widget as AppCard).padding.toString(),
    };
    expect(shapes.length, 1, reason: 'one box style');
    expect(find.descendant(of: find.byKey(const ValueKey('profile.logout')), matching: find.byType(AppCard)), findsNothing);
  });

  testWidgets('Sign out switched off leaves the parts', (t) async {
    AppConfig.disableList = ['profile.logout'];
    await t.pumpWidget(layoutHost(_page(), scale: 1));
    await t.pump();
    expect(find.byKey(const ValueKey('profile.logout')), findsNothing);
    expect(find.byKey(const ValueKey('more.section.1')), findsOneWidget);
  });
}
