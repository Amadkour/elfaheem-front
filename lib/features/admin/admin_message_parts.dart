// lib/features/admin/admin_message_parts.dart
//
// The parts of the admin's message page (AdmPeople 030) and of the notices page (031), plain values in:
//
//   AdmStep           a numbered step title (`.ap-step`)
//   AdmOptionTile     a choice: a coloured glyph, the title, a quiet line (`.ad-opt`)
//   AdmPickedRow      the picked course / person as a field with "Change"
//   AdmPhonePreview   the message as it lands on a phone (`.ap-phone`)
//   AdmReachBox       the green reach box (`.ap-reach`)
//   AdmSentRow        one message sent before (`.ap-hist`)
//   AdmMiniBar        the thin forward-gradient bar with its text at the end (`.ad-mini`)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/kit_palette.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'adm_frame.dart';

class AdmStep extends StatelessWidget {
  const AdmStep(this.n, this.title, {super.key});

  final int n;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      header: true,
      child: Row(children: [
        Container(
          alignment: Alignment.center,
          width: AppSpace.lg + AppSpace.hair,
          height: AppSpace.lg + AppSpace.hair,
          decoration: BoxDecoration(color: c.kit.field.last, shape: BoxShape.circle),
          child: FittedBox(child: Text(appNumber(n), style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
        ),
        AppSpace.gapSm,
        Expanded(child: Text(title, style: AppType.tileTitle(context))),
      ]),
    );
  }
}

class AdmOptionTile extends StatelessWidget {
  const AdmOptionTile({super.key, required this.icon, required this.title, required this.selected, required this.onTap, this.line, this.tone});

  final IconData icon;
  final String title;
  final String? line;
  final bool selected;
  final VoidCallback? onTap;

  /// The glyph's box; null = the plain icon (the ways of delivery).
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = tone, l = line;
    return AdmPickBox(
      selected: selected,
      bar: false,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (t == null)
          Icon(icon, size: AppIconSize.md, color: AppAreaScope.of(context).mark)
        else
          AdmGlyph(icon, t, size: AppSpace.xl + AppSpace.xxs),
        AppSpace.gapXs,
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
        if (l != null) ...[const SizedBox(height: AppSpace.xxs), Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))],
      ]),
    );
  }
}

class AdmPickedRow extends StatelessWidget {
  const AdmPickedRow({super.key, required this.icon, required this.hint, required this.onTap, this.value});

  final IconData icon;
  final String hint;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value;
    return Semantics(
      button: true,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: c.kit.line, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
              child: Row(children: [
                Icon(v == null ? Icons.search_rounded : icon, size: AppIconSize.md, color: c.textMedium),
                AppSpace.gapXs,
                Expanded(
                  child: Text(v ?? hint,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: v == null ? c.textMedium : c.textDark)),
                ),
                if (v != null) ...[
                  AppSpace.gapXs,
                  Text('ad6_msg_change'.tr, style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The message on a phone. [display]: email | notification | dialog | dialog_action; a notification drops from the
/// top of the screen, the others stand over the dimmed page.
class AdmPhonePreview extends StatelessWidget {
  const AdmPhonePreview({super.key, required this.display, required this.title, required this.body, this.button});

  final String display, title, body;
  final String? button;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final narrow = MediaQuery.sizeOf(context).width < AppWidth.strip + AppWidth.chip;
    final b = button;
    final icon = switch (display) {
      'email' => Icons.mail_outline_rounded,
      'notification' => Icons.notifications_none_rounded,
      _ => null,
    };
    final pop = Container(
      padding: const EdgeInsets.all(AppSpace.sm + AppSpace.hair),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppElevation.of(context, 3),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: AppAreaScope.of(context).mark), const SizedBox(width: AppSpace.xs)],
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(body, maxLines: display == 'notification' ? 2 : 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        if (b != null) ...[
          const SizedBox(height: AppSpace.xs),
          Container(
            height: AppSpace.xl,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            decoration: BoxDecoration(gradient: c.kit.hotButton, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero)),
          ),
        ],
      ]),
    );
    return Center(
      child: SizedBox(
        width: narrow ? AppDashSize.courseTile : AppDashSize.courseTile + AppSpace.xxl,
        child: AspectRatio(
          aspectRatio: 9 / 17,
          child: MediaQuery.withNoTextScaling(
            child: Container(
              padding: const EdgeInsets.all(AppSpace.sm - AppSpace.hair),
              decoration: BoxDecoration(
                color: c.kit.field.last,
                borderRadius: BorderRadius.circular(AppSpace.xl + AppSpace.hair),
                boxShadow: AppElevation.of(context, 3),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpace.lg + AppSpace.hair),
                child: Stack(fit: StackFit.expand, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(flex: 26, child: ColoredBox(color: c.kit.field.last)),
                    Expanded(flex: 74, child: ColoredBox(color: c.background)),
                  ]),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('ad6_msg_home'.tr, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                      for (var i = 0; i < 4; i++)
                        Container(
                          margin: const EdgeInsets.only(top: AppSpace.xs),
                          height: AppTouch.min - AppSpace.xxs,
                          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.control)),
                        ),
                    ]),
                  ),
                  ColoredBox(color: c.kit.field.last.withValues(alpha: .35)),
                  Align(
                    alignment: display == 'notification' ? const Alignment(0, -.86) : const Alignment(0, .3),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm), child: pop),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdmReachBox extends StatelessWidget {
  const AdmReachBox({super.key, required this.value, required this.line});

  final String value, line;

  @override
  Widget build(BuildContext context) {
    final ok = context.colors.kit.ok;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm + AppSpace.hair),
      decoration: BoxDecoration(
        color: ok.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: ok.color.withValues(alpha: .35), width: AppBorder.strong),
      ),
      child: Row(children: [
        Icon(Icons.groups_outlined, size: AppIconSize.lg, color: ok.ink),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: AppType.section(context).copyWith(color: ok.ink)),
            Text(line, style: AppType.meta(context).copyWith(color: ok.ink)),
          ]),
        ),
      ]),
    );
  }
}

class AdmSentRow extends StatelessWidget {
  const AdmSentRow({super.key, required this.icon, required this.tone, required this.title, required this.line, required this.count, required this.when, this.last = false});

  final IconData icon;
  final KitTone tone;
  final String title, line, count, when;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: context.colors.divider, width: AppBorder.hairline)),
        ),
        child: Row(children: [
          AdmGlyph(icon, tone, size: AppSpace.xl + AppSpace.xs),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
              Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          AppSpace.gapSm,
          Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Text(count, style: AppType.bodyStrong(context)),
            Text(when, style: AppType.meta(context)),
          ]),
        ]),
      );
}

class AdmMiniBar extends StatelessWidget {
  const AdmMiniBar({super.key, required this.value, required this.text});

  /// 0..1
  final double value;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return LayoutBuilder(
      builder: (context, box) => Row(children: [
      Expanded(
        child: Container(
          height: AppSpace.xs - AppSpace.hair,
          alignment: AlignmentDirectional.centerStart,
          decoration: BoxDecoration(color: c.kit.line.withValues(alpha: .6), borderRadius: radius),
          child: FractionallySizedBox(
            widthFactor: value.clamp(0, 1).toDouble(),
            heightFactor: 1,
            child: DecoratedBox(decoration: BoxDecoration(gradient: c.kit.hotButton, borderRadius: radius)),
          ),
        ),
      ),
      AppSpace.gapXs,
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: box.maxWidth * .8),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ),
    ]),
    );
  }
}
