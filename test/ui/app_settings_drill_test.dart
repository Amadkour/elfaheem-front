// The More page as a list of categories (D-2220): the visibility rules, the list, the page a row opens, back, the
// flat search and the layout at 320x640 / 1400x900 in both languages.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longAr = 'عنوان طويل جداً لفئة في صفحة المزيد يختبر التفاف النص في الصف الواحد';
const _longEn = 'A very long category title on the More page that tests the wrapping of one row';

class _Hidden extends StatelessWidget implements AppSettingsVisibility {
  const _Hidden();
  @override
  bool get visibleNow => false;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

AppSettingsTile _tile(String label, {String? featureKey}) =>
    AppSettingsTile(icon: Icons.circle_outlined, label: label, featureKey: featureKey, onTap: () {});

List<AppSettingsGroup> _groups() => [
      AppSettingsGroup(id: 'a', title: 'Alpha', subtitle: 'first', icon: Icons.person_rounded, children: [_tile('a-row-1'), _tile('a-row-2')]),
      AppSettingsGroup(id: 'b', title: 'Beta', badge: 120, icon: Icons.tune_rounded, children: [_tile('b-row-1')]),
      AppSettingsGroup(id: 'c', section: 1, title: 'Gamma', icon: Icons.help_rounded, children: [_tile('c-row-1', featureKey: 'x.off')]),
      AppSettingsGroup(id: 'd', section: 1, title: 'Delta', icon: Icons.shield_rounded, featureKey: 'g.off', children: [_tile('d-row-1')]),
    ];

Widget _page({bool drill = true, List<AppSettingsGroup>? groups}) =>
    AppSettingsPage(drill: drill, searchThreshold: 3, groups: groups ?? _groups());

void main() {
  tearDown(() {
    AppConfig.disableList = [];
    AppNavigator.requestedMoreCategory.value = null;
  });

  group('settingsRowVisible', () {
    test('a tile follows its own kill switch', () {
      expect(settingsRowVisible(_tile('x'), {'q'}), isTrue);
      expect(settingsRowVisible(_tile('x', featureKey: 'q'), {'q'}), isFalse);
      expect(settingsRowVisible(_tile('x', featureKey: 'q'), {'z'}), isTrue);
    });
    test('a ParentComponent hides its child and a self-hiding row says so', () {
      expect(settingsRowVisible(ParentComponent(featureKey: 'q', child: _tile('x')), {'q'}), isFalse);
      expect(settingsRowVisible(ParentComponent(featureKey: 'q', child: _tile('x')), {}), isTrue);
      expect(settingsRowVisible(const _Hidden(), {}), isFalse);
      expect(settingsRowVisible(const Padding(padding: EdgeInsets.zero, child: _Hidden()), {}), isFalse);
      expect(settingsRowVisible(const SizedBox(), {}), isTrue);
    });
    test('a group counts its visible rows; its own switch zeroes it', () {
      final g = _groups();
      expect(settingsVisibleCount(g[0], {}), 2);
      expect(settingsVisibleCount(g[2], {'x.off'}), 0);
      expect(settingsVisibleCount(g[3], {'g.off'}), 0);
      expect(settingsVisibleCount(g[3], {}), 1);
    });
  });

  testWidgets('the list shows the categories only; a group with every row off is not listed', (tester) async {
    AppConfig.disableList = ['x.off', 'g.off'];
    await tester.pumpWidget(layoutHost(_page(), scale: 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('more.cat.a')), findsOneWidget);
    expect(find.byKey(const ValueKey('more.cat.b')), findsOneWidget);
    expect(find.byKey(const ValueKey('more.cat.c')), findsNothing);
    expect(find.byKey(const ValueKey('more.cat.d')), findsNothing);
    expect(find.text('a-row-1'), findsNothing);
    expect(find.text(appCountText(120)), findsOneWidget);
  });

  testWidgets('a row pushes /more/<id> with its rows; back returns to the list', (tester) async {
    final names = <String?>[];
    await tester.pumpWidget(layoutHost(
      Navigator(
        observers: [_Names(names)],
        onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => Scaffold(body: _page())),
      ),
      scale: 1,
      scaffold: false,
    ));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('more.cat.a')));
    await tester.pumpAndSettle();
    expect(names.last, '/more/a');
    expect(find.text('a-row-1'), findsOneWidget);
    expect(find.text('a-row-2'), findsOneWidget);
    Navigator.of(tester.element(find.byType(AppSettingsCategoryPage))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('more.cat.a')), findsOneWidget);
    expect(find.text('a-row-1'), findsNothing);
  });

  testWidgets('a search shows the flat rows, an empty one the categories', (tester) async {
    await tester.pumpWidget(layoutHost(_page(), scale: 1));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'a-row');
    await tester.pump();
    expect(find.text('a-row-1'), findsOneWidget);
    expect(find.byKey(const ValueKey('more.cat.a')), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.byKey(const ValueKey('more.cat.a')), findsOneWidget);
  });

  testWidgets('fewer than three categories stay flat', (tester) async {
    await tester.pumpWidget(layoutHost(_page(groups: _groups().take(2).toList()), scale: 1));
    await tester.pump();
    expect(find.byKey(const ValueKey('more.cat.a')), findsNothing);
    expect(find.text('a-row-1'), findsOneWidget);
  });

  testWidgets('a requested category id opens on the host; an unknown id is dropped', (tester) async {
    final groups = _groups();
    final page = _page(groups: groups);
    await tester.pumpWidget(layoutHost(AppMoreCategoryHost(groups: () => groups, child: page), scale: 1));
    await tester.pump();
    AppNavigator.openMoreCategory('nope');
    await tester.pumpAndSettle();
    expect(AppNavigator.requestedMoreCategory.value, isNull);
    expect(find.text('a-row-1'), findsNothing);
    AppNavigator.openMoreCategory('b');
    await tester.pumpAndSettle();
    expect(find.text('b-row-1'), findsOneWidget);
  });

  test('moreCategoryOf reads /more/<id> only', () {
    expect(AppNavigator.moreCategoryOf('/more/prefs'), 'prefs');
    expect(AppNavigator.moreCategoryOf('/app/more/prefs'), isNull);
    expect(AppNavigator.moreCategoryOf('/more'), isNull);
    expect(AppNavigator.moreCategoryOf('/dashboard/more'), isNull);
    expect(AppNavigator.moreCategoryOf(null), isNull);
  });

  testWidgets('layout: the list (long titles, a 120 badge) and a category page', (tester) async {
    final groups = [
      for (var i = 0; i < 4; i++)
        AppSettingsGroup(
          id: 'g$i',
          section: i < 2 ? 0 : 1,
          badge: i == 1 ? 120 : 0,
          title: '$_longAr $_longEn',
          subtitle: '$_longAr $_longEn',
          icon: Icons.tune_rounded,
          children: [for (var j = 0; j < 3; j++) AppSettingsTile(icon: Icons.circle_outlined, label: '$_longAr $j', subtitle: _longEn, onTap: () {})],
        ),
    ];
    await expectNoLayoutErrors(tester, () => _page(groups: groups));
    await expectNoLayoutErrors(tester, () => AppSettingsCategoryPage(group: groups[1]), scaffold: false);
  });
}

class _Names extends NavigatorObserver {
  _Names(this.names);
  final List<String?> names;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}
