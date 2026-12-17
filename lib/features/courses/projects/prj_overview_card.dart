// lib/features/courses/projects/prj_overview_card.dart — the course Overview's «مشاريع الدورة» card (D-2760). Plain values: it
// reads the page block's `projects` (D-2774: no request of its own) and opens the Projects tab.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'prj_locked_card.dart';
import 'prj_models.dart';
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

class PrjOverviewCard extends StatelessWidget {
  const PrjOverviewCard({super.key, required this.projects, required this.staff, this.onOpen});

  final PrjList projects;
  final bool staff;
  final VoidCallback? onOpen;

  static const int _rows = 3;

  @override
  Widget build(BuildContext context) {
    final open = onOpen == null
        ? const <Widget>[]
        : [AppButton(label: _t('فتح', 'Open'), onPressed: onOpen, variant: AppButtonVariant.ghost, size: AppButtonSize.sm)];
    final rows = <Widget>[];
    var more = 0;
    if (staff) {
      final items = projects.staff.items;
      for (final i in items.take(_rows)) {
        rows.add(_Row(
          title: i.title,
          trailing: i.awaiting > 0
              ? AppStatusBadge(
                  label: countText(i.awaiting,
                      ar1: 'تسليم ينتظر التصحيح', ar2: 'تسليمان ينتظران', arFew: '${appDigits('${i.awaiting}')} تسليمات تنتظر', arMany: '${appDigits('${i.awaiting}')} تسليمًا ينتظر',
                      en1: '1 waiting for grading', en: '${i.awaiting} waiting for grading'),
                  tone: AppTone.warning)
              : AppStatusBadge(label: prjStatusLabel(i.status), tone: AppTone.neutral),
        ));
      }
      more = items.length - _rows;
    } else {
      final items = projects.student.items;
      for (final c in items.take(_rows)) {
        rows.add(switch (c) {
          PrjUnlockedCard u => _Row(title: u.title, trailing: AppStatusBadge(label: prjStateLabel(u.state), tone: u.state == PrjState.graded ? AppTone.success : AppTone.info)),
          PrjLockedCard l => _Row(title: prjLockedTitle(l.position), trailing: const Icon(Icons.lock_outline_rounded, size: AppIconSize.sm)),
        });
      }
      more = items.length - _rows;
    }
    return AppSectionCard(
      title: _t('مشاريع الدورة', 'Course projects'),
      actions: open,
      child: rows.isEmpty
          ? Text(staff ? _t('للحين ما فيه مشاريع — أضف أول مشروع من تبويب المشاريع.', 'No projects yet — add the first one from the Projects tab.') : _t('ما فيه مشاريع الحين.', 'No projects right now.'),
              style: AppType.body(context))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xs), r],
              if (more > 0) ...[
                const SizedBox(height: AppSpace.xs),
                Text(_t('و${appDigits('$more')} أخرى', 'and $more more'), style: AppType.label(context)),
              ],
            ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.trailing});

  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: AppType.body(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: trailing)),
      ]);
}
