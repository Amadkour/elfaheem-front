// lib/features/courses/projects/prj_staff_list.dart — the course studio's «المشاريع» for staff (F6 puts it in the
// tab). ONE `GET /courses/{cid}/projects` on open and after an editor / teams page comes back.
//
//   «مشاريع الدورة» · primary «مشروع جديد» (can_manage)
//   one card a project: title · status · mode · deadline · «مخفي قبل الفتح» · counts (opened for · teams ·
//   submitted · graded · published) · «الفرق» · «التصحيح (n)» · ⋯ (edit · publish / close / reopen · archive · delete)
//
// [PrjStaffListView] is the plain-values body; [PrjStaffPanel] loads and acts. Grading is F5's page: the panel
// calls [PrjStaffPanel.onGrading] (F6 opens it).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

import 'prj_api.dart';
import 'prj_editor_form.dart';
import 'prj_models.dart';
import 'prj_requirement_picker.dart' show PrjContentSource;
import 'prj_teams_page.dart';
import 'prj_texts.dart';

/// The ⋯ menu's actions.
enum PrjStaffAction { edit, publish, close, reopen, archive, delete }

/// Which actions a project in [status] offers.
List<PrjStaffAction> prjStaffActions(PrjStatus status) => [
      PrjStaffAction.edit,
      if (status == PrjStatus.draft || status == PrjStatus.archived) PrjStaffAction.publish,
      if (status == PrjStatus.published) PrjStaffAction.close,
      if (status == PrjStatus.closed) PrjStaffAction.reopen,
      if (status != PrjStatus.archived) PrjStaffAction.archive,
      PrjStaffAction.delete,
    ];

String prjStaffActionLabel(PrjStaffAction a) => switch (a) {
      PrjStaffAction.edit => t('عدّل', 'Edit'),
      PrjStaffAction.publish => t('انشر', 'Publish'),
      PrjStaffAction.close => t('أغلق التسليم', 'Close submissions'),
      PrjStaffAction.reopen => t('أعِد فتح التسليم', 'Reopen submissions'),
      PrjStaffAction.archive => t('أرشِف', 'Archive'),
      PrjStaffAction.delete => t('احذف', 'Delete'),
    };

AppTone prjStatusTone(PrjStatus s) => switch (s) {
      PrjStatus.draft => AppTone.neutral,
      PrjStatus.published => AppTone.success,
      PrjStatus.closed => AppTone.warning,
      PrjStatus.archived => AppTone.neutral,
    };

/// Teams waiting for a grade: submitted, not graded yet.
int prjAwaiting(PrjCounts c) => (c.submitted - c.graded).clamp(0, 1 << 30);

// ── plain values ─────────────────────────────────────────────────────────────

