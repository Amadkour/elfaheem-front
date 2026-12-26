// lib/features/teachers/offer/offer_type_fields.dart — the package form's «انفرادي ولا جماعي؟» (D-2933, D-2951): two
// option cards. Plain values: the form owns the draft.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show kPackageLockedOpacity;

/// The narrowest an option card of the offer questions stands beside another.
const double kPackageOptionMin = 200;

/// One student in each session or a group. [locked] (students joined): drawn faded, taps do nothing.
class PackageTypeQuestion extends StatelessWidget {
  const PackageTypeQuestion({super.key, required this.value, required this.onChanged, this.locked = false, this.error});

  /// individual | group
  final String? value;
  final ValueChanged<String> onChanged;
  final bool locked;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // a phone stacks them: the glyph sits beside the words there, so the two take half the height
    Widget option(String k, IconData icon, bool inline) => TeaOption(
          key: ValueKey('package.type.$k'),
          icon: icon,
          title: 'pko_type_$k'.tr,
          hint: 'pko_type_${k}_sub'.tr,
          inline: inline,
          selected: value == k,
          onTap: locked ? () {} : () => onChanged(k),
        );
    return TeaLabeled(
      'pko_type_q'.tr,
      Opacity(
        opacity: locked ? kPackageLockedOpacity : 1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, box) {
            final stacked = box.maxWidth < kPackageOptionMin * 2 + AppSpace.sm;
            return TeaGrid(min: kPackageOptionMin, children: [
              option('individual', Icons.person_outline_rounded, stacked),
              option('group', Icons.groups_outlined, stacked),
            ]);
          }),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(error!, key: const ValueKey('package.error.group_type'), style: AppType.meta(context).copyWith(color: c.danger)),
            ),
        ]),
      ),
      required: true,
    );
  }
}
