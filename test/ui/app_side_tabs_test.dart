// AppSideTabs (lib/design/app_side_tabs.dart, COURSE_PROFILE_PLAN §1.4 / C1): the three shapes with five long
// items, counts 0 / 3 / 120, a live dot and an alert; 48 dp targets; dock labels whole at 320 px with textScaler
// 1.3; arrow keys + Enter; a switched-off featureKey; Reduce motion parks the live dot.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_side_tabs.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _ar = ['الرئيسية', 'الحصص', 'الطلاب', 'الإعلانات', 'عن الدورة'];
const _en = ['Home', 'Classes', 'Students and attendance', 'Announcements', 'About the course'];
const _ids = ['overview', 'sessions', 'people', 'announcements', 'about'];

List<AppSideTabItem> _items({String? offKey}) {
  final ar = AppConfig.lang == 'ar';
  final labels = ar ? _ar : _en;
  final hints = ar
      ? ['ما التالي في دورتك', 'الحصص والاجتماعات', 'الطلاب والحضور', 'رسائل إلى طلابك', 'المعلومات والإعدادات']
      : [
          'What comes next in your course',
          'Classes and meetings',
          'Students and attendance records',
          'Messages to your students',
          'Details and settings'
        ];
  const icons = [Icons.home_outlined, Icons.event_note_outlined, Icons.groups_outlined, Icons.campaign_outlined, Icons.info_outline];
  return [
    for (var i = 0; i < 5; i++)
      AppSideTabItem(
        id: _ids[i],
        label: labels[i],
        hint: hints[i],
        icon: icons[i],
        count: const [0, 3, 120, 7, 0][i],
        live: i == 1,
        alert: i == 4,
        featureKey: i == 3 ? offKey : null,
      ),
  ];
}

