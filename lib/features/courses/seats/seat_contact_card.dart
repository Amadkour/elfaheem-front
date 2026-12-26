// lib/features/courses/seats/seat_contact_card.dart — what the course's teacher reads about a HOME VISIT student: name,
// phone (call + copy), address (copy + open in maps), landmark and notes. Plain values ([SeatContact]); the seat inbox
// draws it under a home-visit request and the Students tab's student panel can reuse it. The server sends the details
// to the course's teacher only; nothing here is logged.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/core/share/external_link.dart';

/// The maps search for an address (the area first, so a bare street name finds the right town).
Uri seatMapsUri(SeatContact c) {
  final q = [c.address, ?c.areaName].join(' ');
  return Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': q});
}

class SeatContactCard extends StatelessWidget {
  const SeatContactCard({super.key, required this.contact, this.onCall, this.onMaps, this.title});

  final SeatContact contact;

  /// The card's heading; null = «home visit details».
  final String? title;

  /// Tests pass their own; the default dials / opens maps.
  final VoidCallback? onCall, onMaps;

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    showAppNotice('r2_seat_copied'.tr);
  }

  Future<void> _call() async {
    await openExternalLink(Uri(scheme: 'tel', path: contact.phone.replaceAll(RegExp(r'[^0-9+]'), '')).toString(),
        allowTel: true, failText: 'r2_seat_cant_open'.tr);
  }

  Future<void> _maps() async {
    await openExternalLink(seatMapsUri(contact).toString(), failText: 'r2_seat_cant_open'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = contact.areaName;
    final place = [?area, contact.address].where((x) => x.trim().isNotEmpty).join(' · ');
    return Container(
      key: const ValueKey('seat_contact.card'),
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          // the house is the home visit's; a student's plain details wear a person card
          Icon(title == null ? Icons.home_outlined : Icons.contact_phone_outlined, size: AppIconSize.md, color: c.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text((title ?? 'r2_seat_contact_card_title'.tr), style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        ]),
        if (contact.name.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          _Line(icon: Icons.person_outline_rounded, label: 'r2_seat_contact_name'.tr, value: contact.name),
        ],
        if (contact.phone.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          _Line(icon: Icons.phone_outlined, label: 'r2_seat_contact_phone'.tr, value: contact.phone, ltr: true, actions: [
            _Act(key: const ValueKey('seat_contact.call'), icon: Icons.call_rounded, tip: 'r2_seat_call'.tr, onTap: onCall ?? _call),
            _Act(key: const ValueKey('seat_contact.copy_phone'), icon: Icons.copy_rounded, tip: 'r2_seat_copy'.tr, onTap: () => _copy(contact.phone)),
          ]),
        ],
        if (place.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          _Line(icon: Icons.place_outlined, label: 'r2_seat_contact_address'.tr, value: place, actions: [
            _Act(key: const ValueKey('seat_contact.maps'), icon: Icons.map_outlined, tip: 'r2_seat_open_maps'.tr, onTap: onMaps ?? _maps),
            _Act(key: const ValueKey('seat_contact.copy_address'), icon: Icons.copy_rounded, tip: 'r2_seat_copy'.tr, onTap: () => _copy(contact.address)),
          ]),
        ],
        if (contact.landmark != null) ...[
          const SizedBox(height: AppSpace.sm),
          _Line(icon: Icons.flag_outlined, label: 'r2_seat_contact_landmark'.tr, value: contact.landmark!),
        ],
        if (contact.notes != null) ...[
          const SizedBox(height: AppSpace.sm),
          _Line(icon: Icons.notes_rounded, label: 'r2_seat_contact_notes'.tr, value: contact.notes!),
        ],
      ]),
    );
  }
}

class _Act extends StatelessWidget {
  const _Act({super.key, required this.icon, required this.tip, required this.onTap});

  final IconData icon;
  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tip,
        constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
        onPressed: onTap,
        icon: Icon(icon, size: AppIconSize.md, color: context.colors.primary),
      );
}

/// A labelled value with its actions at the end; the value wraps.
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value, this.actions = const [], this.ltr = false});

  final IconData icon;
  final String label, value;
  final List<Widget> actions;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Icon(icon, size: AppIconSize.md, color: c.textMedium),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: AppType.meta(context)),
          // a phone number stays whole on one line (it shrinks on a 320 px phone) and reads left to right
          if (ltr)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text('\u200E$value', textDirection: TextDirection.ltr, maxLines: 1, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            )
          else
            Text(value, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
        ]),
      ),
      ...actions,
    ]);
  }
}
