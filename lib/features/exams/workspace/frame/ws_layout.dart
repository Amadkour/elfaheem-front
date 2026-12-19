// The workspace pages' shared layout pieces (exams redesign P3). Plain values only.
//
//   WsTwoPane(main:, side:)        the tab's content beside its side card on a wide page; the side goes under it on a phone
//   WsSideCard(title:, rows:, …)   a titled card of fact rows
//   WsFact(label:, value:, …)      one fact: label at the start, value at the end; a tone glyph (the checklist), a lock
//                                  with its reason, or a pencil when a tap edits it
//   WsNote(text:, …)               a one-line coloured note (warning / info) with an optional action word
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show teaDigits;

/// From this width the side card stands beside the tab's content.
const double kWsSideFrom = 900;

class WsTwoPane extends StatelessWidget {
  const WsTwoPane({super.key, required this.main, this.side});
  final Widget main;
  final Widget? side;

  static const double _side = AppWidth.control - AppSpace.lg;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (side == null) return main;
        if (box.maxWidth < kWsSideFrom) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [main, AppSpace.gapMd, side!]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: main),
          AppSpace.gapLg,
          SizedBox(width: _side, child: side),
        ]);
      });
}

class WsSideCard extends StatelessWidget {
  const WsSideCard({super.key, required this.title, required this.rows, this.footer});
  final String title;
  final List<Widget> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: AppType.section(context)),
          AppSpace.gapXs,
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const WsHairline(),
            r,
          ],
          if (footer != null) ...[AppSpace.gapSm, footer!],
        ]),
      );
}

class WsHairline extends StatelessWidget {
  const WsHairline({super.key});
  @override
  Widget build(BuildContext context) => Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider);
}

class WsFact extends StatelessWidget {
  const WsFact({super.key, required this.label, required this.value, this.icon, this.tone, this.warn = false, this.lockReason, this.onEdit, this.dropdown = false});
  final String label, value;

  /// The checklist's glyph in its tint.
  final IconData? icon;
  final KitTone? tone;

  /// The value needs a look (sun ink).
  final bool warn;

  /// The server would refuse a change: a lock, and the reason under the row.
  final String? lockReason;
  final VoidCallback? onEdit;

  /// The value opens a list (a chevron) instead of an editor (a pencil).
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    final locked = lockReason != null;
    final edits = onEdit != null && !locked;
    final ink = warn ? appInkOn(context, sun.ink, c.cardBg) : (locked ? c.textMedium : (edits ? appInkOn(context, c.primary, c.cardBg) : c.textDark));
    final row = Row(children: [
      if (icon != null) ...[
        Container(
          width: AppSpace.xl,
          height: AppSpace.xl,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: tone?.tint ?? c.kit.track, borderRadius: AppRadius.chipAll),
          child: Icon(icon, size: AppIconSize.sm, color: appInkOn(context, tone?.ink ?? c.textMedium, tone?.tint ?? c.kit.track)),
        ),
        AppSpace.gapSm,
      ],
      Expanded(
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(child: Text(label, style: AppType.body(context).copyWith(color: c.textMedium))),
          AppSpace.gapXs,
          Flexible(
            child: Text(teaDigits(value), textAlign: TextAlign.end, style: AppType.body(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
      if (locked || edits) ...[
        AppSpace.gapXs,
        Icon(locked ? Icons.lock_outline_rounded : (dropdown ? Icons.expand_more_rounded : Icons.edit_outlined), size: AppIconSize.sm, color: ink),
      ],
    ]);
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          row,
          if ((lockReason ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(lockReason!, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ),
        ]),
      ),
    );
    if (!edits) return body;
    return Semantics(
      button: true,
      child: InkWell(onTap: onEdit, borderRadius: AppRadius.chipAll, child: body),
    );
  }
}

class WsNote extends StatelessWidget {
  const WsNote({super.key, required this.text, this.icon = Icons.warning_amber_rounded, this.tone, this.action, this.onAction});
  final String text;
  final IconData icon;

  /// Default: sun (a warning).
  final KitTone? tone;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tn = tone ?? c.kit.accent(AppAccent.sun);
    final ink = appInkOn(context, tn.ink, tn.tint);
    return Container(
      padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs, top: AppSpace.xxs, bottom: AppSpace.xxs),
      decoration: BoxDecoration(color: tn.tint, borderRadius: AppRadius.controlAll),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
        child: Row(children: [
          Icon(icon, size: AppIconSize.sm, color: ink),
          AppSpace.gapXs,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
              child: Text(teaDigits(text), style: AppType.meta(context).copyWith(color: ink)),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: ink, minimumSize: const Size(AppTouch.min, AppTouch.min)),
              child: Text(action!, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
    );
  }
}
