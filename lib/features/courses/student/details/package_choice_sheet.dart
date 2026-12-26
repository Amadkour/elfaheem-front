// lib/features/courses/student/details/package_choice_sheet.dart — «اختر باقة» on the subject page (D-3105): the tap
// always opens something. One open package: its own page with the booking started; several: the sheet «اختر باقتك»,
// one row per package (type, place, times, seats, price) and one tap opens that package; the list still loading,
// failed or nothing open: the course's packages page. Packages open through `openCoursePackage`, the section's own way.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/teachers/booking/package_booking_sheet.dart' show bkPlaceText, bkTimesSummary, bkTypeLabel;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart' show packageModeLabel;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText, packageScheduleText;
import 'package:flutter_education_app/config/app_config.dart';

/// What «اختر باقة» opens.
enum PackageChoiceKind { one, sheet, packagesPage }

/// The decision (pure): [packages] null = not loaded yet or failed.
({PackageChoiceKind kind, List<TeacherPackage> packages}) choosePackageTarget(BkCoursePackages? packages) {
  if (packages == null) return (kind: PackageChoiceKind.packagesPage, packages: const <TeacherPackage>[]);
  final open = bkOpenPackages(packages);
  if (open.isEmpty) return (kind: PackageChoiceKind.packagesPage, packages: open);
  return (kind: open.length == 1 ? PackageChoiceKind.one : PackageChoiceKind.sheet, packages: open);
}

/// One row of the sheet, plain values.
class PackageChoiceRow {
  const PackageChoiceRow({required this.id, required this.title, required this.price, this.chips = const [], this.times, this.seats});

  /// The package's row from what the course page loaded.
  factory PackageChoiceRow.of(TeacherPackage p, BkPackage bk) {
    final place = bkPlaceText(bk) ?? (p.mode != null ? packageModeLabel(p.mode!) : null);
    final left = p.seatsLeft;
    // a package I already asked for says so on its row (the same words as its card on the page)
    final req = packageRequestState(p);
    final mine = req == PackageRequestState.waiting
        ? 'pkr_waiting_badge'.tr
        : req == PackageRequestState.approved
            ? 'pkr_status_approved'.tr
            : null;
    return PackageChoiceRow(
      id: p.id,
      title: p.title,
      chips: [?bkTypeLabel(bk), ?place, ?mine],
      times: p.isRecorded ? null : bkTimesSummary(bk, schedule: bk.offer == null || bk.offer!.isGroup ? packageScheduleText(p.schedule, p.sessionsCount) : null),
      seats: p.isRecorded || left == null ? null : pkbSeatsLeftText(left),
      price: packagePriceLabel(bk.shownPrice, p.currency),
    );
  }

  final int id;
  final String title;
  final List<String> chips;
  final String? times;
  final String? seats;
  final String price;
}

/// «اختر باقتك»: one card per package, a tap picks it (the layout test's subject).
class PackageChoiceSheetView extends StatelessWidget {
  const PackageChoiceSheetView({super.key, required this.rows, required this.onPick});

  final List<PackageChoiceRow> rows;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        key: const ValueKey('w27s.choice.sheet'),
        title: 'w27s_choose_title'.tr,
        subtitle: 'w27s_choose_sub'.tr,
        icon: Icons.inventory_2_outlined,
        children: [
          for (final r in rows) ...[_Row(row: r, onTap: () => onPick(r.id)), AppSpace.gapSm],
        ],
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.onTap});

  final PackageChoiceRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '${row.title}, ${row.price}',
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('w27s.choice.${row.id}'),
        onTap: onTap,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UserText(row.title, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
              if (row.chips.isNotEmpty) ...[
                AppSpace.gapXs,
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  for (final t in row.chips) AppStatusBadge(label: t, dense: true),
                ]),
              ],
              if (row.times != null) ...[
                AppSpace.gapXs,
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.schedule_rounded, size: AppIconSize.sm, color: c.textMedium),
                  AppSpace.gapXs,
                  Expanded(child: Text(row.times!, style: AppType.meta(context))),
                ]),
              ],
              if (row.seats != null) ...[AppSpace.gapXs, Text(row.seats!, style: AppType.meta(context))],
            ]),
          ),
          AppSpace.gapSm,
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(row.price, style: AppType.section(context).copyWith(color: c.primary)),
            AppSpace.gapXs,
            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium),
          ]),
        ]),
      ),
    );
  }
}

/// The sheet over [context]; resolves to the picked package id (null = dismissed).
Future<int?> showPackageChoiceSheet(BuildContext context, List<PackageChoiceRow> rows) =>
    showAppSheet<int>(context, (sheet) => PackageChoiceSheetView(rows: rows, onPick: (id) => Navigator.of(sheet).pop(id)));

/// «اختر باقة» (D-3105): one open package → its page; several → the chooser, then the picked one; none or not loaded →
/// [fallback] (the course's packages page). Resolves when the person is back on the course page.
Future<void> openChoosePackage(BuildContext context, BkCoursePackages? packages, {required Future<void> Function() fallback}) async {
  final target = choosePackageTarget(packages);
  switch (target.kind) {
    case PackageChoiceKind.packagesPage:
      await fallback();
    case PackageChoiceKind.one:
      await openCoursePackage(context, target.packages.single, list: packages);
    case PackageChoiceKind.sheet:
      final rows = [for (final p in target.packages) PackageChoiceRow.of(p, packages!.of(p))];
      final id = await showPackageChoiceSheet(context, rows);
      if (id == null || !context.mounted) return;
      await openCoursePackage(context, target.packages.firstWhere((p) => p.id == id), list: packages);
  }
}