class PrjStaffCard extends StatelessWidget {
  const PrjStaffCard({super.key, required this.item, this.canManage = true, this.onOpen, this.onTeams, this.onGrading, this.onAction});
  final PrjStaffItem item;
  final bool canManage;
  final VoidCallback? onOpen;
  final VoidCallback? onTeams;
  final VoidCallback? onGrading;
  final ValueChanged<PrjStaffAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = item.counts;
    final awaiting = prjAwaiting(n);
    final group = item.mode == PrjMode.group;
    final stats = <(IconData, String)>[
      (Icons.lock_open_rounded, t('فُتح لـ ${n.unlocked}', 'Open to ${n.unlocked}')),
      if (group) (Icons.groups_2_outlined, t('${n.teams} فرق', '${n.teams} teams')),
      (Icons.upload_rounded, t('سلّم ${n.submitted}', '${n.submitted} submitted')),
      (Icons.fact_check_outlined, t('صُحّح ${n.graded}', '${n.graded} graded')),
      (Icons.campaign_outlined, t('نُشر ${n.published}', '${n.published} published')),
    ];
    return AppCard(
      key: ValueKey('prj.staff.${item.id}'),
      onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(item.title.trim().isEmpty ? t('مشروع بدون عنوان', 'Untitled project') : item.title.trim(),
                style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (canManage && onAction != null)
            AppIconButton(
              key: ValueKey('prj.staff.${item.id}.menu'),
              icon: Icons.more_horiz_rounded,
              tooltip: t('إجراءات المشروع', 'Project actions'),
              onPressed: () async {
                final a = await showAppPickSheet<PrjStaffAction>(context,
                    title: item.title.trim().isEmpty ? t('المشروع', 'The project') : item.title.trim(),
                    options: {for (final a in prjStaffActions(item.status)) a: prjStaffActionLabel(a)});
                if (a != null) onAction!(a);
              },
            ),
        ]),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(label: prjStatusLabel(item.status), tone: prjStatusTone(item.status), dense: true),
          AppStatusBadge(
            label: prjModeLabel(item.mode),
            tone: AppTone.info,
            icon: group ? Icons.groups_2_outlined : Icons.person_outline_rounded,
            dense: true,
          ),
          if (item.dueAt != null)
            AppStatusBadge(label: t('التسليم ${AppTime.dateTime(item.dueAt!)}', 'Due ${AppTime.dateTime(item.dueAt!)}'), tone: AppTone.neutral, icon: Icons.event_outlined, dense: true),
          if (item.lockedVisibility == 'hidden')
            AppStatusBadge(label: t('مخفي قبل الفتح', 'Hidden until open'), tone: AppTone.neutral, icon: Icons.visibility_off_outlined, dense: true),
        ]),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [
          for (final s in stats)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(s.$1, size: AppIconSize.sm, color: c.textMedium),
              const SizedBox(width: AppSpace.xxs),
              Text(s.$2, style: AppType.meta(context)),
            ]),
        ]),
        if (item.status != PrjStatus.draft) ...[
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppButton.tonal(
              key: ValueKey('prj.staff.${item.id}.teams'),
              label: group ? t('الفرق', 'Teams') : t('الطلاب', 'Students'),
              icon: group ? Icons.groups_2_outlined : Icons.people_outline_rounded,
              size: AppButtonSize.sm,
              onPressed: onTeams,
            ),
            AppButton.secondary(
              key: ValueKey('prj.staff.${item.id}.grading'),
              label: awaiting > 0 ? t('التصحيح ($awaiting)', 'Grading ($awaiting)') : t('التصحيح', 'Grading'),
              icon: Icons.grading_rounded,
              size: AppButtonSize.sm,
              onPressed: onGrading,
            ),
          ]),
        ],
      ]),
    );
  }
}

class PrjStaffListView extends StatelessWidget {
  const PrjStaffListView({
    super.key,
    required this.items,
    this.canManage = true,
    this.onNew,
    this.onOpen,
    this.onTeams,
    this.onGrading,
    this.onAction,
  });

  final List<PrjStaffItem> items;
  final bool canManage;
  final AppAsyncCallback? onNew;
  final ValueChanged<PrjStaffItem>? onOpen;
  final ValueChanged<PrjStaffItem>? onTeams;
  final ValueChanged<PrjStaffItem>? onGrading;
  final void Function(PrjStaffItem item, PrjStaffAction action)? onAction;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return AppEmpty(
        icon: Icons.rocket_launch_outlined,
        tone: AppBlockTone.sky,
        title: t('أضف مشروعًا للدورة', 'Add a project to the course'),
        message: t('مشروع فردي أو جماعي، يُفتح بعد اختبار أو درس، بمساحة عمل للكود أو المستند أو الملفات',
            'Individual or group, opening after an exam or a lesson, with a workspace for code, a document or files'),
        actionLabel: canManage ? t('مشروع جديد', 'New project') : null,
        onAction: canManage && onNew != null ? () => onNew!() : null,
      );
    }
    final sorted = [...items]..sort((a, b) => a.position != b.position ? a.position.compareTo(b.position) : a.id.compareTo(b.id));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < sorted.length; i++) ...[
        if (i > 0) AppSpace.gapSm,
        PrjStaffCard(
          item: sorted[i],
          canManage: canManage,
          onOpen: onOpen == null ? null : () => onOpen!(sorted[i]),
          onTeams: onTeams == null ? null : () => onTeams!(sorted[i]),
          onGrading: onGrading == null ? null : () => onGrading!(sorted[i]),
          onAction: onAction == null ? null : (a) => onAction!(sorted[i], a),
        ),
      ],
    ]);
  }
}

// ── the panel ────────────────────────────────────────────────────────────────

/// The staff's projects of one course, ready for a tab body (it scrolls with its host: no own scroll view).
class PrjStaffPanel extends StatefulWidget {
  const PrjStaffPanel({super.key, required this.courseId, required this.api, this.content, this.onGrading});

