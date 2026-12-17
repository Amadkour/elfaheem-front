// lib/features/courses/projects/prj_course_section.dart — the student's «المشروع» section of a course (D-2760): one card per
// published project, locked ([PrjLockedCardView]) or open (title, brief, deadline chip with a 48 h countdown, state pill,
// «افتح مساحة العمل»). [PrjCourseSection] loads `GET …/projects` through a [PrjApi]; [PrjCourseSectionView] is the plain-values
// version the layout test pumps. A staff answer draws nothing here (the teacher's cards are F2's).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'prj_api.dart';
import 'prj_locked_card.dart';
import 'prj_models.dart';
import 'prj_submit_sheet.dart' show prjFailText;
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// «يتبقى ٥ ساعات» when [due] is less than 48 h away, else null.
String? prjCountdown(DateTime due, DateTime now) {
  final left = due.difference(now);
  if (left.isNegative || left.inHours >= 48) return null;
  final h = left.inHours;
  if (h >= 1) {
    return countText(h,
        ar1: 'يتبقى ساعة', ar2: 'يتبقى ساعتان', arFew: 'يتبقى $h ساعات', arMany: 'يتبقى $h ساعة', en1: '1 hour left', en: '$h hours left');
  }
  final m = left.inMinutes < 1 ? 1 : left.inMinutes;
  return countText(m,
      ar1: 'يتبقى دقيقة', ar2: 'يتبقى دقيقتان', arFew: 'يتبقى $m دقائق', arMany: 'يتبقى $m دقيقة', en1: '1 minute left', en: '$m minutes left');
}

/// The deadline as a chip: «التسليم …» + the countdown inside 48 h, danger when it has passed.
class PrjDeadlineChip extends StatelessWidget {
  const PrjDeadlineChip({super.key, required this.dueAt, this.now});

  final DateTime dueAt;

  /// Tests pin the clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final at = now ?? DateTime.now().toUtc();
    final passed = dueAt.isBefore(at);
    final soon = prjCountdown(dueAt, at);
    final base = _t('التسليم ${AppTime.dateTime(dueAt)}', 'Due ${AppTime.dateTime(dueAt)}');
    final text = passed
        ? _t('انتهى الموعد — ${AppTime.dateTime(dueAt)}', 'Past due — ${AppTime.dateTime(dueAt)}')
        : soon == null
            ? base
            : '$base · $soon';
    return AppStatusBadge(
        label: text, tone: passed ? AppTone.danger : (soon != null ? AppTone.warning : AppTone.neutral), icon: Icons.schedule_rounded);
  }
}

/// «لم يُسلَّم / سُلِّم / أُعيد للتعديل / الدرجة 18 من 20».
class PrjStatePill extends StatelessWidget {
  const PrjStatePill({super.key, required this.state, this.grade});

  final PrjState state;
  final PrjCardGrade? grade;

  @override
  Widget build(BuildContext context) {
    final g = grade;
    if (state == PrjState.graded && g != null) {
      return AppStatusBadge(label: appDigits(prjGradeLabel(g.finalPoints, g.maxPoints)), tone: AppTone.success, icon: Icons.verified_rounded);
    }
    return AppStatusBadge(
      label: prjStateLabel(state),
      tone: switch (state) {
        PrjState.notSubmitted => AppTone.neutral,
        PrjState.submitted => AppTone.info,
        PrjState.returned => AppTone.warning,
        PrjState.graded => AppTone.success,
      },
    );
  }
}

/// An open project's card.
class PrjUnlockedCardView extends StatelessWidget {
  const PrjUnlockedCardView({super.key, required this.card, this.onOpen, this.onOpenWorkspace, this.now});

  final PrjUnlockedCard card;
  final VoidCallback? onOpen;

  /// «افتح مساحة العمل»: the workspace page is F4's, the integration passes its opener.
  final void Function(int projectId)? onOpenWorkspace;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final team = card.team;
    final open = card.status == PrjStatus.published && onOpenWorkspace != null;
    return AppCard(
      onTap: onOpen == null ? null : () async => onOpen!(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(card.title, style: AppType.section(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        if (card.brief.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(card.brief.trim(), style: AppType.body(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        ],
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          PrjStatePill(state: card.state, grade: card.grade),
          if (card.status == PrjStatus.closed) AppStatusBadge(label: prjStatusLabel(PrjStatus.closed), icon: Icons.lock_clock_rounded),
          if (card.dueEffective != null || card.dueAt != null) PrjDeadlineChip(dueAt: (card.dueEffective ?? card.dueAt)!, now: now),
          if (card.mode == PrjMode.group)
            AppStatusBadge(
                label: team == null ? prjModeLabel(PrjMode.group) : (team.name.trim().isEmpty ? _t('فريق ${appDigits('${team.number}')}', 'Team ${team.number}') : team.name),
                icon: Icons.groups_rounded,
                tone: AppTone.brand),
        ]),
        if (open) ...[
          const SizedBox(height: AppSpace.md),
          AppButton.primary(
              label: _t('افتح مساحة العمل', 'Open the workspace'), icon: Icons.code_rounded, onPressed: () async => onOpenWorkspace!(card.id)),
        ],
      ]),
    );
  }
}

/// The cards of [items], one under the other; nothing when there are none.
class PrjCourseSectionView extends StatelessWidget {
  const PrjCourseSectionView({super.key, required this.items, this.onOpen, this.onOpenWorkspace, this.onOpenTarget, this.now});

  final List<PrjCard> items;
  final void Function(int projectId)? onOpen;
  final void Function(int projectId)? onOpenWorkspace;
  final void Function(PrjTarget target)? onOpenTarget;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm),
        switch (items[i]) {
          PrjLockedCard c => PrjLockedCardView(card: c, onOpenTarget: onOpenTarget),
          PrjUnlockedCard c => PrjUnlockedCardView(
              card: c,
              now: now,
              onOpen: onOpen == null ? null : () => onOpen!(c.id),
              onOpenWorkspace: onOpenWorkspace),
        },
      ],
    ]);
  }
}

/// The section with its own request (`GET …/projects`). Change [reloadToken] to load again.
class PrjCourseSection extends StatefulWidget {
  const PrjCourseSection({
    super.key,
    required this.courseId,
    required this.api,
    this.onOpen,
    this.onOpenWorkspace,
    this.onOpenTarget,
    this.reloadToken = 0,
  });

  final int courseId;
  final PrjApi api;
  final void Function(int projectId)? onOpen;
  final void Function(int projectId)? onOpenWorkspace;
  final void Function(PrjTarget target)? onOpenTarget;
  final int reloadToken;

  @override
  State<PrjCourseSection> createState() => _PrjCourseSectionState();
}

class _PrjCourseSectionState extends State<PrjCourseSection> {
  PrjList? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PrjCourseSection old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken || old.courseId != widget.courseId) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.api.list(widget.courseId);
      if (!mounted) return;
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppListSkeleton(items: 1, withAvatar: false);
    if (_data == null && _error != null) {
      return AppErrorState(compact: true, message: prjFailText(_error!), onRetry: _load);
    }
    final d = _data;
    if (d == null || d.isStaff) return const SizedBox.shrink();
    return PrjCourseSectionView(
        items: d.student.items, onOpen: widget.onOpen, onOpenWorkspace: widget.onOpenWorkspace, onOpenTarget: widget.onOpenTarget);
  }
}
