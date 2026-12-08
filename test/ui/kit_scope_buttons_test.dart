// The kit round of D-2255: a sheet / dialog keeps the opener's scope, the new button variants, names without titles.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  test('a name loses its titles, never its own letters', () {
    for (final (name, first) in [
      ('أ. ماجد الشهري', 'ماجد'), ('أ.ماجد', 'ماجد'), ('د. سارة', 'سارة'), ('أ.د. منى علي', 'منى'), ('د سارة', 'سارة'),
      ('الأستاذة منى', 'منى'), ('الأستاذ الدكتور علي', 'علي'), ('الشيخ خالد', 'خالد'), ('Dr. Mona', 'Mona'), ('mr Majed', 'Majed'),
      ('أحمد', 'أحمد'), ('دينا', 'دينا'), ('مها', 'مها'), ('A. Hamdy', 'A.'), ('Drew', 'Drew'), ('أ.', 'أ.'), ('', ''),
    ]) {
      expect(name.withoutTitle.split(' ').first, first, reason: name);
    }
  });

  for (final (what, size) in [('phone', const Size(390, 844)), ('web', const Size(1360, 900))]) {
    testWidgets('sheets, dialogs and drawers keep the opener\'s scope: $what', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext page;
      await tester.pumpWidget(layoutHost(scaffold: false, Scaffold(
              body: AppAreaScope.role(
                  role: AppRoleAccent.parent,
                  child: Builder(builder: (c) {
                    page = c;
                    return const SizedBox();
                  })))));
      AppRoleAccent? seen;
      final probe = Builder(builder: (c) {
        seen = AppAreaScope.roleOf(c);
        return const SizedBox(height: 40, width: 40);
      });
      Future<void> check(String name, void Function() open) async {
        seen = null;
        open();
        await tester.pumpAndSettle();
        expect(seen, AppRoleAccent.parent, reason: name);
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
      }

      await check('sheet', () => showAppSheet<void>(page, (_) => probe));
      await check('side', () => showAppSheet<void>(page, (_) => probe, mode: AppSheetMode.side));
      await check('modal', () => showAppModalSheet<void>(context: page, builder: (_) => probe));
      await check('dialog', () => showAppDialog<void>(page, title: 't', body: probe));
      await check('drawer', () => showAppDrawer<void>(page, title: 't', builder: (_) => probe));
    });
  }

  testWidgets('the new buttons, glyphs and the danger icon button lay out everywhere', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => Wrap(children: [
              AppButton.success(label: 'قبول الطلب', glyph: 'shield', onPressed: () {}),
              AppButton.onHero(label: 'كشف حساب', glyph: 'download', onPressed: () {}),
              AppButton(label: 'التالي', trailingGlyph: 'download', onPressed: () {}),
              AppIconButton(glyph: 'copy', danger: true, tooltip: 'حذف', onPressed: () {}),
              AppIconButton(icon: Icons.delete_outline_rounded, danger: true, tooltip: 'حذف', onPressed: () {}),
              AppTile(glyph: 'wallet', title: 'المحفظة', onTap: () {}),
              const AppIconBox(glyph: 'wallet'),
            ]));
    for (final g in ['download', 'copy', 'wallet']) {
      expect(hasKitLineGlyph(g), isTrue);
    }
  });
}
