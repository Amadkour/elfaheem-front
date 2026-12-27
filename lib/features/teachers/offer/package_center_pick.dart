// lib/features/teachers/offer/package_center_pick.dart — which centre a package is given at (plan W32, B10, B15).
//
//   PackageCenters      what the page knows: my centres, their busy times, and the calls the block makes
//   PackageCenterPick   chips of my centres (a pending one says so) · «عنوان آخر» (today's typed address, [other]) ·
//                       «مركز جديد»; under them the chosen centre's name, address and hours on a card, which the one who
//                       may edit it opens from there
//   centerHoursLines    the week's hours in words, the days that share a time on one line
//   centerTimeProblem   «the centre is closed / in use then» for one time, null = free
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaLabeled;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show kPackageLockedOpacity;

/// My centres as the form needs them. The form without one of these asks for the typed address, as before the centres.
class PackageCenters {
  const PackageCenters({
    this.items = const [],
    this.loading = false,
    this.error,
    this.availability = const {},
    this.onNeed,
    this.onCreate,
    this.onEdit,
    this.onRetry,
  });

  final List<TeachCenter> items;
  final bool loading;
  final String? error;

  /// Centre id → its hours and when other teachers fill it; not read yet = the centre's own hours only.
  final Map<int, CenterAvailability> availability;

  /// A centre was chosen: read its availability.
  final ValueChanged<int>? onNeed;

  /// Opens the centre form; null = cancelled. The page adds or replaces the centre in [items].
  final Future<TeachCenter?> Function()? onCreate;
  final Future<TeachCenter?> Function(TeachCenter center)? onEdit;
  final VoidCallback? onRetry;

  /// The ones a package may name (never one the admins turned down).
  List<TeachCenter> get usable => [for (final c in items) if (c.approved || c.pending) c];

  TeachCenter? byId(int? id) => id == null ? null : items.where((c) => c.id == id).firstOrNull;

  /// The centre a new package starts at: my main one, else the first approved. Never a pending one: a package there
  /// cannot open yet, so the teacher chooses it himself.
  TeachCenter? get preferred {
    final ok = [for (final c in items) if (c.approved) c];
    return ok.where((c) => c.isDefault).firstOrNull ?? ok.firstOrNull;
  }

  CenterAvailability? availabilityOf(int? id) {
    if (id == null) return null;
    if (availability[id] case final a?) return a;
    final hours = byId(id)?.hours ?? const [];
    return hours.isEmpty ? null : CenterAvailability(hours: hours);
  }
}

/// Why [start] ("HH:MM") on [day] cannot be given at the centre, in words; null = it can.
String? centerTimeProblem(CenterAvailability? a, int day, String start, int minutes) => switch (a?.problem(day, start, minutes)) {
      'closed' => 'ctr_time_closed'.tr,
      'busy' => 'ctr_time_busy'.tr,
      _ => null,
    };

/// «السبت – الخميس: 4:00 – 10:00 م», one line per time, the days that follow one another joined.
List<String> centerHoursLines(List<CenterHours> hours) {
  final byTime = <(String, String), Set<int>>{};
  for (final h in hours) {
    (byTime[(h.open, h.close)] ??= {}).add(h.day);
  }
  return [for (final MapEntry(key: (open, close), value: days) in byTime.entries) '${_daysText(days)}: ${AppTime.clockRange(open, close)}'];
}

String _daysText(Set<int> days) {
  // the runs around the week, from Saturday
  final runs = <List<int>>[];
  for (var i = 0; i < 7; i++) {
    final d = (5 + i) % 7;
    if (!days.contains(d)) continue;
    if (runs.isNotEmpty && (runs.last.last + 1) % 7 == d) {
      runs.last.add(d);
    } else {
      runs.add([d]);
    }
  }
  return [
    for (final r in runs)
      if (r.length > 2) '${recurrenceDayName(r.first)} – ${recurrenceDayName(r.last)}' else r.map(recurrenceDayName).join(AppConfig.lang == 'ar' ? '، ' : ', '),
  ].join(AppConfig.lang == 'ar' ? '، ' : ', ');
}

