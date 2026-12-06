// T6 (teacher account and money): the new plain-value widgets draw without overflow at 320x640 and 1400x900, ar/en,
// textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppAccent;
import 'package:flutter_education_app/features/profile/teacher/t2b_account.dart';
import 'package:flutter_education_app/features/profile/teacher/t2b_edit_side.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  testWidgets('edit side column', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: T2bEditSide(account: ('مصرف الراجحي اسم طويل جدًا لحساب السحب', 'SA44 8000 •••• •••• 2207'), onManage: () {}),
      ),
    );
    await expectNoLayoutErrors(t, () => SingleChildScrollView(child: T2bEditSide(account: null, onManage: null)));
  });

  testWidgets('shortcut cards', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: Column(children: [
          for (final a in [AppAccent.grape, AppAccent.sun, AppAccent.mint, AppAccent.sky])
            T2bShortcutCard(
              item: T2bShortcut(
                id: 'x${a.name}',
                accent: a,
                icon: Icons.fact_check_outlined,
                title: 'الاختبارات وبنوك الأسئلة والشهادات',
                meta: 'كل اختباراتك في مكان واحد و١٢ ورقة تنتظر التصحيح',
                badge: '١٢ طلبًا',
                onTap: () {},
              ),
            ),
        ]),
      ),
    );
  });
}
