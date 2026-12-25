// lib/features/teachers/booking/package_booking_status.dart — what my booking of a package carries (D-2957), under the
// package page's state box: the times I chose (or proposed), where the classes are (the exact centre address once the
// teacher accepted me or I hold a seat, else the area and «العنوان يظهر لك بعد قبول المعلم»), the teacher's reason
// when they declined, and that a parent booked it. Plain values; nothing for a package I have not booked.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart' show bkPlaceLabel;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;

/// The statuses the block speaks for.
const Set<String> kBkStatusShown = {'requested', 'approved', 'declined', 'pending_payment', 'offered', 'active'};

/// True when [p] has something to say (a booking in one of [kBkStatusShown]).
bool bkStatusShows(BkPackage p) => kBkStatusShown.contains(p.package.myEnrollment?.status ?? p.mine?.status);

/// The line of a status, for the block's head.
String bkStatusLine(String status) => switch (status) {
      'requested' => 'pkb_st_requested'.tr,
      'approved' => 'pkb_st_approved'.tr,
      'declined' => 'pkb_st_declined'.tr,
      'pending_payment' || 'offered' => 'pkb_st_holding'.tr,
      'active' => 'pkb_st_active'.tr,
      _ => '',
    };

class PackageBookingStatus extends StatelessWidget {
  const PackageBookingStatus({super.key, required this.package});

  final BkPackage package;

  @override
  Widget build(BuildContext context) {
    final p = package;
    final status = p.package.myEnrollment?.status ?? p.mine?.status ?? '';
    if (!kBkStatusShown.contains(status)) return const SizedBox.shrink();
    final c = context.colors;
    final times = [...p.mine?.times ?? const <BkTime>[]]..sort((a, b) => a.order.compareTo(b.order));
    final place = bkPlaceLabel(p);
    final o = p.offer;
    final address = o?.placeAddress;
    final hidden = o?.place == 'center' && address == null;
    final reason = status == 'declined' ? p.mine?.declineReason : null;
    final (IconData icon, Color tone) = switch (status) {
      'requested' => (Icons.hourglass_top_rounded, c.warning),
      'declined' => (Icons.info_outline_rounded, c.textMedium),
      'active' => (Icons.check_circle_rounded, c.success),
      _ => (Icons.check_circle_outline_rounded, c.primary),
    };
    Widget row(IconData i, String label, Widget value) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: AppType.meta(context)),
                value,
              ]),
            ),
          ]),
        );
    final body = AppType.body(context).copyWith(color: c.textDark);
    return AppCard(
      key: ValueKey('pkb.status.$status'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(icon, size: AppIconSize.md, color: tone),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(bkStatusLine(status), style: AppType.bodyStrong(context).copyWith(color: c.textDark))),
        ]),
        if (reason != null)
          row(Icons.chat_bubble_outline_rounded, 'pkb_reason'.tr, UserText(reason, key: const ValueKey('pkb.status.reason'), style: body)),
        if (times.isNotEmpty)
          row(Icons.schedule_rounded, (status == 'requested' ? 'pkb_times_proposed' : 'pkb_times_mine').tr,
              Text([for (final t in times) t.label].join('، '), key: const ValueKey('pkb.status.times'), style: body)),
        if (place != null && status != 'declined')
          row(
            Icons.place_outlined,
            'pkb_sum_place'.tr,
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text([place, if (address != null) address else ?o?.area].join(' · '), key: const ValueKey('pkb.status.place'), style: body),
              if (hidden) Text('pkb_address_after'.tr, key: const ValueKey('pkb.status.hidden'), style: AppType.meta(context)),
            ]),
          ),
        if (p.mine?.byParent ?? false) row(Icons.family_restroom_rounded, 'pkb_by_parent'.tr, const SizedBox.shrink()),
      ]),
    );
  }
}
