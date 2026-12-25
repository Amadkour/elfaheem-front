// features/courses/teacher/wizard/package_flow.dart — the course wizard's courses -> packages flow (PLAN §2): a new
// personal course is sold by package. The four steps keep the wizard's frame ("What I teach", "How I teach", "First
// package", "Review and publish"); this file holds what is new in them: the live / recorded question, the package
// step (its rows and the add button) and the plain values the step body needs. The package form itself is
// `openPackageForm` (teachers/package_wizard.dart): one form for all three entries.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart' show packageOfferChips, packageTimesLine;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:provider/provider.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// What the package step and the review need to know, as plain values.
class PackagesFlow {
  const PackagesFlow({
    this.packages = const [],
    this.loading = false,
    this.onAdd,
    this.onEdit,
  });

  /// The packages saved so far (on the server).
  final List<TeacherPackage> packages;
  final bool loading;

  /// Opens the package form (new / this one); null while the course is not saved.
  final VoidCallback? onAdd;
  final ValueChanged<TeacherPackage>? onEdit;

  int get openCount => packages.where((p) => p.isOpenNow).length;
}

/// "2 packages, 1 open" (the review's line for the packages).
String packagesFlowSummary(List<TeacherPackage> packages) {
  if (packages.isEmpty) return _t('لا باقات بعد', 'No packages yet');
  final open = packages.where((p) => p.isOpenNow).length;
  final n = packages.length;
  final total = AppConfig.lang == 'ar'
      ? (n == 1 ? 'باقة واحدة' : n == 2 ? 'باقتان' : n <= 10 ? '$n باقات' : '$n باقة')
      : (n == 1 ? '1 package' : '$n packages');
  final opened = AppConfig.lang == 'ar' ? (open == 0 ? 'لا مفتوحة' : open == 1 ? 'واحدة مفتوحة' : '$open مفتوحة') : '$open open';
  return '$total · $opened';
}

/// Live / recorded / both for a remote course (how a remote course is taught; the packages' modes follow it).
class CfTeachingTypeFields extends StatelessWidget {
  const CfTeachingTypeFields({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CourseFormProvider>();
    Widget card(String k, IconData icon, String title, String sub) => WzKindCard(
          key: ValueKey('wizard.type.$k'),
          icon: icon,
          title: title,
          subtitle: sub,
          selected: p.teachingType == k,
          onTap: () => p.setTeachingType(k),
        );
    final cards = [
      card('live', Icons.videocam_outlined, _t('مباشر', 'Live'), _t('حصص بالصوت والصورة في مواعيد', 'Live classes at set times')),
      card('recorded', Icons.play_circle_outline_rounded, _t('مسجّل', 'Recorded'), _t('دروس مسجّلة يشوفها الطالب وقت ما يبي', 'Recorded lessons to watch any time')),
      card('both', Icons.layers_outlined, _t('الاثنان', 'Both'), _t('مباشر ومسجّل مع بعض', 'Live and recorded')),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), cards[i]],
    ]);
  }
}

/// A small row for a package (the wizard and the review): title, how it is taught, price, seats, state, and who sets
/// its times in one line (D-3100: the times are the package's, never the course's).
class PackageMiniRow extends StatelessWidget {
  const PackageMiniRow({super.key, required this.package, this.onEdit});

  final TeacherPackage package;
  final VoidCallback? onEdit;

  static (String, AppTone) stateOf(TeacherPackage p) => switch (p.state) {
        'open' => (_t('مفتوحة', 'Open'), AppTone.success),
        'full' => (_t('مكتملة', 'Full'), AppTone.warning),
        'in_review' => (_t('قيد المراجعة', 'In review'), AppTone.info),
        'rejected' => (_t('مرفوضة', 'Rejected'), AppTone.danger),
        _ => (_t('مغلقة', 'Closed'), AppTone.neutral),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (label, tone) = stateOf(package);
    final seats = package.seats;
    final sub = [
      if (package.mode != null) packageModeLabel(package.mode!),
      // D-2950: one-to-one or group, where, and how the times are set
      ...packageOfferChips(package.offer),
      packagePriceLabel(package.finalPrice, package.currency),
      if (seats != null) _t('$seats مقعداً', '$seats seats'),
    ].join(' · ');
    final times = packageTimesLine(package.offer, schedule: package.schedule, sessionsCount: package.sessionsCount);
    return Semantics(
      button: onEdit != null,
      label: [package.title, sub, if (times.isNotEmpty) times, label].join('. '),
      excludeSemantics: true,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEdit,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(package.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    if (times.isNotEmpty)
                      Text(times, key: ValueKey('wizard.package.${package.id}.times'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                  ]),
                ),
                const SizedBox(width: AppSpace.sm),
                AppStatusBadge(label: label, tone: tone),
                if (onEdit != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Icon(Icons.edit_outlined, size: AppIconSize.md, color: c.textMedium),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The package step: a one-line hint, the saved packages as small rows, then the add button.
class WzPackageStep extends StatelessWidget {
  const WzPackageStep({super.key, required this.flow});

  final PackagesFlow flow;

  @override
  Widget build(BuildContext context) {
    final first = flow.packages.isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      WzNote(
        text: first
            ? _t('الطالب يحجز دورتك عن طريق باقة: عدد حصص بسعر ومقاعد. أنشئ الأولى الحين وتقدر تضيف غيرها.',
                'Students book your course through a package: a number of sessions at a price with seats. Create the first now; add more any time.')
            : _t('هذي باقات دورتك. الدورة ما تُنشر إلا ومعها باقة مفتوحة.', 'These are your course\'s packages. The course needs an open package to be published.'),
      ),
      const SizedBox(height: AppSpace.md),
      if (flow.loading)
        const AppListSkeleton(items: 2, withAvatar: false)
      else ...[
        for (final p in flow.packages) ...[
          PackageMiniRow(key: ValueKey('wizard.package.${p.id}'), package: p, onEdit: flow.onEdit == null ? null : () => flow.onEdit!(p)),
          const SizedBox(height: AppSpace.sm),
        ],
        if (first)
          AppButton.primary(
            key: const ValueKey('wizard.package.add'),
            label: _t('إنشاء الباقة الأولى', 'Create the first package'),
            icon: Icons.add_rounded,
            expand: true,
            onPressed: flow.onAdd,
          )
        else
          WzAddButton(key: const ValueKey('wizard.package.add'), label: _t('إضافة باقة أخرى', 'Add another package'), onTap: flow.onAdd ?? () {}),
      ],
    ]);
  }
}