class PackageCenterPick extends StatelessWidget {
  const PackageCenterPick({
    super.key,
    required this.centers,
    required this.value,
    required this.onPick,
    required this.other,
    this.onCreate,
    this.onEdit,
    this.locked = false,
    this.error,
  });

  final PackageCenters centers;

  /// The chosen centre (may be one no longer in my list); null = «عنوان آخر».
  final TeachCenter? value;

  /// null = «عنوان آخر».
  final ValueChanged<TeachCenter?> onPick;

  /// The typed address, drawn while no centre is chosen.
  final Widget other;
  final VoidCallback? onCreate;
  final ValueChanged<TeachCenter>? onEdit;

  /// Students booked: the place no longer changes.
  final bool locked;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value;
    if (centers.loading) return const AppListSkeleton(key: ValueKey('package.center.loading'), items: 1, withAvatar: false);
    final list = [...centers.usable, if (v != null && !centers.usable.any((x) => x.id == v.id)) v];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      TeaLabeled(
        'ctr_choose'.tr,
        Opacity(
          opacity: locked ? kPackageLockedOpacity : 1,
          child: IgnorePointer(
            ignoring: locked,
            child: Wrap(spacing: AppSpace.xs, children: [
              for (final x in list)
                AppChip(
                  key: ValueKey('package.center.${x.id}'),
                  icon: x.pending ? Icons.hourglass_top_rounded : Icons.storefront_outlined,
                  label: x.pending ? '${x.name} · ${'ctr_pending'.tr}' : x.name,
                  selected: v?.id == x.id,
                  onTap: () => onPick(x),
                ),
              AppChip(
                key: const ValueKey('package.center.other'),
                icon: Icons.edit_location_alt_outlined,
                label: 'ctr_other_address'.tr,
                selected: v == null,
                onTap: () => onPick(null),
              ),
              if (onCreate != null)
                AppChip(key: const ValueKey('package.center.new'), icon: Icons.add_rounded, label: 'ctr_new'.tr, onTap: onCreate),
            ]),
          ),
        ),
        required: true,
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text(error!, key: const ValueKey('package.error.center'), style: AppType.meta(context).copyWith(color: c.danger)),
        ),
      if (centers.error != null) ...[
        const SizedBox(height: AppSpace.xs),
        AppErrorState(key: const ValueKey('package.center.error'), compact: true, message: centers.error, onRetry: centers.onRetry),
      ],
      const SizedBox(height: AppSpace.sm),
      if (v == null) other else _CenterCard(center: v, onEdit: v.canEdit && onEdit != null ? () => onEdit!(v) : null),
    ]);
  }
}

class _CenterCard extends StatelessWidget {
  const _CenterCard({required this.center, this.onEdit});

  final TeachCenter center;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hours = centerHoursLines(center.hours);
    final address = [center.address, center.area].whereType<String>().join(AppConfig.lang == 'ar' ? '، ' : ', ');
    Widget line(IconData? icon, String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon == null) const SizedBox(width: AppIconSize.md) else Icon(icon, size: AppIconSize.md, color: c.textMedium),
            AppSpace.gapXs,
            Expanded(child: Text(text, style: AppType.body(context).copyWith(color: c.textDark))),
          ]),
        );
    return Container(
      key: ValueKey('package.center.card.${center.id}'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile), border: Border.all(color: c.kit.line, width: AppBorder.hairline)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const AppIconBox(icon: Icons.storefront_outlined),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(center.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
              if (center.pending)
                Text('ctr_pending'.tr, style: AppType.meta(context).copyWith(color: c.warning, fontWeight: FontWeight.w600))
              else if (center.isDefault)
                Text('ctr_default'.tr, style: AppType.meta(context)),
            ]),
          ),
        ]),
        if (address.isNotEmpty) line(Icons.place_outlined, address),
        for (final (i, h) in hours.indexed) line(i == 0 ? Icons.schedule_rounded : null, h),
        const SizedBox(height: AppSpace.xs),
        Text((center.pending ? 'ctr_pending_note' : 'pko_address_private').tr, style: AppType.meta(context)),
        if (onEdit != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(key: const ValueKey('package.center.edit'), label: 'ctr_edit'.tr, icon: Icons.edit_outlined, onPressed: onEdit),
          ),
      ]),
    );
  }
}
