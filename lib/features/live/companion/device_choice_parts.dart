// lib/features/live/companion/device_choice_parts.dart — the card shown when this device has no camera or microphone
// (plan §3.1, §3.4), plain values only so the layout harness pumps it without a Room.
//
//   B "use my phone as the camera / microphone" is the recommended way (one scan, the screen stays), A "open it on my
//   phone" moves the whole thing. A choice whose callback is null is hidden (its switch is off, or the exam allows
//   no phone).
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/companion/companion_words.dart';

class MissingDeviceChoiceCard extends StatelessWidget {
  const MissingDeviceChoiceCard({
    super.key,
    required this.cameraMissing,
    required this.micMissing,
    this.onUsePhone,
    this.onOpenOnPhone,
    this.exam = true,
    this.recommendUsePhone = true,
  });

  final bool cameraMissing;
  final bool micMissing;

  /// Choice B; null hides it.
  final VoidCallback? onUsePhone;

  /// Choice A; null hides it.
  final VoidCallback? onOpenOnPhone;

  /// The words say "exam" or "session".
  final bool exam;
  final bool recommendUsePhone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final both = onUsePhone != null && onOpenOnPhone != null;
    return Container(
      key: const ValueKey('companion.choice_card'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: AppRadius.cardAll, border: Border.all(color: c.divider)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.phonelink_ring_rounded, size: AppIconSize.lg, color: c.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(missingDeviceTitle(cameraMissing, micMissing), style: AppType.section(context))),
        ]),
        if (both) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(missingDeviceLead(), style: AppType.meta(context)),
        ],
        const SizedBox(height: AppSpace.sm),
        if (onUsePhone != null)
          _ChoiceTile(
            tileKey: const ValueKey('companion.choice.use_phone'),
            icon: Icons.videocam_rounded,
            title: choiceUsePhoneTitle(cameraMissing, micMissing),
            line: choiceUsePhoneLine(),
            badge: recommendUsePhone && both ? choiceRecommended() : null,
            highlighted: recommendUsePhone,
            onTap: onUsePhone!,
          ),
        if (both) const SizedBox(height: AppSpace.xs),
        if (onOpenOnPhone != null)
          _ChoiceTile(
            tileKey: const ValueKey('companion.choice.open_on_phone'),
            icon: Icons.smartphone_rounded,
            title: choiceOpenOnPhoneTitle(exam),
            line: choiceOpenOnPhoneLine(),
            highlighted: !recommendUsePhone && both,
            onTap: onOpenOnPhone!,
          ),
      ]),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.line,
    required this.onTap,
    this.badge,
    this.highlighted = false,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String line;
  final String? badge;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$title. $line',
      excludeSemantics: true,
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        borderRadius: AppRadius.cardAll,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            borderRadius: AppRadius.cardAll,
            color: highlighted ? c.primaryTint : null,
            border: Border.all(color: highlighted ? c.primary : c.divider),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.lg, color: highlighted ? c.primary : c.textMedium),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (badge != null) ...[
                  Text(badge!, style: AppType.overline(context).copyWith(color: c.primary)),
                  const SizedBox(height: AppSpace.hair),
                ],
                Text(title, style: AppType.bodyStrong(context)),
                const SizedBox(height: AppSpace.hair),
                Text(line, style: AppType.meta(context)),
              ]),
            ),
            // The arrow mirrors by itself.
            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium),
          ]),
        ),
      ),
    );
  }
}
