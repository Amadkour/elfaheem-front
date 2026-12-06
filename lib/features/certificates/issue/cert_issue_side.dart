// features/certificates/issue/cert_issue_side.dart
//
// The issue page's side column on a wide window (redesign Tea2Certs, every step): "Your choices" (the method, the
// course, the design, the recipients, the languages, each only once it is known) and one line on what the student
// gets by email. Plain values; the flow passes what it holds.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// One line of the choices: a label and what was chosen.
typedef IssueChoice = ({String label, String value});

class IssueChoicesSide extends StatelessWidget {
  const IssueChoicesSide({super.key, required this.choices, this.email = true});

  final List<IssueChoice> choices;

  /// The email note under the card (off when the batch sends no email).
  final bool email;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.kit.primaryTone;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        title: 't7_choices'.tr,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < choices.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(choices[i].label, style: AppType.meta(context)),
                AppSpace.gapSm,
                Expanded(
                  child: Text(
                    choices[i].value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            ),
        ]),
      ),
      if (email) ...[
        AppSpace.gapMd,
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.mail_outline_rounded, size: AppIconSize.md, color: t.ink),
            AppSpace.gapXs,
            Expanded(child: Text('t7_email_note'.tr, style: AppType.label(context).copyWith(color: t.ink))),
          ]),
        ),
      ],
    ]);
  }
}