Widget _tabs(AppSideTabsMode? mode, {String selected = 'overview', ValueChanged<String>? onSelected, String? offKey}) =>
    Align(
      alignment: AlignmentDirectional.topStart,
      child: SingleChildScrollView(
        child: AppSideTabs(items: _items(offKey: offKey), selectedId: selected, onSelected: onSelected ?? (_) {}, mode: mode),
      ),
    );

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child, {double scale = 1.3, bool reduce = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(layoutHost(
      Builder(
          builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduce), child: child)),
      scale: scale));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  _sevenDockTests();
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  test('the page width picks the shape', () {
    expect(AppSideTabsMode.forWidth(1400), AppSideTabsMode.rail);
    expect(AppSideTabsMode.forWidth(1000), AppSideTabsMode.rail);
    expect(AppSideTabsMode.forWidth(999), AppSideTabsMode.compact);
    expect(AppSideTabsMode.forWidth(700), AppSideTabsMode.compact);
    expect(AppSideTabsMode.forWidth(699), AppSideTabsMode.dock);
    expect(AppSideTabsMode.forWidth(320), AppSideTabsMode.dock);
  });

  for (final mode in AppSideTabsMode.values) {
    testWidgets('no layout errors: ${mode.name}', (tester) async {
      await expectNoLayoutErrors(tester, () => _tabs(mode, selected: 'sessions'));
    });
  }

  testWidgets('no layout errors: the frame picks its shape', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => AppSideTabsFrame(
            items: _items(), selectedId: 'people', onSelected: (_) {}, child: const Center(child: Text('body'))));
  });

  for (final mode in AppSideTabsMode.values) {
    testWidgets('every target is 48 dp or more and labelled: ${mode.name}', (tester) async {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        await _pumpAt(tester, const Size(320, 900), _tabs(mode), reduce: true);
        final cells = find.descendant(of: find.byType(AppSideTabs), matching: find.byType(InkWell));
        expect(cells, findsNWidgets(5));
        for (final e in cells.evaluate()) {
          final s = tester.getSize(find.byWidget(e.widget));
          expect(s.width, greaterThanOrEqualTo(48), reason: '${mode.name} $lang');
          expect(s.height, greaterThanOrEqualTo(48), reason: '${mode.name} $lang');
        }
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }
    });
  }

  testWidgets('dock and compact labels are whole at 320 px with textScaler 1.3', (tester) async {
    for (final mode in [AppSideTabsMode.dock, AppSideTabsMode.compact]) {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        await _pumpAt(tester, const Size(320, 900), _tabs(mode), reduce: true);
        for (final label in lang == 'ar' ? _ar : _en) {
          final f = find.text(label);
          expect(f, findsOneWidget, reason: label);
          final p = tester.renderObject<RenderParagraph>(f);
          expect(p.didExceedMaxLines, isFalse, reason: '$label cut (${mode.name} $lang)');
          // the fitted label stays inside its cell
          final cell = find.ancestor(of: f, matching: find.byType(InkWell));
          final box = tester.getRect(cell);
          final r = tester.getRect(f);
          expect(r.left >= box.left - 0.5 && r.right <= box.right + 0.5, isTrue, reason: '$label spills (${mode.name} $lang)');
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('every item carries Semantics(selected:)', (tester) async {
    await _pumpAt(tester, const Size(1400, 900), _tabs(AppSideTabsMode.rail, selected: 'people'), reduce: true);
    bool? selectedOf(String label) => tester
        .widget<Semantics>(find
            .ancestor(
                of: find.text(label),
                matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.selected != null))
            .first)
        .properties
        .selected;
    expect(selectedOf(_ar[2]), isTrue);
    for (final l in [_ar[0], _ar[1], _ar[3], _ar[4]]) {
      expect(selectedOf(l), isFalse, reason: l);
    }
  });

  for (final (mode, next, prev) in [
    (AppSideTabsMode.rail, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp),
    (AppSideTabsMode.compact, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp),
    // Arabic: the next item is to the left
    (AppSideTabsMode.dock, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight),
  ]) {
    testWidgets('arrow keys move, Enter opens: ${mode.name}', (tester) async {
      final opened = <String>[];
      await _pumpAt(tester, const Size(1400, 900), _tabs(mode, onSelected: opened.add), reduce: true);
      Focus.of(tester.element(find.text(_ar[0]))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(next);
      await tester.sendKeyEvent(next);
      await tester.sendKeyEvent(prev);
      await tester.pump();
      expect(Focus.of(tester.element(find.text(_ar[1]))).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(opened, ['sessions']);
      await tester.sendKeyEvent(next);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(opened, ['sessions', 'people']);
    });
  }

  testWidgets('a tap opens the item', (tester) async {
    final opened = <String>[];
    await _pumpAt(tester, const Size(320, 640), _tabs(null, onSelected: opened.add), reduce: true);
    await tester.tap(find.text(_ar[3]));
    expect(opened, ['announcements']);
  });

  testWidgets('a switched-off featureKey hides its item; one item left draws no tabs', (tester) async {
    AppConfig.disableList = ['course.announcements'];
    await _pumpAt(tester, const Size(1400, 900), _tabs(AppSideTabsMode.rail, offKey: 'course.announcements'),
        reduce: true);
    expect(find.text(_ar[3]), findsNothing);
    expect(find.text(_ar[0]), findsOneWidget);
    expect(find.descendant(of: find.byType(AppSideTabs), matching: find.byType(InkWell)), findsNWidgets(4));

    AppConfig.disableList = ['k'];
    await _pumpAt(
        tester,
        const Size(1400, 900),
        AppSideTabsFrame(
          items: const [
            AppSideTabItem(id: 'a', label: 'A', icon: Icons.home_outlined),
            AppSideTabItem(id: 'b', label: 'B', icon: Icons.info_outline, featureKey: 'k'),
          ],
          selectedId: 'a',
          onSelected: (_) {},
          child: const Text('body'),
        ),
        reduce: true);
    expect(find.text('body'), findsOneWidget);
    expect(find.byType(AppSideTabs), findsNothing);
    expect(find.text('A'), findsNothing);
  });

  for (final mode in AppSideTabsMode.values) {
    testWidgets('Reduce motion parks the live dot: ${mode.name}', (tester) async {
      await _pumpAt(tester, const Size(1400, 900), _tabs(mode), reduce: false);
      expect(tester.binding.transientCallbackCount, greaterThan(0), reason: 'the live dot pulses');
      await _pumpAt(tester, const Size(1400, 900), _tabs(mode), reduce: true);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.binding.transientCallbackCount, 0, reason: 'nothing moves under Reduce motion');
    });
  }
}

// Seven items: the dock scrolls sideways (teacher round 2, B2).
List<AppSideTabItem> _seven() => [
      for (var i = 0; i < 7; i++) AppSideTabItem(id: 't$i', label: 'Tab $i', icon: Icons.circle_outlined),
    ];

void _sevenDockTests() {
  for (final w in [320.0, 700.0]) {
    testWidgets('seven items: the dock scrolls, segments max(64, w / 5.5), no errors at $w', (tester) async {
      AppConfig.lang = 'ar';
      await _pumpAt(tester, Size(w, 640),
          Align(alignment: Alignment.bottomCenter, child: AppSideTabs(items: _seven(), selectedId: 't0', onSelected: (_) {}, mode: AppSideTabsMode.dock)),
          reduce: true);
      expect(tester.takeException(), isNull);
      final cell = find.descendant(of: find.byType(AppSideTabs), matching: find.byType(InkWell)).first;
      expect(tester.getSize(cell).width, closeTo(w / 5.5 < 64 ? 64 : w / 5.5, 0.6));
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  }

  testWidgets('seven items: the selected tab is scrolled into view', (tester) async {
    AppConfig.lang = 'ar';
    await _pumpAt(tester, const Size(320, 640),
        Align(alignment: Alignment.bottomCenter, child: AppSideTabs(items: _seven(), selectedId: 't6', onSelected: (_) {}, mode: AppSideTabsMode.dock)),
        reduce: true);
    await tester.pump(const Duration(milliseconds: 100));
    final r = tester.getRect(find.text('Tab 6'));
    expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$r');
  });
}
