// lib/features/analytics/student/analytics_editorial.dart
//
// Small pieces of the student's Analysis pages: a course's mark, one quiet fact, a shortcut of a course card.
// Plain values only, so the layout harness can pump them on their own.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitTone;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;

/// A course's mark: its cover when it has one, else the area's tinted icon tile.
class AnalyticsCourseMark extends StatelessWidget {
  const AnalyticsCourseMark({super.key, required this.courseId, this.imageUrl, this.size = AppTouch.min});

  final int courseId;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tile = AppIconBox(icon: Icons.menu_book_rounded, size: size);
    final url = imageUrl;
    if (url == null || url.isEmpty) return tile;
    return ClipRRect(
      borderRadius: AppRadius.controlAll,
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => tile),
    );
  }
}

/// One quiet fact under a title: a small icon and its words.
class AnalyticsFact extends StatelessWidget {
  const AnalyticsFact({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.xs, color: context.colors.textLight),
        const SizedBox(width: AppSpace.xxs),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
      ]);
}

/// A shortcut of a course card (attendance, exams, marks, banks): a quiet well with a tinted icon, the name in ink
/// and an optional count. 48 px high, presses in.
class AnalyticsShortcut extends StatelessWidget {
  const AnalyticsShortcut({super.key, required this.icon, required this.label, required this.color, this.onTap, this.badge});

  final IconData icon;
  final String label;

  /// The icon's tone (never the label's: the label stays in ink).
  final Color color;
  final VoidCallback? onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = badge ?? 0;
    return AppPressScale(
      enabled: onTap != null,
      child: Material(
        color: c.inputBg,
        borderRadius: AppRadius.controlAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, AppSpace.xxs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: AppIconSize.sm, color: appInkOn(context, color, c.inputBg)),
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark)),
                ),
                if (n > 0) ...[
                  const SizedBox(width: AppSpace.xs),
                  AppCountBadge(count: n, tone: AppTone.neutral),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "3 saved for review": a tile in [tone]'s tint with its icon box, the count and the words.
class AnalyticsFlagTile extends StatelessWidget {
  const AnalyticsFlagTile({super.key, required this.icon, required this.tone, required this.value, required this.label, this.onTap});

  final IconData icon;
  final KitTone tone;
  final int value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.tile);
    return Material(
      color: tone.tint,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: tone.ink, size: AppIconSize.lg),
            const SizedBox(height: AppSpace.xs),
            Text(appNumber(value), style: AppType.figure(context).copyWith(color: tone.ink)),
            Text(label, style: AppType.label(context).copyWith(color: tone.ink)),
          ]),
        ),
      ),
    );
  }
}
