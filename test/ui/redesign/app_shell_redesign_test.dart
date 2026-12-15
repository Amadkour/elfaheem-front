// The redesigned shells (KIT_SPEC §6, §7.2): the phone bar's ONE blob (M13) sits under the open slot in Arabic and
// English, under a group slot while one of its members is open, and takes the open tab's area tint; the sidebar and
// the rail draw the open tab's bar on the window's start edge; AppShell takes its role accent from `accent:` or from
// the role it is drawn for (View as first); every shell lays out at both harness sizes.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_area.dart';
import 'package:flutter_education_app/design/app_keyboard.dart' show AppCommandPaletteScope;
import 'package:flutter_education_app/design/app_settings.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout_harness.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.lang = 'ar';
    ShellBadge.source = () => ValueNotifier(0);
    ShellBadge.countOf = (_, _) => 0;
  });

  const learn = ShellMobileGroup('learn', Icons.school_outlined, Icons.school_rounded, 'learn');

  List<DashboardItem> tabs(int n, {AppArea? area, bool group = false}) => [
        for (var i = 0; i < n; i++)
          DashboardItem(Icons.circle_outlined, Icons.circle, 'tab$i', null, Text('page $i'),
              area: i == 1 ? area : null, badge: i == 2 ? 3 : 0, mobileGroup: group && i >= 2 && i <= 4 ? learn : null),
      ];

  Widget host(Widget child, {bool rtl = true, double scale = 1}) => ThemeConfigScope(
        provider: ThemeConfigProvider(api: ApiClient()),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
            ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            builder: (context, w) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true, textScaler: TextScaler.linear(scale)),
              child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
            ),
            home: child,
          ),
        ),
      );

  Future<void> size(WidgetTester tester, Size s) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = s;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// The blob's painted box.
  Rect blob(WidgetTester tester) => tester.getRect(find
      .descendant(of: find.byKey(const ValueKey('app.shell.blob')), matching: find.byType(AnimatedContainer))
      .first);

  BoxDecoration blobPaint(WidgetTester tester) => tester
      .widget<AnimatedContainer>(
          find.descendant(of: find.byKey(const ValueKey('app.shell.blob')), matching: find.byType(AnimatedContainer)).first)
      .decoration! as BoxDecoration;

  testWidgets('phone bar: the blob sits under the open slot (3 / 5 / 8 tabs, ar + en)', (tester) async {
    await size(tester, const Size(390, 844));
    for (final rtl in const [true, false]) {
      AppConfig.lang = rtl ? 'ar' : 'en';
      for (final n in const [3, 5]) {
        for (final open in [0, n - 1]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(host(MobileShell(currentIndex: open, onTap: (_) {}, dashboardItems: tabs(n)), rtl: rtl));
          await tester.pump();
          final tab = tester.getRect(find.text('tab$open'));
          final b = blob(tester);
          expect((b.center.dx - tab.center.dx).abs(), lessThan(1), reason: '$n tabs, open $open, rtl $rtl');
          // the row makes room for the open tab's icon pill (D-1900 v4)
          expect(b.height, closeTo(BottomNavMetrics.rowFor(tester.element(find.byType(MobileShell))), 0.5));
        }
      }
      // 8 tabs fold into five slots: tab 6 is in "More", the last slot
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(MobileShell(currentIndex: 6, onTap: (_) {}, dashboardItems: tabs(8)), rtl: rtl));
      await tester.pump();
      final more = tester.getRect(find.byKey(const ValueKey('shell.group.more')));
      expect((blob(tester).center.dx - more.center.dx).abs(), lessThan(1), reason: 'under More, rtl $rtl');
      // a group slot is open while a member is: tab 3 of the Learn group
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
          host(MobileShell(currentIndex: 3, onTap: (_) {}, dashboardItems: tabs(8, group: true)), rtl: rtl));
      await tester.pump();
      final group = tester.getRect(find.byKey(const ValueKey('shell.group.learn')));
      expect((blob(tester).center.dx - group.center.dx).abs(), lessThan(1), reason: 'under the group, rtl $rtl');
    }
  });

  testWidgets('phone bar: paper with ONE tinted blob under the open slot, no icon pills (KIT_SPEC §6.1)', (tester) async {
    await size(tester, const Size(390, 844));
    await tester.pumpWidget(host(MobileShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(5, area: AppArea.games))));
    await tester.pump();
    expect(blobPaint(tester).color?.a ?? 0, greaterThan(0));
    final pills = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where((w) {
      final d = w.decoration;
      return d is BoxDecoration && (d.color?.a ?? 0) > 0;
    });
    expect(pills.length, lessThanOrEqualTo(1), reason: 'the blob alone marks the open tab');
  });

  testWidgets('sidebar (1400) and rail (800): the open tab\'s bar is on the window\'s start edge', (tester) async {
    for (final rtl in const [true, false]) {
      AppConfig.lang = rtl ? 'ar' : 'en';
      for (final w in const [1400.0, 800.0]) {
        await size(tester, Size(w, 900));
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(host(
            w >= 1000
                ? WideShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(5), unreadCount: 2)
                : RailShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(5), unreadCount: 2),
            rtl: rtl));
        await tester.pump();
        final bar = tester.getRect(find.byKey(const ValueKey('app.shell.edge')));
        final side = tester.getRect(find.byKey(const ValueKey('app.shell.side')));
        if (rtl) {
          expect(bar.right, closeTo(w, 0.5), reason: 'Arabic: the right edge at $w');
          expect(side.right, closeTo(w, 0.5));
        } else {
          expect(bar.left, closeTo(0, 0.5), reason: 'English: the left edge at $w');
          expect(side.left, closeTo(0, 0.5));
        }
        // the redesign's frame: the side runs the full height; the top bar sits beside it, over the page column
        final top = tester.getRect(find.byKey(const ValueKey('app.shell.top')));
        expect(side.top, 0, reason: 'full height');
        expect(rtl ? top.right : top.left, closeTo(rtl ? w - side.width : side.width, 0.5), reason: 'beside the side');
        expect(side.bottom, 900, reason: 'flush to the bottom');
        expect(side.width, w >= 1000 ? 260 : 72);
      }
    }
  });

  testWidgets('AppShell: accent from the parameter, else the role it is drawn for (View as first)', (tester) async {
    await size(tester, const Size(1400, 900));
    AppRoleAccent? scopeRole() {
      final f = find.byType(AppAreaScope);
      if (f.evaluate().isEmpty) return null;
      return AppAreaScope.roleOf(tester.element(find.text('page 0')));
    }

    Widget shell({AppRoleAccent? accent}) =>
        host(AppShell(width: 1400, currentIndex: 0, onTap: (_) {}, items: tabs(3), accent: accent));
    await tester.pumpWidget(shell(accent: AppRoleAccent.parent));
    await tester.pump();
    expect(scopeRole(), AppRoleAccent.parent);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(shell());
    await tester.pump();
    expect(scopeRole(), isNull, reason: 'no one signed in: a student shell sets no scope');

    ViewAsState.instance.start(id: 9, name: 'x', role: 'teacher');
    addTearDown(ViewAsState.instance.stop);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(shell());
    await tester.pump();
    expect(scopeRole(), AppRoleAccent.teacher, reason: 'View as a teacher');
    ViewAsState.instance.stop();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sidebar: a mobile group is one row that opens; sections, links and the phone tools lay out', (tester) async {
    Widget wrap(Widget w) => MultiProvider(providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ], child: w);
    final opened = <String>[];
    final items = [
      for (final (i, t) in tabs(6, group: true).indexed)
        DashboardItem(t.icon, t.selectedIcon, t.label, null, t.screen,
            mobileGroup: t.mobileGroup, section: i == 5 ? 'shell_section_account' : null),
    ];
    final links = [
      ShellNavLink(icon: Icons.chat_bubble_outline, label: 'link_a', onTap: (_) => opened.add('a'), before: 'tab5'),
    ];
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    await tester.pumpWidget(host(wrap(
        WideShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items, unreadCount: 0, links: links)), rtl: false));
    await tester.pump();
    // tabs 2..4 fold into the group row; it opens on a tap
    expect(find.text('tab3'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('app.shell.group.learn')));
    await tester.pumpAndSettle();
    expect(find.text('tab3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('app.shell.link.link_a')));
    expect(opened, ['a']);
    await tester.binding.setSurfaceSize(null);
    await expectNoLayoutErrors(
        tester,
        () => wrap(WideShell(currentIndex: 3, onTap: (_) {}, dashboardItems: items, unreadCount: 4, links: links)),
        scaffold: false);
    await expectNoLayoutErrors(
        tester, () => wrap(const Row(children: [Expanded(child: Text('title')), ShellPhoneTools(unread: 3)])));
    // an admin's phone header leads with search (the references' admin / super `mtools`), opening the palette
    var searched = 0;
    Widget phone() => wrap(AppCommandPaletteScope(
        onOpen: () => searched++,
        child: const Row(children: [Expanded(child: Text('title')), ShellPhoneTools(unread: 3)])));
    await tester.pumpWidget(host(phone()));
    expect(find.byKey(const ValueKey('app.shell.phone_search')), findsNothing, reason: 'a student has no search there');
    ViewAsState.instance.start(id: 9, name: 'x', role: 'admin');
    addTearDown(ViewAsState.instance.stop);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(phone()));
    await tester.tap(find.byKey(const ValueKey('app.shell.phone_search')));
    expect(searched, 1);
    await expectNoLayoutErrors(tester, phone);
    ViewAsState.instance.stop();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('wide top bar: the tools end at the end edge of the bar, with the search open to its side', (tester) async {
    await size(tester, const Size(1360, 900));
    for (final rtl in const [true, false]) {
      AppConfig.lang = rtl ? 'ar' : 'en';
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(
          AppCommandPaletteScope(onOpen: () {}, child: AppShell(width: 1360, currentIndex: 0, onTap: (_) {}, items: tabs(5))),
          rtl: rtl));
      await tester.pump();
      final bar = tester.getRect(find.byKey(const ValueKey('app.shell.top')));
      final tools = tester.getRect(find.descendant(of: find.byKey(const ValueKey('app.shell.top')), matching: find.byType(FittedBox)).last);
      final gap = rtl ? tools.left - bar.left : bar.right - tools.right;
      expect(gap, lessThan(60), reason: 'rtl $rtl');
    }
  });

  testWidgets('settings page: the full-bleed header runs edge to edge over the groups', (tester) async {
    Widget page() => AppSettingsPage(
          bleedHeader: Container(key: const ValueKey('bleed'), height: 120, color: const Color(0xFF00897B)),
          groups: [
            AppSettingsGroup(title: 'group', children: [
              for (var i = 0; i < 3; i++) AppSettingsTile(icon: Icons.person_outline_rounded, label: 'row $i', onTap: () {}),
            ]),
          ],
        );
    await expectNoLayoutErrors(tester, page, act: (tester) async {
      final box = tester.getRect(find.byKey(const ValueKey('bleed')));
      expect(box.left, 0);
      expect(box.width, tester.view.physicalSize.width / tester.view.devicePixelRatio);
    });
  });

  testWidgets('three redesigned shells × the harness: no overflow', (tester) async {
    Widget wrap(Widget w) => MultiProvider(providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ], child: w);
    await expectNoLayoutErrors(
        tester, () => wrap(WideShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(8), unreadCount: 120)),
        scaffold: false);
    await expectNoLayoutErrors(
        tester, () => wrap(RailShell(currentIndex: 2, onTap: (_) {}, dashboardItems: tabs(8), unreadCount: 3)),
        scaffold: false);
    await expectNoLayoutErrors(
        tester, () => wrap(MobileShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(8, area: AppArea.learn))),
        scaffold: false);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('floating phone bar x the harness: no overflow, every tab tappable, the page reads its room',
      (tester) async {
    Widget wrap(Widget w) => MultiProvider(providers: [
          ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
        ], child: w);
    await expectNoLayoutErrors(
        tester, () => wrap(MobileShell(currentIndex: 1, onTap: (_) {}, dashboardItems: tabs(5, area: AppArea.learn))),
        scaffold: false);
    await size(tester, const Size(390, 844));
    for (final rtl in const [true, false]) {
      AppConfig.lang = rtl ? 'ar' : 'en';
      final taps = <int>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(MobileShell(currentIndex: 0, onTap: taps.add, dashboardItems: tabs(5)), rtl: rtl));
      await tester.pump();
      final bar = tester.getRect(find.byKey(const ValueKey('app.shell.bottom')));
      final pill = blob(tester);
      expect(bar.contains(pill.topLeft) && bar.contains(pill.bottomRight), isTrue, reason: 'pill in the bar');
      // a small inset from the sides and the bottom
      expect(bar.left, 0);
      expect(bar.bottom, 844);
      expect(pill.left, greaterThan(0));
      for (var i = 0; i < 5; i++) {
        final r = tester.getRect(find.text('tab$i'));
        expect(r.top >= bar.top && r.bottom <= bar.bottom, isTrue, reason: 'label $i inside the bar');
        await tester.tap(find.text('tab$i'));
      }
      expect(taps, [0, 1, 2, 3, 4], reason: 'rtl=$rtl');
      // the bar overlays the page, which reads the bar's box as its bottom padding (the last item scrolls clear of it)
      final page = tester.element(find.text('page 0'));
      expect(MediaQuery.paddingOf(page).bottom, closeTo(bar.height, 0.5));
      expect(tester.getSize(find.byType(LazyTabStack)).height, closeTo(844, 0.5), reason: 'the page runs under the bar');
    }
    await tester.pumpWidget(const SizedBox());
  });
}
