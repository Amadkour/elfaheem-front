// lib/features/courses/student/list/explore_parts.dart — pieces of the student's Explore page (Stu1Discover
// `screen=explore`), plain values only.
//
//   ExploreJourneyCta(onTap:)   "ما تدري من وين تبدأ؟": a path glyph, the question and its line, "ابنِ مساري"
//                               (`.k-card.d1-cta`); the button drops under the text on a narrow card
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// Once the interests are set the "Build my path" card is gone; this quiet chip stays to edit them.
class ExploreInterestsChip extends StatelessWidget {
  const ExploreInterestsChip({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.tonal(
          key: const ValueKey('explore.interests'),
          label: t('اهتماماتي', 'My interests'),
          icon: Icons.tune_rounded,
          size: AppButtonSize.sm,
          expand: false,
          onPressed: onTap,
        ),
      );
}

class ExploreJourneyCta extends StatelessWidget {
  const ExploreJourneyCta({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Row(children: [
      const AppIconBox(icon: Icons.route_rounded),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('s7d_explore_cta_title'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
          const SizedBox(height: AppSpace.xxs),
          Text('s7d_explore_cta_sub'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
    ]);
    final button = AppButton.primary(
      key: const ValueKey('explore.journey'),
      label: 's7d_explore_cta_btn'.tr,
      size: AppButtonSize.sm,
      onPressed: onTap,
    );
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < Breakpoints.mobile) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            text,
            const SizedBox(height: AppSpace.sm),
            Align(alignment: AlignmentDirectional.centerEnd, child: button),
          ]);
        }
        return Row(children: [Expanded(child: text), const SizedBox(width: AppSpace.md), button]);
      }),
    );
  }
}
