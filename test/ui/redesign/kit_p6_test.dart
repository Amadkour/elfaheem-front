// The p6 kit round: the filled danger button, the pinned sheet footer, the person's digits in inputs, counters, chips and
// tabs, the selected chip's accent, the two-field area picker, the hero tiles' height and delta tone.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_avatar_fill.dart';
import 'package:flutter_education_app/design/app_overlays.dart';
import 'package:flutter_education_app/design/app_hero.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';
import 'redesign_harness.dart';

const _cairo = EduArea(id: 5, key: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', hasChildren: true);
const _giza = EduArea(id: 7, key: 'giza', nameAr: 'الجيزة', nameEn: 'Giza', hasChildren: true);
const _nasr = EduArea(id: 6, key: 'nasr', nameAr: 'مدينة نصر', nameEn: 'Nasr City', level: 2);
Future<List<EduArea>> _load(int? p) async => p == null ? [_cairo, _giza] : [_nasr];

/// What the field's well draws (its controller keeps the Latin text).
String _drawn(WidgetTester t) => t.state<EditableTextState>(find.byType(EditableText)).renderEditable.text!.toPlainText();

Color? _fill(WidgetTester t, Type of) {
  final boxes = t.widgetList<AnimatedContainer>(find.descendant(of: find.byType(of), matching: find.byType(AnimatedContainer)));
  return (boxes.first.decoration! as BoxDecoration).color;
}

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    AppDigits.mode = AppDigits.productDefault;
  });
  tearDown(() {
    AppConfig.lang = 'ar';
    AppDigits.mode = AppDigits.productDefault;
  });

  group('danger filled', () {
    testWidgets('lays out; the destructive confirm uses it', (tester) async {
      await expectNoLayoutErrors(
          tester,
          () => Column(children: [
                for (final s in AppButtonSize.values) AppButton.dangerFilled(label: 'Delete', size: s, onPressed: () {}),
                const AppButton.dangerFilled(label: 'Delete', onPressed: null),
              ]));
      await tester.pumpWidget(kitHost(const AppConfirmDialog(message: 'Delete it?', danger: true, confirmLabel: 'Delete')));
      await tester.pumpAndSettle();
      final b = tester.widget<AppButton>(find.byKey(const ValueKey('app.confirm.ok')));
      expect(b.variant, AppButtonVariant.dangerFilled);
    });

    testWidgets('is a fill with a readable white label', (tester) async {
      await tester.pumpWidget(kitHost(AppButton.dangerFilled(label: 'Delete', onPressed: () {})));
      final fill = _fill(tester, AppButton)!;
      final ink = tester.widget<Text>(find.text('Delete')).style!.color!;
      final (a, b) = (fill.computeLuminance(), ink.computeLuminance());
      expect((b + .05) / (a + .05), greaterThanOrEqualTo(4.5));
    });
  });

  group('sheet footer', () {
    Widget sheet() => AppSheetContent(
          title: 'Settings',
          footer: Row(children: [
            Expanded(child: AppButton.primary(label: 'Save', onPressed: () {}, expand: true)),
            AppSpace.gapXs,
            AppButton.ghost(label: 'Cancel', onPressed: () {}),
          ]),
          children: [
            AppField(controller: TextEditingController(), label: 'Name'),
            for (var i = 0; i < 30; i++) ListTile(title: Text('Row $i')),
          ],
        );
    Widget opener(AppSheetMode m) => Builder(
        builder: (c) => TextButton(onPressed: () => showAppSheet<void>(c, (_) => sheet(), mode: m), child: const Text('open')));

    for (final m in [AppSheetMode.auto, AppSheetMode.side]) {
      testWidgets('lays out in ${m.name}', (tester) async {
        await expectNoLayoutErrors(tester, () => opener(m), act: (t) => t.tap(find.text('open')));
      });
    }

    testWidgets('stays put while the body scrolls, and above the keyboard', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(kitHost(opener(AppSheetMode.auto), reduce: true));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final before = tester.getRect(find.text('Save'));
      await tester.drag(find.text('Row 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Save')), before);
      await tester.drag(find.text('Row 9'), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      for (final keyboard in [336.0, 620.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // the same field: it keeps its focus when the footer leaves its pinned place
        expect(tester.state<EditableTextState>(find.byType(EditableText)).widget.focusNode.hasFocus, isTrue);
        if (keyboard < 400) expect(tester.getRect(find.text('Save')).bottom, lessThan(844 - keyboard));
      }
    });
  });

  group('digits', () {
    testWidgets('a number field draws Arabic-Indic digits and keeps Latin ones', (tester) async {
      final ctl = TextEditingController(text: '12.5');
      num? got;
      await tester.pumpWidget(kitHost(AppNumberField(controller: ctl, decimals: 1, min: 0, max: 900, onChanged: (v) => got = v)));
      expect(_drawn(tester), '١٢٫٥');
      await tester.enterText(find.byType(TextField), '٤٥٫٥');
      await tester.pump();
      expect((ctl.text, got), ('45.5', 45.5));
      expect(_drawn(tester), '٤٥٫٥');
      await tester.enterText(find.byType(TextField), '46');
      expect((ctl.text, got), ('46', 46));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump(const Duration(seconds: 1));
      expect(ctl.text, '47');
      ctl.text = '950'; // the caller writes
      await tester.pump();
      expect(_drawn(tester), '٩٥٠');
      expect(find.textContaining('ds_num_max'), findsOneWidget); // the range error (no translations here)
      AppDigits.configure('latin');
      ctl.text = '31';
      await tester.pump();
      expect(_drawn(tester), '31');
    });

    testWidgets('a number field fits any width', (tester) async {
      for (final w in [56.0, 90.0, 104.0, 140.0, 156.0, 300.0]) {
        await expectNoLayoutErrors(
            tester,
            () => Align(
                  alignment: AlignmentDirectional.topStart,
                  child: SizedBox(width: w, child: AppNumberField(initialValue: 120, min: 0, max: 500)),
                ));
      }
      // a dialog asks for intrinsic sizes
      await tester.pumpWidget(kitHost(AlertDialog(content: AppNumberField(initialValue: 3, label: 'Seats'))));
      expect(tester.takeException(), isNull);
    });

    testWidgets('counters, chips, tabs, discount', (tester) async {
      Widget all() => Column(children: [
            AppField(controller: TextEditingController(text: 'abcde'), label: 'x', maxLength: 300),
            AppChip(label: 'ناجح (10)', onTap: () {}),
            AppChip(label: 'Python 3', onTap: () {}),
            AppTabs(items: const [AppTabItem('الكل', count: 12), AppTabItem('مفتوح (7)')], index: 0, onChanged: (_) {}),
            const PackagePriceText(price: 500, finalPrice: 450, currency: 'EGP', discountPercent: 10),
          ]);
      await tester.pumpWidget(kitHost(all()));
      for (final s in ['٥/٣٠٠', 'ناجح (١٠)', 'Python 3', '١٢', 'مفتوح (٧)', 'خصم ١٠٪']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      AppDigits.configure('latin');
      await tester.pumpWidget(kitHost(KeyedSubtree(key: UniqueKey(), child: all())));
      for (final s in ['5/300', 'ناجح (10)', '12', 'مفتوح (7)']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
    });
  });

  testWidgets('a selected chip wears the teacher accent, the area ink, else the kit ink', (tester) async {
    Future<(Color?, BuildContext)> pump({AppArea? area, AppRoleAccent? role}) async {
      await tester.pumpWidget(kitHost(AppChip(key: UniqueKey(), label: 'x', selected: true, onTap: () {}), area: area, role: role));
      return (_fill(tester, AppChip), tester.element(find.byType(AppChip)));
    }

    final t = await pump(role: AppRoleAccent.teacher);
    expect(t.$1, isNot(t.$2.colors.kit.ink));
    expect(t.$1, t.$2.colors.kit.role(AppRoleAccent.teacher).a);
    final s = await pump(area: AppArea.exam);
    expect(s.$1, s.$2.colors.kit.area(AppArea.exam).ink);
    final p = await pump(role: AppRoleAccent.parent);
    expect(p.$1, p.$2.colors.kit.ink);
  });

  testWidgets('a field focuses in the role accent', (tester) async {
    Future<(Color, Color)> ink(AppRoleAccent? r) async {
      await tester.pumpWidget(kitHost(AppField(key: UniqueKey(), controller: TextEditingController(), label: 'x'), role: r));
      final ctx = tester.element(find.byType(AppField));
      return (tester.widget<TextField>(find.byType(TextField)).decoration!.focusedBorder!.borderSide.color, appFieldFocusInk(ctx));
    }

    final t = await ink(AppRoleAccent.teacher);
    // the teacher's accent is the brand petrol itself now (A2), so only the wiring is checked
    expect(t.$1, t.$2);
  });

  testWidgets('the WhatsApp glyph and the avatars', (tester) async {
    Widget body() => Column(children: [
          AppButton.primary(label: 'Send the code on WhatsApp', glyph: 'whatsapp', onPressed: () {}),
          for (final n in ['سارة', 'Omar', 'ليلى', '']) AppAvatar(name: n, size: 24),
        ]);
    await expectNoLayoutErrors(tester, body);
    await tester.pumpWidget(kitHost(body()));
    expect(hasKitLineGlyph('whatsapp'), isTrue);
    expect(find.byType(KitLineIcon), findsOneWidget);
    final ctx = tester.element(find.byType(AppAvatar).first);
    expect(appAvatarFill(ctx, 'سارة'), appAvatarFill(ctx, ' سارة '));
    expect({for (final n in ['a', 'b', 'c', 'd', 'e']) appAvatarFill(ctx, n).fill.colors.first}, hasLength(5));
  });

  testWidgets("a card's head action sits on the end edge", (tester) async {
    Widget card(Widget a) => SizedBox(width: 600, child: AppCard(title: 'T', action: a, padding: EdgeInsets.zero, child: const Text('body')));
    for (final wrap in [false, true]) {
      const a = Text('All', key: ValueKey('a'));
      await tester.pumpWidget(kitHost(card(wrap ? const Flexible(child: a) : a), dir: TextDirection.ltr));
      expect(tester.getRect(find.byKey(const ValueKey('a'))).right, moreOrLessEquals(tester.getRect(find.byType(AppCard)).right, epsilon: 1));
    }
    await expectNoLayoutErrors(tester, () => AppCard(title: 'A long title ' * 4, action: AppButton.ghost(label: 'A long action label', onPressed: () {}), child: const Text('b')));
  });

  test('countText groups thousands', () {
    String n(int v) => countText(v, ar1: 'طالب', arFew: '{n} طلاب', arMany: '{n} طالب', en1: '1 student', en: '{n} students');
    expect(n(12500), '١٢٬٥٠٠ طالب');
    AppConfig.lang = 'en';
    expect((n(12500), n(950)), ('12,500 students', '950 students'));
  });

  group('drawer and dialog', () {
    Widget opener(void Function(BuildContext) open) => Builder(builder: (c) => TextButton(onPressed: () => open(c), child: const Text('open')));
    void drawer(BuildContext c) => showAppDrawer<void>(c,
        title: 'Parent',
        icon: Icons.person_rounded,
        footer: AppButton.primary(label: 'Save', expand: true, onPressed: () {}),
        builder: (_) => Column(children: [for (var i = 0; i < 20; i++) ListTile(title: Text('Row $i'))]));
    void dialog(BuildContext c, {bool? close, List<Widget> actions = const []}) =>
        showAppDialog<void>(c, title: 'A title that is long enough to wrap', icon: Icons.info_outline, body: const Text('b'), closeButton: close, actions: actions);

    testWidgets('lay out', (tester) async {
      await expectNoLayoutErrors(tester, () => opener(drawer), act: (t) => t.tap(find.text('open')));
      await expectNoLayoutErrors(tester, () => opener(dialog), act: (t) => t.tap(find.text('open')));
    });

    testWidgets('the footer takes the whole width; the dialog closes', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1360, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(kitHost(opener(drawer), reduce: true));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      expect(tester.getSize(find.byType(AppButton)).width, greaterThan(420));
      await tester.tap(find.byKey(const ValueKey('app.overlay.close')));
      await tester.pumpAndSettle();
      expect(find.text('Parent'), findsNothing);

      final close = find.byKey(const ValueKey('app.overlay.close'));
      for (final (shown, open) in <(bool, void Function(BuildContext))>[
        (true, dialog),
        (false, (c) => dialog(c, close: false)),
        (false, (c) => dialog(c, actions: [const Text('x')])),
        (true, (c) => dialog(c, close: true, actions: [const Text('x')])),
      ]) {
        await tester.pumpWidget(kitHost(KeyedSubtree(key: UniqueKey(), child: opener(open)), reduce: true));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(close, shown ? findsOneWidget : findsNothing);
        shown ? await tester.tap(close) : Navigator.of(tester.element(find.text('b'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('b'), findsNothing);
      }
    });
  });

  group('area picker in two fields', () {
    Widget picker({void Function(EduArea, EduArea?)? on}) => EduAreaPicker(
        loadAreas: _load, level1: _cairo, level2: _nasr, split: true, required: true, address: TextEditingController(), onChanged: on ?? (_, _) {});

    testWidgets('lays out', (tester) async {
      await expectNoLayoutErrors(tester, picker);
      await expectNoLayoutErrors(tester, () => EduAreaPicker(loadAreas: _load, split: true, onChanged: (_, _) {}));
    });

    testWidgets('side by side on wide, stacked on a phone; the city opens its own list', (tester) async {
      final one = find.byKey(const ValueKey('edu.area.level1')), two = find.byKey(const ValueKey('edu.area.level2'));
      (EduArea, EduArea?)? got;
      await tester.pumpWidget(kitHost(SizedBox(width: 600, child: picker(on: (a, b) => got = (a, b)))));
      expect(tester.getTopLeft(one).dy, tester.getTopLeft(two).dy);
      await tester.tap(find.text('مدينة نصر'));
      await tester.pumpAndSettle();
      expect(find.text('الجيزة'), findsNothing);
      await tester.tap(find.descendant(of: find.byType(ListTile), matching: find.text('مدينة نصر')));
      await tester.pumpAndSettle();
      expect(got, (_cairo, _nasr));
      await tester.pumpWidget(kitHost(SizedBox(width: 340, child: picker())));
      expect(tester.getTopLeft(two).dy, greaterThan(tester.getBottomLeft(one).dy));
    });
  });

  group('hero tiles', () {
    const stats = [
      AppHeroStat(value: '120', label: 'a', delta: '+12%'),
      AppHeroStat(value: '30', label: 'b', delta: '-3%'),
      AppHeroStat(value: '5', label: 'c'),
      AppHeroStat(value: '9', label: 'd', delta: '-1', deltaTone: AppHeroDelta.neutral, icon: Icons.star_rounded),
    ];

    testWidgets('a row of tiles is one height, on wide and on a phone', (tester) async {
      await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: AppHero(title: 'x', stats: stats, statsOnPhone: true)));
      for (final w in [1360.0, 390.0]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(w, 900);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(kitHost(const AppHero(title: 'x', stats: stats, statsOnPhone: true), role: AppRoleAccent.superAdmin));
        await tester.pumpAndSettle();
        final hs = {
          for (final e in find.byType(AppHeroStat).evaluate())
            tester.getSize(find.descendant(of: find.byWidget(e.widget), matching: find.byType(Container)).first).height
        };
        expect(hs, hasLength(1), reason: '$w');
      }
    });

    testWidgets('delta tones', (tester) async {
      expect([for (final s in stats) s.deltaToneUsed],
          [AppHeroDelta.up, AppHeroDelta.down, AppHeroDelta.up, AppHeroDelta.neutral]);
      expect(const AppHeroStat(value: '1', label: 'x', delta: '\u200E\u2212٣٪').deltaToneUsed, AppHeroDelta.down);
      await tester.pumpWidget(kitHost(const Row(children: [Expanded(child: AppHeroStat(value: '1', label: 'a', delta: '+1')), Expanded(child: AppHeroStat(value: '1', label: 'b', delta: '-1'))])));
      Color? of(String s) => tester.widget<Text>(find.text(s)).style!.color;
      expect(of('+1'), isNot(of('-1')));
    });
  });
}
