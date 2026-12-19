// Small shared pieces of the live board and the proctor report (exams redesign P4): a person's initial on a soft kit
// tint, the tinted pill with an icon, the calm note strip, and the side card's rows. Plain values only.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// From this width the live pages have a side column, this wide.
const double kWsTwoColumns = 900;
const double kWsSideWidth = AppWidth.control - AppSpace.xl;

/// The first letter on one of the kit's soft tints, picked from the name.
class WsInitial extends StatelessWidget {
  const WsInitial(this.name, {super.key, this.size = AppTouch.min - AppSpace.sm});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final tones = [kit.warmTone, kit.primaryTone, kit.accent(AppAccent.mint), kit.accent(AppAccent.sun), kit.accent(AppAccent.sky), kit.live];
    final text = name.trim();
    final seed = text.runes.fold<int>(0, (a, r) => (a * 31 + r) & 0x7fffffff);
    final tone = tones[seed % tones.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.tint, shape: BoxShape.circle),
        child: MediaQuery.withNoTextScaling(
          child: Text(text.isEmpty ? '' : text.characters.first,
              style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, tone.ink, tone.tint))),
        ),
      ),
    );
  }
}

class WsPill extends StatelessWidget {
  const WsPill(this.label, {super.key, required this.tone, this.icon, this.outlined = false});
  final String label;
  final KitTone tone;
  final IconData? icon;

  /// A hairline around it: a fact, not a state.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: outlined ? Border.all(color: context.colors.divider, width: AppBorder.hairline) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// A tinted strip: an icon, the sentence ([strong] leads it), an optional action at the end.
class WsNote extends StatelessWidget {
  const WsNote(this.text, {super.key, required this.tone, required this.icon, this.strong, this.action});
  final String text;
  final String? strong;
  final KitTone tone;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ink = appInkOn(context, tone.ink, tone.tint);
    final style = AppType.body(context).copyWith(color: ink);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: LayoutBuilder(builder: (context, box) {
        final body = Text.rich(
            TextSpan(children: [
              if (strong != null) TextSpan(text: '$strong ', style: style.copyWith(fontWeight: FontWeight.w700)),
              TextSpan(text: text),
            ]),
            style: style);
        // little room or large text: the button goes under the words
        final stack = action != null && box.maxWidth < MediaQuery.textScalerOf(context).scale(AppWidth.chip * 2);
        return Row(crossAxisAlignment: action == null || stack ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          Icon(icon, size: AppIconSize.md, color: ink),
          AppSpace.gapSm,
          Expanded(
            child: stack
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [body, AppSpace.gapXs, action!])
                : body,
          ),
          if (action != null && !stack) ...[AppSpace.gapSm, action!],
        ]);
      }),
    );
  }
}

/// A side card's row: an optional icon box, the label, and the value or action word at the end.
class WsSideRow extends StatelessWidget {
  const WsSideRow({super.key, this.icon, required this.label, required this.value, this.onTap, this.trailing});
  final IconData? icon;
  final String label, value;
  final VoidCallback? onTap;

  /// Drawn instead of [value] (a dropdown).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: LayoutBuilder(builder: (context, box) => Row(children: [
          if (icon != null) ...[AppIconBox(icon: icon!, tone: c.kit.primaryTone, size: AppTouch.min - AppSpace.sm), AppSpace.gapSm],
          Expanded(child: Text(label, style: AppType.body(context).copyWith(color: c.textMedium))),
          AppSpace.gapSm,
          // its own width, so it ends at the card's edge; never more than half of the row
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
            child: trailing ??
                Text(value,
                    textAlign: TextAlign.end,
                    style: AppType.bodyStrong(context).copyWith(color: onTap == null ? c.textDark : appInkOn(context, c.primary, c.cardBg))),
          ),
        ])),
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, borderRadius: AppRadius.chipAll, child: row);
  }
}

/// Rows with a hairline between them.
class WsRuled extends StatelessWidget {
  const WsRuled({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
        children[i],
      ],
    ]);
  }
}
