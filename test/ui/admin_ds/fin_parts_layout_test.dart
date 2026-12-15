// The parts the super admin's money, pricing and admins pages share (sup_parts_fin.dart): no overflow at 320x640 and
// 1400x900, Arabic + English, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show PendingRefund, PendingRefundsCard;
import 'package:flutter_education_app/features/admin/sup/sup_parts_fin.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز الشريف القحطاني';

void main() {
  testWidgets('table (cards on a phone), timeline, refunds that wait', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        FinTable(
          columns: const [FinCol('المعلم', flex: 20, primary: true), FinCol('المبلغ'), FinCol('الحالة')],
          rows: 3,
          cell: (_, r, c) => switch (c) {
            0 => const FinPerson(name: _long, line: 'a.very.long.email.address@example.com', ltr: true),
            1 => const FinAmount(1234567.89, 'EGP', note: _long),
            _ => const FinRoleTag(role: 'admin', label: _long),
          },
          actionSlots: 2,
          actions: (_, r) => [
            FinSquare(icon: Icons.check_rounded, tooltip: 'ok', onTap: () {}),
            FinMenu(items: [finItem(Icons.edit_outlined, _long, () {})]),
          ],
        ),
        const FinTimeline(items: [
          (when: 'قبل 3 ساعات', title: _long, line: _long, tone: AppTone.success),
          (when: 'أمس', title: _long, line: null, tone: null),
        ]),
        const PendingRefundsCard(count: 12, refunds: [PendingRefund(1, 20841, 1234567.5, 'EGP', _long, 'pending')]),
      ]),
    );
  });

  testWidgets('side sheet with a pair, a switch, a drop box and the typed name', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => FinSheet(
        title: _long,
        subtitle: _long,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          FinPair(AppField(controller: TextEditingController(), label: _long), AppField(controller: TextEditingController(), label: _long)),
          FinSwitchRow(title: _long, subtitle: _long, value: true, onChanged: (_) {}),
          FinDrop(title: _long, hint: _long, onTap: () {}),
          FinTypeName(controller: TextEditingController(), label: _long, word: _long),
        ]),
        actions: [AppButton.primary(label: 'حفظ', onPressed: () {}), AppButton.secondary(label: 'إلغاء', onPressed: () {})],
      ),
    );
  });
}
