// lib/features/teachers/package_address_box.dart — "My address" on a home visit package the student holds (D-2480):
// the address they gave with the booking and a button to change it, or, for a seat booked before the address was asked,
// the line that asks for it. Plain values; the page opens the form (`showSeatContactForm`) and saves.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact;

class PackageAddressBox extends StatelessWidget {
  const PackageAddressBox({super.key, required this.contact, required this.onEdit, this.busy = false});

  /// null = no address yet.
  final SeatContact? contact;
  final VoidCallback onEdit;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final has = contact != null;
    final place = has ? [?contact!.areaName, contact!.address].where((e) => e.trim().isNotEmpty).join(' · ') : '';
    return Container(
      key: const ValueKey('package.address'),
      padding: AppSpace.card,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.home_outlined, size: AppIconSize.md, color: c.primary),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('ip_my_address'.tr, style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(has ? place : 'ip_add_address'.tr,
            key: const ValueKey('package.address.text'), style: has ? AppType.body(context).copyWith(color: c.textDark) : AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          // the action in the button's own words: add it while it is missing, change it afterwards
          child: (has ? AppButton.ghost : AppButton.secondary)(
            key: const ValueKey('package.address.edit'),
            label: (has ? 'tp28_address_change' : 'tp28_address_add').tr,
            icon: has ? Icons.edit_outlined : Icons.add_location_alt_outlined,
            size: AppButtonSize.sm,
            onPressed: busy ? null : onEdit,
          ),
        ),
      ]),
    );
  }
}