  final int courseId;
  final PrjApi api;
  final PrjContentSource? content;

  /// Opens the grading page of a project (F5's; null hides nothing, the button just does nothing until F6 wires it).
  final ValueChanged<PrjStaffItem>? onGrading;

  @override
  State<PrjStaffPanel> createState() => _PrjStaffPanelState();
}

class _PrjStaffPanelState extends State<PrjStaffPanel> {
  PrjStaffList? _list;
  Object? _error;
  bool _loading = true;

  int get _cid => widget.courseId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final l = await widget.api.list(_cid);
      if (!mounted) return;
      setState(() {
        _list = l.staff;
        _error = null;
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

  void _toast(Object e) => showAppNotice(e is ApiException ? prjErrorMessage(e) : appErrorMessage(e), error: true);

  Future<void> _push(Widget page) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => page));
    if (changed != false && mounted) await _load();
  }

  Future<void> _new() => _push(PrjEditorPage(
        courseId: _cid,
        api: widget.api,
        content: widget.content,
        position: (_list?.items.length ?? 0) + 1,
      ));

  Future<void> _edit(PrjStaffItem item) async {
    try {
      final p = await widget.api.get(_cid, item.id);
      if (!mounted) return;
      await _push(PrjEditorPage(courseId: _cid, api: widget.api, project: p, content: widget.content));
    } catch (e) {
      _toast(e);
    }
  }

  Future<void> _teams(PrjStaffItem item) async {
    try {
      final p = await widget.api.get(_cid, item.id);
      if (!mounted) return;
      await _push(PrjTeamsPage(
        courseId: _cid,
        projectId: item.id,
        api: widget.api,
        title: p.title,
        isGroup: p.isGroup,
        teamMin: p.teamMin,
        teamMax: p.teamMax,
        canManage: p.canManage,
      ));
    } catch (e) {
      _toast(e);
    }
  }

  Future<void> _action(PrjStaffItem item, PrjStaffAction a) async {
    if (a == PrjStaffAction.edit) return _edit(item);
    final message = switch (a) {
      PrjStaffAction.publish => t('انشر «${item.title}»؟', 'Publish “${item.title}”?'),
      PrjStaffAction.close => t('أغلق التسليم في «${item.title}»؟ يبقى المشروع ظاهرًا للطلاب.', 'Close submissions in “${item.title}”? Students still see it.'),
      PrjStaffAction.reopen => t('أعِد فتح التسليم في «${item.title}»؟', 'Reopen submissions in “${item.title}”?'),
      PrjStaffAction.archive => t('أرشِف «${item.title}»؟ يختفي عن الطلاب، وتبقى التسليمات والدرجات.', 'Archive “${item.title}”? Students no longer see it; submissions and grades stay.'),
      _ => t('احذف «${item.title}» نهائيًا؟', 'Delete “${item.title}” for good?'),
    };
    final ok = await appConfirm(context, message: message, danger: a == PrjStaffAction.delete || a == PrjStaffAction.archive, confirmLabel: prjStaffActionLabel(a));
    if (!ok || !mounted) return;
    try {
      if (a == PrjStaffAction.delete) {
        await widget.api.delete(_cid, item.id);
      } else {
        await widget.api.transition(_cid, item.id, a.name);
      }
    } catch (e) {
      _toast(e);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final canManage = list?.canManage ?? false;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(t('مشاريع الدورة', 'Course projects'), style: AppType.section(context))),
        if (canManage && list != null && list.items.isNotEmpty)
          AppButton.primary(key: const ValueKey('prj.staff.new'), label: t('مشروع جديد', 'New project'), icon: Icons.add_rounded, size: AppButtonSize.sm, onPressed: _new),
      ]),
      AppSpace.gapSm,
      if (list == null)
        _error != null && !_loading
            ? AppErrorState(compact: true, message: _error is ApiException ? prjErrorMessage(_error as ApiException) : null, onRetry: _load)
            : const AppListSkeleton(items: 2, withAvatar: false)
      else
        PrjStaffListView(
          items: list.items,
          canManage: canManage,
          onNew: _new,
          onOpen: canManage ? _edit : null,
          onTeams: _teams,
          onGrading: widget.onGrading,
          onAction: _action,
        ),
    ]);
  }
}
