// lib/features/profile/teacher/t2b_edit_side.dart
//
// The side column of the teacher's "Edit account" page (Tea2Account `screen=edit`): the payout method the teacher is
// paid on (the default withdrawal account, with the way to manage them) and the one-line note that says where these
// details show. Plain values in, so the layout harness can test it; the page hands in the loaded account.
//
//   T2bEditSide(account: ('Bank', 'SA44 •••• 2207'), onManage: …)   // account null: no account yet
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

class T2bEditSide extends StatelessWidget {
  const T2bEditSide({super.key, required this.account, required this.onManage, this.icon = Icons.account_balance_outlined});

  /// (name, masked destination) of the default account; null when the teacher has none.
  final (String, String)? account;
  final VoidCallback? onManage;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final acc = account;
    final manage = onManage;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        key: const ValueKey('edit.side.payout'),
        title: 't2_edit_payout_t'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (acc != null)
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [c.cardBg, set.tint]),
                borderRadius: BorderRadius.circular(AppRadius.tile),
                border: Border.all(color: set.a, width: AppBorder.strong),
              ),
              child: Row(children: [
                AppIconBox(icon: icon, tone: c.kit.primaryTone),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(acc.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                    Text(acc.$2, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: AppType.meta(context)),
                  ]),
                ),
                const SizedBox(width: AppSpace.sm),
                Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  decoration: BoxDecoration(color: set.a, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, size: AppIconSize.sm, color: appInkOnFill(context, set.a)),
                ),
              ]),
            )
          else
            Text('t2_edit_payout_none'.tr, style: AppType.meta(context)),
          if (manage != null) ...[
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.ghost(key: const ValueKey('edit.side.manage'), label: 't2_edit_payout_manage'.tr, onPressed: manage),
            ),
          ],
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      Container(
        key: const ValueKey('edit.side.note'),
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: c.kit.primaryTone.tint,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.kit.line, width: AppBorder.hairline),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: c.kit.primaryTone.ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('t2_edit_note'.tr, style: AppType.label(context).copyWith(color: c.kit.primaryTone.ink))),
        ]),
      ),
    ]);
  }
}
