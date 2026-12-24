// lib/design/gov/gov_blocks.dart — the gov-org building blocks of MASTER_SPEC Part C mapped onto the kit (D-2511).
//
//   GovChipCategory / GovStatusChip   UX-R20: six categories, icon + text, never colour alone; «متأخر» marker
//   GovTile                           UX-R16: icon · title (≤ 2 lines) · one-line description · ≤ 1 number · chip;
//                                     the whole tile is one link and holds no buttons
//   GovTileGrid                       tiles of one band share width and height: 4 per row from 1100 px, 3 from
//                                     800, 2 from 520, else 1
//   GovBand                           a titled band naming its supervisor, its tiles or its empty line
//
// Plain values only: no provider, no API, so the layout harness renders every block as it is.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import '../app_kit.dart';

/// UX-R20's only categories. "With another body" is violet in the spec; the product has no purple, so it takes the
/// brand tone (D-2511). Every module maps its own statuses onto these six; an unmapped status is [inactive].
enum GovChipCategory { inactive, withUnit, waitingApplicant, withOther, positive, negative }

extension GovChipStyle on GovChipCategory {
  AppTone get tone => switch (this) {
        GovChipCategory.inactive => AppTone.neutral,
        GovChipCategory.withUnit => AppTone.info,
        GovChipCategory.waitingApplicant => AppTone.warning,
        GovChipCategory.withOther => AppTone.brand,
        GovChipCategory.positive => AppTone.success,
        GovChipCategory.negative => AppTone.danger,
      };

  IconData get icon => switch (this) {
        GovChipCategory.inactive => Icons.remove_circle_outline_rounded,
        GovChipCategory.withUnit => Icons.inbox_rounded,
        GovChipCategory.waitingApplicant => Icons.hourglass_top_rounded,
        GovChipCategory.withOther => Icons.forward_to_inbox_rounded,
        GovChipCategory.positive => Icons.check_circle_rounded,
        GovChipCategory.negative => Icons.cancel_rounded,
      };
}

/// A status chip: the module's [label] in its category's tone and icon; [overdueLabel] adds the red marker.
class GovStatusChip extends StatelessWidget {
  const GovStatusChip({super.key, required this.label, required this.category, this.overdueLabel});

  final String label;
  final GovChipCategory category;
  final String? overdueLabel;

  @override
  Widget build(BuildContext context) {
    final chip = AppStatusBadge(label: label, tone: category.tone, icon: category.icon, dense: true);
    if (overdueLabel == null) return chip;
    return Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
      chip,
      AppStatusBadge(label: overdueLabel!, tone: AppTone.danger, icon: Icons.schedule_rounded, dense: true),
    ]);
  }
}

/// UX-R16 tile. [chip] is a [GovStatusChip] or an [AppStatusBadge]; [number] shows with its [numberLabel].
class GovTile extends StatelessWidget {
  const GovTile({super.key, required this.icon, required this.title, this.description, this.number, this.numberLabel, this.chip, this.onTap, this.compact = false});

  final IconData icon;
  final String title;
  final String? description;
  final int? number;
  final String? numberLabel;
  final Widget? chip;
  final VoidCallback? onTap;

  /// A short count card: the icon and the number on one line, the title under them.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (compact) {
      return Semantics(
        button: onTap != null,
        label: title,
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Icon(icon, size: AppIconSize.md, color: c.primary),
              const Spacer(),
              Text('${number ?? ''}', style: AppType.section(context)),
            ]),
            const SizedBox(height: AppSpace.xs),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
            if (description != null && description!.isNotEmpty)
              Text(description!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
      );
    }
    return Semantics(
      button: onTap != null,
      label: title,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(icon, size: AppIconSize.lg, color: c.primary),
            const Spacer(),
            if (chip != null) Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: chip!)),
          ]),
          const SizedBox(height: AppSpace.sm),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
          if (description != null && description!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(description!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textMedium)),
          ],
          if (number != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '$number', style: AppType.section(context)),
                if (numberLabel != null) TextSpan(text: '  $numberLabel', style: AppType.label(context).copyWith(color: c.textMedium)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ]),
      ),
    );
  }
}

/// The columns UX-R16 gives a content area [width] wide.
int govTileColumns(double width) => width >= 1100 ? 4 : width >= 800 ? 3 : width >= 520 ? 2 : 1;

/// Tiles in rows of equal width and height.
class GovTileGrid extends StatelessWidget {
  const GovTileGrid({super.key, required this.children, this.compact = false});

  final List<Widget> children;

  /// Compact count cards go two to a row from a 360 px phone (a narrower one keeps a single column).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = compact && box.maxWidth >= 320 ? math.max(2, govTileColumns(box.maxWidth)) : govTileColumns(box.maxWidth);
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        final cells = <Widget>[];
        for (var k = 0; k < cols; k++) {
          if (k > 0) cells.add(const SizedBox(width: AppSpace.sm));
          cells.add(Expanded(child: i + k < children.length ? children[i + k] : const SizedBox.shrink()));
        }
        if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpace.sm));
        rows.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells)));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    });
  }
}

/// A band of the organization hub: its [title], the [supervisor] line, then the tiles or [emptyText].
class GovBand extends StatelessWidget {
  const GovBand({super.key, required this.title, this.supervisor, required this.tiles, required this.emptyText});

  final String title;
  final String? supervisor;
  final List<Widget> tiles;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(title, style: AppType.section(context))),
        if (supervisor != null && supervisor!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(supervisor!, style: AppType.label(context).copyWith(color: c.textMedium)),
        ],
        const SizedBox(height: AppSpace.sm),
        if (tiles.isEmpty)
          Text(emptyText, style: AppType.body(context).copyWith(color: c.textMedium))
        else
          GovTileGrid(children: tiles),
      ]),
    );
  }
}
