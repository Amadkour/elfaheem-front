// Small plain parts shared by P6's sheets (T09 key send, T11 reopen): the radio card with a title and a line, and the
// tinted note. No provider, no call.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode, appSheetIsSide;

/// P6's sheets as the design draws them (T09, T11): a centred dialog on a wide window, a bottom sheet on a phone.
Future<T?> showWsSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showAppSheet<T>(context, builder, mode: appSheetIsSide(context) ? AppSheetMode.dialog : AppSheetMode.bottom);

/// One answer to a sheet's question: the radio, the title (with a small badge), one line, and an optional link under it
/// (a disabled card keeps its link live: «اسحب النموذج أولًا»).
class WsRadioCard extends StatelessWidget {
  const WsRadioCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.line,
    this.badge,
    this.link,
    this.onLink,
    this.enabled = true,
  });

  final String title;
  final String? line, badge, link;
  final bool selected, enabled;
  final VoidCallback onTap;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = selected && enabled;
    return Semantics(
      selected: on,
      enabled: enabled,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: on ? c.kit.well : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: on ? c.primary : c.divider, width: on ? AppBorder.focus : AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: AppIconSize.lg, color: on ? c.primary : (enabled ? c.textMedium : c.divider)),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(title, style: AppType.bodyStrong(context).copyWith(color: enabled ? null : c.textMedium)),
                      if (badge != null) AppStatusBadge(label: badge!, tone: AppTone.gold, dense: true),
                    ]),
                    if ((line ?? '').isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xxs),
                      Text(line!, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    ],
                    if (link != null) AppButton.link(label: link!, onPressed: onLink),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tinted note with its icon (how it is delivered; what the key blocks; a server refusal).
class WsNote extends StatelessWidget {
  const WsNote({super.key, required this.icon, required this.text, required this.tone});
  final IconData icon;
  final String text;
  final KitTone tone;

  @override
  Widget build(BuildContext context) {
    final ink = appInkOn(context, tone.ink, tone.tint);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: AppRadius.controlAll),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.md, color: ink),
        AppSpace.gapSm,
        Expanded(child: Text(text, style: AppType.meta(context).copyWith(color: ink))),
      ]),
    );
  }
}

/// The footer: the main button (and a second one) side by side, or full width under each other on a phone.
class WsSheetButtons extends StatelessWidget {
  const WsSheetButtons({super.key, required this.primary, this.secondary});
  final Widget Function(bool expand) primary;
  final Widget Function(bool expand)? secondary;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.strip) {
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            primary(true),
            if (secondary != null) ...[AppSpace.gapXs, secondary!(true)],
          ]);
        }
        return Row(children: [
          if (secondary != null) ...[secondary!(false), AppSpace.gapSm],
          Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: primary(false))),
        ]);
      });
}
