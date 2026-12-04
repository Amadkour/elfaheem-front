// D-1935: orange on the petrol side panel. With the kit keys nav_sel / nav_sel_fg the open tab of the sidebar, the
// rail and the phone bar is an orange tile with the deep petrol ink (AA on it, 3:1 against the field); without them
// (a palette that sets its own primary, or the second product's) it stays the glass tile with the on-hero ink, exactly
// as before. Hovering an idle sidebar tab shows the orange start-edge hint only when the palette has `nav_hover`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/kit_palette_defaults.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppArea;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_contrast.dart';
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late StorageService storage;
  final prod = jsonDecode(File('test/visual/fixtures/theme_production.json').readAsStringSync()) as Map<String, dynamic>;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.getInstance();
    AppConfig.lang = 'ar';
  });

  List<DashboardItem> items() => [
        DashboardItem(Icons.home_outlined, Icons.home_rounded, 'home', null, const SizedBox()),
        DashboardItem(Icons.book_outlined, Icons.book_rounded, 'my_courses', null, const SizedBox()),
        DashboardItem(Icons.person_outline, Icons.person, 'my_profile', null, const SizedBox()),
      ];

  /// [colors] null = the built-in palette (with the orange keys).
  Future<ThemeConfigProvider> pump(WidgetTester tester, Widget shell, {Map<String, dynamic>? colors, Size? size}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size ?? const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final t = ThemeConfigProvider(api: ApiClient());
    if (colors != null) t.debugUseColors(colors);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ThemeConfigScope(
      provider: t,
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: storage)),
              ChangeNotifierProvider(create: (_) => LangProvider(storage: storage)),
            ],
            child: shell,
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    return t;
  }

  Color? fillOf(WidgetTester tester, String key, int i) {
    final box = tester.widgetList<AnimatedContainer>(find.byKey(ValueKey(key))).elementAt(i);
    return (box.decoration as BoxDecoration?)?.color;
  }

  Color? labelInk(WidgetTester tester, String label) =>
      tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('app.shell.side')), matching: find.text(label)).first).style?.color;

  // the second product's palette: its own primary, none of the optional keys
  final glassKit = {
    ...prod,
    'kit': {
      'brand': {'primary': '#0E5E6B'},
    },
  };

  testWidgets('the default palette: the open sidebar tab is orange with the deep ink, AA and 3:1', (tester) async {
    final t = await pump(tester, WideShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items(), unreadCount: 0), colors: prod);
    final b = kKitPaletteDefaults.brand;
    expect(t.navSel, b.navSel);
    expect(fillOf(tester, 'app.shell.tile', 0), b.navSel);
    expect(fillOf(tester, 'app.shell.tile', 1)!.a, 0, reason: 'an idle tab stays bare');
    expect(labelInk(tester, 'home'), b.navSelFg);
    expect(labelInk(tester, 'my_courses'), t.onHeroMuted);
    expect(contrastRatio(b.navSelFg!, b.navSel!), greaterThanOrEqualTo(4.5));
    for (final s in shellSideSurfaces(tester.element(find.byKey(const ValueKey('app.shell.side'))))) {
      expect(contrastRatio(b.navSel!, s), greaterThanOrEqualTo(3), reason: 'the orange tile reads against the field');
    }
    expect(find.byKey(const ValueKey('app.shell.edge')), findsOneWidget, reason: 'the edge bar stays');
  });

  testWidgets('without the keys: exactly the glass tile and the on-hero ink of before', (tester) async {
    final t = await pump(tester, WideShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items(), unreadCount: 0),
        colors: glassKit);
    expect(t.navSel, isNull);
    expect(t.navSelFg, isNull);
    expect(t.navHover, t.heroDivider);
    expect(fillOf(tester, 'app.shell.tile', 0), t.heroGlass);
    expect(labelInk(tester, 'home'), t.onHero);
  });

  testWidgets('hover: the orange start-edge hint with the keys, nothing without', (tester) async {
    for (final colors in [prod, glassKit]) {
      final t = await pump(tester, WideShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items(), unreadCount: 0),
          colors: colors);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.descendant(
          of: find.byKey(const ValueKey('app.shell.side')), matching: find.text('my_courses')).first));
      await tester.pump(const Duration(milliseconds: 400));
      final edge = find.byKey(const ValueKey('app.shell.hover_edge'));
      if (t.navSel != null) {
        expect(edge, findsWidgets);
        final shown = tester.widgetList<AnimatedOpacity>(find.ancestor(of: edge, matching: find.byType(AnimatedOpacity)));
        expect(shown.where((o) => o.opacity == 1), hasLength(1), reason: 'only the hovered tab shows its hint');
      } else {
        expect(edge, findsNothing);
      }
      await mouse.removePointer();
    }
  });

  testWidgets('the rail and the phone bar follow the same keys', (tester) async {
    final b = kKitPaletteDefaults.brand;
    await pump(tester, RailShell(currentIndex: 1, onTap: (_) {}, dashboardItems: items(), unreadCount: 0),
        colors: prod, size: const Size(800, 900));
    expect(fillOf(tester, 'app.shell.rail_tile', 1), b.navSel);
    final t = await pump(tester, RailShell(currentIndex: 1, onTap: (_) {}, dashboardItems: items(), unreadCount: 0),
        colors: glassKit, size: const Size(800, 900));
    expect(fillOf(tester, 'app.shell.rail_tile', 1), t.heroGlass);

    Color? pill(WidgetTester tester) {
      final icon = tester.widget<Icon>(find.byIcon(Icons.home_rounded).first);
      return icon.color;
    }

    final m = await pump(tester, MobileShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items()),
        colors: prod, size: const Size(390, 844));
    // the paper bar (KIT_SPEC §6.1): the open tab in the shell set's ink on its tint, the orange stays on the panel
    expect(pill(tester), m.kit.area(AppArea.home).ink, reason: 'the open phone tab: the set ink');
    expect(m.navSel, b.navSel);
    final g = await pump(tester, MobileShell(currentIndex: 0, onTap: (_) {}, dashboardItems: items()),
        colors: glassKit, size: const Size(390, 844));
    // no nav_sel keys: the paper bar's open icon takes the shell set's ink (KIT_SPEC §6.1)
    expect(pill(tester), g.kit.area(AppArea.home).ink);
  });
}
