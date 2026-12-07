// lib/features/admin/models/ai_models_view.dart
//
// The AI Models page drawn from plain values (D-152, requirement 7.4): the library grouped by role as the hub lists
// them, each role a card — active / fallback / previous, its resource limits, an activation in progress, and its
// models as a table on wide windows (name, size, source, status, disk / RAM, last test, actions) or as cards on
// phones (no wide table on a phone). [AiModelsHistory] is the change log. No provider, no request: the page
// (ai_models_page.dart) passes the data and the callbacks; test/ui/models_hub_layout_test.dart pumps these.
library;

import 'package:flutter/material.dart';

import '../../../config/theme/theme_config_provider.dart';
import '../../../core/app_digits.dart';
import '../../../core/models_hub/models_hub_api.dart';
import '../../../core/plural.dart' show countText;
import '../../../design/app_bidi.dart';
import '../../../design/app_kit.dart';
import '../../../design/app_motion_kit.dart' show AppCountUp, AppReveal;
import '../../../design/app_tokens.dart';
import '../admin_common.dart' show dirArrow, t;
import '../sup/sup_parts_d.dart';
import 'models_hub_text.dart';

/// Wide enough for the table (below: cards).
const kModelsTableWidth = 900.0;

/// What a row / role can ask the page to do. Every callback may be null (the action is then not offered).
class AiModelsActions {
  const AiModelsActions({
    this.onDownload,
    this.onActivate,
    this.onFallback,
    this.onTest,
    this.onDelete,
    this.onPause,
    this.onResume,
    this.onCancelDownload,
    this.onRollback,
    this.onLimits,
    this.onReview,
    this.onCancelPending,
    this.onReindexNow,
    this.onAdd,
    this.onActivateRole,
    this.onApplyDefaults,
    this.onAddByName,
    this.onGradingMode,
  });

  final void Function(HubModel m)? onDownload, onActivate, onTest, onDelete;

  /// Sets [m] as its role's fallback, or clears it when [m] is the fallback already.
  final void Function(HubRole r, HubModel m)? onFallback;
  final void Function(HubDownload d)? onPause, onResume, onCancelDownload;
  final void Function(HubRole r)? onRollback, onLimits, onReview, onCancelPending, onReindexNow;
  final VoidCallback? onAdd;

  /// Activate [m] for the role [r] (a task role: one model can serve several, so the role is part of the request);
  /// wins over [onActivate] when set.
  final void Function(HubRole r, HubModel m)? onActivateRole;

  /// "Use the recommended models" and "Add a model by name" (an Ollama name), shown above the task sections.
  final VoidCallback? onApplyDefaults, onAddByName;

  /// Switches Exam grading between shared / own / off (D-252).
  final void Function(HubRole r, String mode)? onGradingMode;
}

Color hubStatusColor(BuildContext context, String status) {
  final c = context.colors;
  return switch (status) {
    'active' => c.success,
    'ready' => c.primary,
    'downloading' => c.primary,
    'paused' => c.warning,
    'failed' => c.danger,
    _ => c.textLight,
  };
}

IconData hubStatusIcon(String status) => switch (status) {
      'active' => Icons.check_circle_rounded,
      'ready' => Icons.inventory_2_outlined,
      'downloading' => Icons.downloading_rounded,
      'paused' => Icons.pause_circle_outline_rounded,
      'failed' => Icons.error_outline_rounded,
      _ => Icons.cloud_download_outlined,
    };

/// The page body: summary, alerts, one card per role.
class AiModelsView extends StatelessWidget {
  const AiModelsView({
    super.key,
    required this.overview,
    this.downloads = const {},
    this.alerts = const [],
    this.system,
    this.busy = const {},
    this.actions = const AiModelsActions(),
    this.showSystem = true,
  });

  final HubOverview overview;

  /// The summary block on top (the page's tasks tab draws [HubServerCard] beside the roles instead).
  final bool showSystem;

  /// model id → its live download (queued / running / paused).
  final Map<int, HubDownload> downloads;
  final List<HubAlert> alerts;
  final HubSystem? system;

  /// Models with a request in flight (their buttons wait).
  final Set<int> busy;
  final AiModelsActions actions;

  @override
  Widget build(BuildContext context) {
    final roles = overview.roles;
    // the per-task generation roles (chat / exam / grading) come first; an older hub has none and lists as before
    final task = overview.task('exam_grading');
    final taskRoles = hubTaskLine(task) == null ? const <String>{} : task!.roles.toSet();
    final tasks = [for (final r in roles) if (r.isTask && !taskRoles.contains(r.role)) r];
    final others = [for (final r in roles) if (!r.isTask && !taskRoles.contains(r.role)) r];
    final active = roles.where((r) => r.activeId != null).length;
    final s = system;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= kModelsTableWidth;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (showSystem) _SystemBlock(
          active: active,
          total: roles.length,
          facts: [
          if (downloads.isNotEmpty)
            _Fact(icon: Icons.downloading_rounded, value: '${downloads.length}', label: t('تنزيل', 'downloading')),
          if (s?.diskFreeMb != null)
            _Fact(icon: Icons.storage_rounded, value: hubMb(s!.diskFreeMb!), label: t('مساحة متاحة', 'disk free')),
          if (s?.ramAvailableMb != null)
            _Fact(icon: Icons.memory_rounded, value: hubMb(s!.ramAvailableMb!), label: t('ذاكرة متاحة', 'RAM available')),
          if (s?.cpuCount != null)
            _Fact(icon: Icons.developer_board_rounded, value: '${s!.cpuCount}', label: t('أنوية', 'cores')),
        ]),
        for (final (i, a) in alerts.indexed) ...[
          if (showSystem || i > 0) const SizedBox(height: AppSpace.sm),
          AppBanner(icon: Icons.warning_amber_rounded, color: context.colors.warning, text: hubAlertText(a)),
        ],
        // per-task roles first (an older hub has none); the Exam grading task's roles sit together under its banner (D-252)
        if (tasks.isNotEmpty) ...[
          if (showSystem || alerts.isNotEmpty) const SizedBox(height: AppSpace.md),
          _TasksHeader(actions: actions),
        ],
        for (final (i, r) in tasks.indexed) ...[
          const SizedBox(height: AppSpace.md),
          AppReveal(
              index: i,
              group: 'models.roles',
              cap: 3,
              child: HubRoleCard(role: r, wide: wide, downloads: downloads, busy: busy, actions: actions)),
        ],
        if (tasks.isNotEmpty && others.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          AppSectionTitle(t('نماذج داعمة', 'Supporting models')),
        ],
        for (final r in others) ...[
          const SizedBox(height: AppSpace.md),
          HubRoleCard(role: r, wide: wide, downloads: downloads, busy: busy, actions: actions),
        ],
        if (hubTaskLine(task) case final line?) ...[
          const SizedBox(height: AppSpace.md),
          AppBanner(key: const ValueKey('models.task.exam_grading'), icon: Icons.fact_check_outlined, text: line),
          for (final r in roles.where((r) => taskRoles.contains(r.role))) ...[
            const SizedBox(height: AppSpace.md),
            HubRoleCard(role: r, wide: wide, downloads: downloads, busy: busy, actions: actions),
          ],
        ],
      ]);
    });
  }
}

/// An alert of the hub in words.
String hubAlertText(HubAlert a) {
  final role = a.role == null ? '' : '${hubRoleName(a.role!)}: ';
  final d = a.detail;
  // the refs and the server's error keep their own (English) order inside the Arabic sentence
  String ref(Object? v) => bidiIsolate('${v ?? ''}');
  final err = d['error'] == null ? '' : ' (${bidiIsolate('${d['error']}')})';
  return switch (a.kind) {
    'model_fallback' => role +
        t('يعمل النموذج الاحتياطي ${ref(d['fallback'])} لأن ${ref(d['active'])} تعذّر$err',
            'the fallback ${ref(d['fallback'])} is serving because ${ref(d['active'])} failed$err'),
    'health_failed' => role + t('فشل اختبار السلامة لـ ${ref(d['ref'])}$err', 'the health test of ${ref(d['ref'])} failed$err'),
    'download_failed' => t('فشل تنزيل ${ref(d['ref'])}$err', 'The download of ${ref(d['ref'])} failed$err'),
    _ => '$role${a.key}',
  };
}

/// "Models by task": what each task runs on, with the two shortcuts.
class _TasksHeader extends StatelessWidget {
  const _TasksHeader({required this.actions});

  final AiModelsActions actions;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppSectionTitle(t('النماذج حسب المهمة', 'Models by task')),
      const SizedBox(height: AppSpace.xxs),
      Text(
          t('اختر نموذجاً لكل مهمة: المحادثة وتوليد الامتحانات والتصحيح. يُنزَّل النموذج الجديد ويُختبر قبل أن يحلّ محل الحالي.',
              'Pick a model for each task: chat, exam generation and grading. A new model is downloaded and tested before it replaces the current one.'),
          style: AppType.meta(context)),
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (actions.onApplyDefaults != null)
          AppButton.primary(
            key: const ValueKey('apply_defaults'),
            onPressed: actions.onApplyDefaults,
            icon: Icons.auto_awesome_rounded,
            label: t('استخدام النماذج الموصى بها', 'Use the recommended models'),
          ),
        if (actions.onAddByName != null)
          AppButton.secondary(
            key: const ValueKey('add_by_name'),
            onPressed: actions.onAddByName,
            icon: Icons.add_rounded,
            label: t('إضافة نموذج بالاسم', 'Add a model by name'),
          ),
      ]),
    ]);
  }
}

/// One role: header, limits, the activation in progress, the models.
class HubRoleCard extends StatelessWidget {
  const HubRoleCard({
    super.key,
    required this.role,
    required this.wide,
    this.downloads = const {},
    this.busy = const {},
    this.actions = const AiModelsActions(),
    this.inSheet = false,
  });

  /// Inside the task's sheet: no card, no title and no rollback (the sheet's header and the board's card have them).
  final bool inSheet;
  final HubRole role;
  final bool wide;
  final Map<int, HubDownload> downloads;
  final Set<int> busy;
  final AiModelsActions actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = role;
    final l = r.limits;
    final hint = hubRoleHint(r.role);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (inSheet)
          if (actions.onLimits != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondary(
                key: ValueKey('limits_${r.role}'),
                icon: Icons.tune_rounded,
                label: t('الموارد', 'Limits'),
                size: AppButtonSize.sm,
                onPressed: () => actions.onLimits!(r),
              ),
            )
          else
            const SizedBox.shrink()
        else
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hubRoleName(r.role), style: AppType.section(context)),
              if (hint.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(hint, style: AppType.meta(context)),
              ],
            ]),
          ),
          if (actions.onRollback != null && r.previousId != null)
            _HeaderButton(
              key: ValueKey('rollback_${r.role}'),
              icon: Icons.history_rounded,
              label: t('رجوع', 'Roll back'),
              compact: !wide,
              onTap: () => actions.onRollback!(r),
            ),
          if (actions.onLimits != null)
            _HeaderButton(
              key: ValueKey('limits_${r.role}'),
              icon: Icons.tune_rounded,
              label: t('الموارد', 'Limits'),
              compact: !wide,
              onTap: () => actions.onLimits!(r),
            ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (r.mode == 'shared')
            AppBadgePill(
              r.sharedActive == null
                  ? t('مشترك مع التوليد: لا نموذج', 'Shared with generation: no model')
                  : '${t('مشترك مع التوليد', 'Shared with generation')}: ${bidiIsolate(r.sharedActive!)}',
              color: r.sharedActive == null ? c.textLight : c.primary,
              icon: Icons.link_rounded,
            )
          else if (r.mode == 'off')
            AppBadgePill(t('متوقف', 'Off'), color: c.textLight, icon: Icons.block_rounded),
          if (r.active != null && r.mode != 'off')
            AppBadgePill('${t('المُفعّل', 'Active')}: ${hubModelLabel(r.activeModel, role: r, ref: r.active)}', color: c.success, icon: Icons.check_circle_rounded)
          else if (!r.hasMode)
            AppBadgePill(t('لا نموذج مُفعّل', 'No active model'), color: c.textLight, icon: Icons.radio_button_unchecked_rounded),
          if (r.fallback != null)
            AppBadgePill('${t('الاحتياطي', 'Fallback')}: ${hubModelLabel(r.byId(r.fallbackId), role: r, ref: r.fallback)}', color: c.primary, icon: Icons.shield_outlined),
          if (r.previous != null)
            AppBadgePill('${t('السابق', 'Previous')}: ${hubModelLabel(r.previousModel, role: r, ref: r.previous)}', color: c.textMedium, icon: Icons.history_rounded),
          AppBadgePill(
            '${hubLoadText(l)} · ${hubPriorityLabel(l.priority)}',
            color: c.textMedium,
            icon: Icons.speed_rounded,
          ),
        ]),
        if (r.hasMode && actions.onGradingMode != null) ...[
          const SizedBox(height: AppSpace.sm),
          _GradingModeBox(role: r, onChanged: (m) => actions.onGradingMode!(r, m)),
        ],
        if (r.pending != null) ...[
          const SizedBox(height: AppSpace.sm),
          _PendingStrip(role: r, actions: actions),
        ],
        const SizedBox(height: AppSpace.sm),
        if (r.models.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Text(t('لا نماذج لهذا الدور بعد — أضف نموذجاً من الزر أعلى الصفحة.', 'No models for this role yet — add one with the button at the top.'),
                style: AppType.meta(context)),
          )
        else if (wide)
          _ModelsTable(role: r, downloads: downloads, busy: busy, actions: actions)
        else
          for (final m in r.models) ...[
            Divider(height: AppSpace.md, color: c.divider),
            _ModelCard(role: r, model: m, download: downloads[m.id], busy: busy.contains(m.id), actions: actions),
          ],
      ]);
    return inSheet ? body : AppCard(padding: const EdgeInsets.all(AppSpace.lg), child: body);
  }
}

/// Exam grading's model source (D-252): shared with the generation model, its own, or off.
class _GradingModeBox extends StatelessWidget {
  const _GradingModeBox({required this.role, required this.onChanged});

  final HubRole role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final mode = role.mode ?? 'shared';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppDropdown<String>(
        key: const ValueKey('grading_mode'),
        value: mode,
        decoration: InputDecoration(labelText: t('مصدر النموذج', 'Model source')),
        items: [
          for (final m in const ['shared', 'own', 'off']) DropdownMenuItem(value: m, child: Text(hubGradingModeLabel(m))),
        ],
        onChanged: (v) {
          if (v != null && v != mode) onChanged(v);
        },
      ),
      const SizedBox(height: AppSpace.xxs),
      Text(hubGradingModeHint(mode, sharedActive: role.sharedActive, active: role.active), style: AppType.meta(context)),
    ]);
  }
}

/// The page's one block: how many roles have a model at work, as the key figure (it counts once), and the server's
/// room on paper pills beside it.
class _SystemBlock extends StatelessWidget {
  const _SystemBlock({required this.active, required this.total, required this.facts});

  final int active;
  final int total;
  final List<Widget> facts;

  @override
  Widget build(BuildContext context) {
    return AppBlock(
      tone: AppBlockTone.sky,
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Builder(builder: (context) {
        final ink = AppBlock.colorsOf(context);
        final figure = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Icon(Icons.hub_outlined, size: AppIconSize.lg, color: ink.ink),
          AppSpace.gapSm,
          AppCountUp('$active/$total',
              memoryKey: 'models.roles_active',
              style: AppType.figureLarge(context).copyWith(color: ink.ink),
              textDirection: TextDirection.ltr),
          AppSpace.gapXs,
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs),
              child: Text(t('أدوار مُفعّلة', 'roles active'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink.muted)),
            ),
          ),
        ]);
        return Wrap(
          spacing: AppSpace.lg,
          runSpacing: AppSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [figure, ...facts],
        );
      }),
    );
  }
}

/// One fact of the summary row: icon · value · label (the label gives way on a narrow phone).
class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.md, AppSpace.xs),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: const BorderRadius.all(Radius.circular(AppRadius.pill))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: value, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark)),
              TextSpan(text: '  $label', style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: c.textMedium)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({super.key, required this.icon, required this.label, required this.onTap, this.compact = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// A phone: the icon alone (the label is its tooltip and its semantics).
  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? IconButton(tooltip: label, onPressed: onTap, icon: Icon(icon, size: AppIconSize.lg, color: context.colors.primary))
      : TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs)),
        icon: Icon(icon, size: AppIconSize.md),
        label: Text(label, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.primary)),
      );
}

/// The activation in progress of a role.
class _PendingStrip extends StatelessWidget {
  const _PendingStrip({required this.role, required this.actions});

  final HubRole role;
  final AiModelsActions actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = role.pending!;
    final name = hubModelLabel(role.byId(p.modelId), role: role, ref: p.ref);
    final current = role.active == null ? null : hubModelLabel(role.activeModel, role: role, ref: role.active);
    final color = p.failed ? c.danger : (p.readyToConfirm ? c.success : c.primary);
    final lines = <String>[
      '$name — ${hubStageLabel(p.stage)}',
      if (p.stage == 'downloading' || p.stage == 'testing')
        t('${current ?? 'النموذج الحالي'} يبقى مُفعّلاً حتى تؤكد.', '${current ?? 'The current model'} stays active until you confirm.'),
      if (p.failed) failureText(p, role),
      if (p.stage == 'reindexing' && p.reindex?.total != null && p.reindex!.total! > 0)
        t('${p.reindex!.done ?? 0} من ${p.reindex!.total}', '${p.reindex!.done ?? 0} of ${p.reindex!.total}'),
    ];
    Widget button(String label, VoidCallback onTap, {bool primary = false, Key? key}) => Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpace.xs, top: AppSpace.xs),
          child: primary
              ? AppButton.primary(key: key, onPressed: onTap, label: label)
              : AppButton.secondary(key: key, onPressed: onTap, label: label),
        );
    final tint = appTintOn(context, color);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: tint, borderRadius: AppRadius.cardAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(p.failed ? Icons.error_outline_rounded : (p.readyToConfirm ? Icons.verified_outlined : Icons.autorenew_rounded),
              color: appInkOn(context, color, tint), size: AppIconSize.md),
          const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, s) in lines.indexed)
                Text(s, style: i == 0 ? AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.textDark) : AppType.meta(context).copyWith(color: c.textMedium, height: 1.4)),
            ]),
          ),
        ]),
        if (p.stage == 'reindexing' && p.reindex?.total != null && p.reindex!.total! > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: HubBar(value: (p.reindex!.done ?? 0) / p.reindex!.total!),
          ),
        Wrap(children: [
          if (p.readyToConfirm && actions.onReview != null)
            button(t('مراجعة وتفعيل', 'Review and activate'), () => actions.onReview!(role), primary: true, key: ValueKey('review_${role.role}')),
          if (p.stage == 'reindex_later' || p.stage == 'reindex_failed')
            if (actions.onReindexNow != null)
              button(
                  (p.reindex?.vectorsReady ?? false) ? t('التبديل الآن', 'Switch now') : t('إعادة البناء الآن', 'Rebuild now'),
                  () => actions.onReindexNow!(role),
                  primary: true),
          if (p.stage != 'reindexing' && actions.onCancelPending != null)
            button(p.failed ? t('تجاهل', 'Dismiss') : t('إلغاء التفعيل', 'Cancel activation'), () => actions.onCancelPending!(role)),
        ]),
      ]),
    );
  }
}

/// Why an activation stopped, in words (the test's error, the failing checks, or the stage).
String failureText(HubPending p, HubRole role) {
  final current = role.active == null ? null : hubModelLabel(role.activeModel, role: role, ref: role.active);
  final keep = t('${current ?? 'النموذج الحالي'} يبقى مُفعّلاً.', '${current ?? 'The current model'} stays active.');
  final failing = bidiIsolate(p.checks.where((c) => !c.ok).map(hubCheckLine).join('; '));
  // the server's English error keeps its own order inside the Arabic sentence (not "s is below the floor of 5.0/s/3.7")
  final testErr = p.test?.error == null ? null : bidiIsolate(p.test!.error!);
  final indexErr = p.reindex?.error == null ? null : bidiIsolate(p.reindex!.error!);
  final why = switch (p.reason) {
    'checks_failed' => t('لا يناسب هذا الخادم: $failing', 'It does not fit this server: $failing'),
    'health_test_crashed' => t('تعطّل اختبار السلامة.', 'The health test crashed.'),
    _ when p.stage == 'reindex_failed' => t('تعذّرت إعادة بناء الفهرس${indexErr == null ? '' : ': $indexErr'}',
        'The index could not be rebuilt${indexErr == null ? '' : ': $indexErr'}'),
    _ => t('فشل اختبار السلامة${testErr == null ? '' : ': $testErr'}', 'The health test failed${testErr == null ? '' : ': $testErr'}'),
  };
  return '$why $keep';
}

/// The primary action of a row, and the rest for its menu.
class _RowActions {
  _RowActions(this.role, this.m, this.d, this.a, this.busy);

  final HubRole role;
  final HubModel m;
  final HubDownload? d;
  final AiModelsActions a;
  final bool busy;

  bool get _pending => role.pending?.modelId == m.id;
  bool get _activeHere => role.isActiveHere(m);
  String get _status => role.statusOf(m);

  /// Serves some task already (the models tab lists a model once, whatever its task).
  bool activeAnywhere(HubOverview ov) => ov.roles.any((r) => r.activeId == m.id);
  void _activate() => a.onActivateRole != null ? a.onActivateRole!(role, m) : a.onActivate?.call(m);
  bool get _canActivate => a.onActivateRole != null || a.onActivate != null;

  /// (label, icon, callback, key)
  (String, IconData, VoidCallback, String)? get primary {
    final d = this.d;
    if (d != null) {
      if (d.paused && a.onResume != null) return (t('استئناف', 'Resume'), Icons.play_arrow_rounded, () => a.onResume!(d), 'resume_${m.id}');
      if (!d.paused && a.onPause != null) return (t('إيقاف مؤقت', 'Pause'), Icons.pause_rounded, () => a.onPause!(d), 'pause_${m.id}');
      return null;
    }
    if (_activeHere || _pending) return null;
    // a task model: "Activate" downloads first when needed (202), so it is offered on a model not on disk too
    if (role.isTask && _canActivate && _status != 'failed') return (t('تفعيل', 'Activate'), Icons.bolt_rounded, _activate, 'activate_${m.id}');
    if ((_status == 'not_downloaded' || _status == 'failed') && a.onDownload != null) {
      return (t('تنزيل', 'Download'), Icons.download_rounded, () => a.onDownload!(m), 'download_${m.id}');
    }
    if (_status == 'ready' && _canActivate) return (t('تفعيل', 'Activate'), Icons.bolt_rounded, _activate, 'activate_${m.id}');
    return null;
  }

  /// The menu: (value, label, icon, danger).
  List<(String, String, IconData, bool)> get menu {
    final p = primary;
    final d = this.d;
    return [
      if (d != null && a.onCancelDownload != null) ('cancel', t('إلغاء التنزيل', 'Cancel download'), Icons.close_rounded, true),
      if (!_activeHere && !_pending && _status != 'ready' && d == null && _canActivate && (p == null || p.$4 != 'activate_${m.id}'))
        ('activate', t('تنزيل وتفعيل', 'Download and activate'), Icons.bolt_rounded, false),
      if (!_activeHere && m.onDisk && a.onFallback != null)
        ('fallback', m.isFallback ? t('إزالة كاحتياطي', 'Remove as fallback') : t('تعيين كاحتياطي', 'Set as fallback'), Icons.shield_outlined, false),
      if (m.onDisk && d == null && a.onTest != null) ('test', t('اختبار السلامة', 'Run health test'), Icons.health_and_safety_outlined, false),
      if ((m.deletable || m.isActive || m.usedAs.isNotEmpty || m.pinned) && m.onDisk && a.onDelete != null)
        ('delete', t('حذف', 'Delete'), Icons.delete_outline_rounded, true),
    ];
  }

  void run(String v) {
    switch (v) {
      case 'cancel':
        if (d != null) a.onCancelDownload?.call(d!);
      case 'activate':
        _activate();
      case 'fallback':
        a.onFallback?.call(role, m);
      case 'test':
        a.onTest?.call(m);
      case 'delete':
        a.onDelete?.call(m);
    }
  }
}

class _ActionsCell extends StatelessWidget {
  const _ActionsCell({required this.x});

  final _RowActions x;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = x.primary;
    final menu = x.menu;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (x.busy)
        const SizedBox(width: AppTouch.min, height: AppTouch.min, child: Center(child: SizedBox(width: AppIconSize.md, height: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus))))
      else if (p != null)
        Flexible(
          child: OutlinedButton.icon(
            key: ValueKey(p.$4),
            onPressed: p.$3,
            style: OutlinedButton.styleFrom(minimumSize: const Size(AppTouch.min, 40), padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm)),
            icon: Icon(p.$2, size: 18),
            label: Text(p.$1, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      if (menu.isNotEmpty)
        PopupMenuButton<String>(
          key: ValueKey('menu_${x.m.id}'),
          tooltip: t('المزيد', 'More'),
          icon: Icon(Icons.more_vert_rounded, color: c.textMedium),
          onSelected: x.run,
          itemBuilder: (_) => [
            for (final (v, label, icon, danger) in menu)
              PopupMenuItem(
                value: v,
                child: Row(children: [
                  Icon(icon, size: 20, color: danger ? c.danger : c.textMedium),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(child: Text(label, style: AppType.row(context).copyWith(color: danger ? c.danger : c.textDark))),
                ]),
              ),
          ],
        ),
    ]);
  }
}

/// The status chip, with the download's progress under it.
class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.model, this.download, this.role});

  final HubModel model;
  final HubDownload? download;
  final HubRole? role;

  @override
  Widget build(BuildContext context) {
    final d = download;
    final own = role?.statusOf(model) ?? model.status;
    final status = d == null ? own : (d.paused ? 'paused' : 'downloading');
    final col = hubStatusColor(context, status);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
        AppBadgePill(hubStatusLabel(status), color: col, icon: hubStatusIcon(status)),
        if (model.isFallback) AppBadgePill(t('احتياطي', 'Fallback'), color: context.colors.primary),
        if (model.pinned) AppBadgePill(t('مثبّت', 'Pinned'), color: context.colors.textMedium, icon: Icons.push_pin_outlined),
      ]),
      if (d != null) ...[
        const SizedBox(height: AppSpace.xxs),
        SizedBox(width: AppSpace.xxxl * 2, child: AppProgressBar(value: (d.fraction ?? 0) * 100, height: AppSpace.xxs, color: col)),
        const SizedBox(height: AppSpace.xxs),
        Text(hubDownloadLine(d), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      ] else if (own == 'failed' && model.error != null) ...[
        const SizedBox(height: AppSpace.xxs),
        AutoDirText(model.error!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: context.colors.danger)),
      ],
    ]);
  }
}

/// "487 MB / 1.1 GB": each size one unbreakable left-to-right unit (in Arabic the disk stays on the right, under its
/// header; a narrow column breaks only after the slash, never between "1.1" and "GB").
String _diskRam(HubModel m) => '${hubSizeUnit(m.diskBytes > 0 ? hubBytes(m.diskBytes) : '—')} / ${hubSizeUnit(hubMb(m.ramMb))}';

String _lastTest(HubModel m) {
  final x = m.lastTest;
  if (x == null) return t('لم يُختبر', 'Not tested');
  final when = x.at == null ? '' : ' · ${relTime(x.at!.toIso8601String())}';
  return '${hubTestLine(x)}$when';
}

class _ModelsTable extends StatelessWidget {
  const _ModelsTable({required this.role, required this.downloads, required this.busy, required this.actions});

  final HubRole role;
  final Map<int, HubDownload> downloads;
  final Set<int> busy;
  final AiModelsActions actions;

  static const _flex = [5, 2, 2, 3, 2, 3];
  static const _actionsWidth = 200.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget cell(int i, Widget child) => Expanded(flex: _flex[i], child: Padding(padding: const EdgeInsetsDirectional.only(end: AppSpace.sm), child: child));
    Widget head(String s) => Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(letterSpacing: 0, color: c.textLight));
    final meta = AppType.meta(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(children: [
          cell(0, head(t('النموذج', 'Model'))),
          cell(1, head(t('الحجم', 'Size'))),
          cell(2, head(t('المصدر', 'Source'))),
          cell(3, head(t('الحالة', 'Status'))),
          cell(4, head(t('القرص / الذاكرة', 'Disk / RAM'))),
          cell(5, head(t('آخر اختبار', 'Last test'))),
          SizedBox(width: _actionsWidth, child: Align(alignment: AlignmentDirectional.centerEnd, child: head(t('إجراءات', 'Actions')))),
        ]),
      ),
      for (final m in role.models)
        DecoratedBox(
          key: ValueKey('model_row_${m.id}'),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
              cell(0, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                Text([m.version, if (m.quantization != null) m.quantization!].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
              ])),
              cell(1, Text(hubBytes(m.sizeBytes), style: AppType.row(context))),
              cell(2, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hubSourceLabel(m.source), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                Text(m.provider, maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
              ])),
              cell(3, _StatusCell(model: m, download: downloads[m.id], role: role)),
              cell(4, Text(_diskRam(m), style: AppType.row(context))),
              cell(5, Text(_lastTest(m), maxLines: 2, overflow: TextOverflow.ellipsis, style: meta)),
              SizedBox(
                width: _actionsWidth,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _ActionsCell(x: _RowActions(role, m, downloads[m.id], actions, busy.contains(m.id))),
                ),
              ),
              ]),
              if (ModelFacts.has(role, m)) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: ModelFacts(role: role, model: m)),
            ]),
          ),
        ),
    ]);
  }
}

Widget _kv(BuildContext context, String label, String value) => Text.rich(
      TextSpan(children: [
        TextSpan(text: '$label  ', style: AppType.meta(context)),
        TextSpan(text: value, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: context.colors.textDark)),
      ]),
    );

/// A phone's row: the same facts, stacked.
class _ModelCard extends StatelessWidget {
  const _ModelCard({required this.role, required this.model, this.download, this.busy = false, required this.actions});

  final HubRole role;
  final HubModel model;
  final HubDownload? download;
  final bool busy;
  final AiModelsActions actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = model;
    final meta = AppType.meta(context);
    return Column(key: ValueKey('model_row_${m.id}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(m.name, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      Text([m.version, if (m.quantization != null) m.quantization!].join(' · '), style: meta),
      const SizedBox(height: AppSpace.xs),
      _StatusCell(model: m, download: download, role: role),
      const SizedBox(height: AppSpace.xs),
      ModelFacts(role: role, model: m),
      // one fact per piece: each is its own paragraph, so Arabic labels and Latin numbers never interleave
      Wrap(spacing: AppSpace.md, runSpacing: 2, children: [
        _kv(context, t('الحجم', 'Size'), hubBytes(m.sizeBytes)),
        _kv(context, t('القرص / الذاكرة', 'Disk / RAM'), _diskRam(m)),
        _kv(context, hubSourceLabel(m.source), m.provider),
      ]),
      LayoutBuilder(
        builder: (context, box) => Row(children: [
          Expanded(child: Text('${t('آخر اختبار', 'Last test')}: ${_lastTest(m)}', style: meta)),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
            child: _ActionsCell(x: _RowActions(role, m, download, actions, busy)),
          ),
        ]),
      ),
    ]);
  }
}

/// The per-task facts of a model under its row: currently used / recommended badges, RAM needed, speed measured on
/// this server, accuracy for the role (score, dataset, date). Draws nothing when the server sent none of them (an
/// older server).
class ModelFacts extends StatelessWidget {
  const ModelFacts({super.key, required this.role, required this.model});

  final HubRole role;
  final HubModel model;

  static bool has(HubRole role, HubModel m) =>
      (role.isTask && role.isActiveHere(m)) || role.isRecommended(m) || m.speed != null || m.accuracy[role.role] != null || (role.isTask && m.ramMb > 0);

  @override
  Widget build(BuildContext context) {
    if (!has(role, model)) return const SizedBox.shrink();
    final c = context.colors;
    final m = model;
    final used = role.isTask && role.isActiveHere(m);
    final speed = hubSpeedLine(m.speed);
    final acc = hubAccuracyLine(m.accuracy[role.role]);
    Widget line(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: AppBorder.focus), child: Icon(icon, size: AppIconSize.xs, color: c.textLight)),
          const SizedBox(width: AppSpace.xxs),
          Flexible(child: Text(text, style: AppType.meta(context))),
        ]);
    return Column(key: ValueKey('facts_${model.id}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (used || role.isRecommended(m))
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xxs),
          child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
            if (used) AppBadgePill(t('قيد الاستخدام', 'Currently used'), color: c.success, icon: Icons.check_circle_rounded),
            if (role.isRecommended(m)) AppBadgePill(t('موصى به', 'Recommended'), color: c.primary, icon: Icons.thumb_up_alt_outlined),
          ]),
        ),
      Wrap(spacing: AppSpace.md, runSpacing: 2, children: [
        if (m.ramMb > 0) line(Icons.memory_rounded, '${t('الذاكرة', 'RAM')} ${hubMb(m.ramMb)}'),
        if (speed.isNotEmpty) line(Icons.speed_rounded, '$speed · ${t('مقاس على هذا الخادم', 'measured on this server')}'),
        if (acc.isNotEmpty) line(Icons.fact_check_outlined, acc),
      ]),
    ]);
  }
}

/// A thin filled track from 0 to 1 in [tone]'s gradient. It measures nothing (no LayoutBuilder), so it also sits in an
/// equal-height SupGrid row.
class HubBar extends StatelessWidget {
  const HubBar({super.key, required this.value, this.tone});

  final double value;

  /// The role's accent by default.
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = tone ?? supRoleTone(context);
    final r = BorderRadius.circular(AppRadius.pill);
    return Container(
      height: AppSpace.xs,
      decoration: BoxDecoration(color: c.kit.track, borderRadius: r),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerEnd,
              end: AlignmentDirectional.centerStart,
              colors: [k.color, Color.lerp(k.color, c.cardBg, .35)!],
            ),
          ),
        ),
      ),
    );
  }
}

/// The mark of a role's card.
IconData hubRoleIcon(String role) => switch (role) {
      'generation.chat' || 'generation' => Icons.forum_outlined,
      'generation.exam' => Icons.assignment_turned_in_outlined,
      'grading' || 'exam_grading' => Icons.check_rounded,
      'embedding' => Icons.search_rounded,
      'reranker' => Icons.sort_rounded,
      'nli' => Icons.rule_rounded,
      'vision_language' => Icons.image_search_rounded,
      'handwriting_en' => Icons.draw_outlined,
      'digits' => Icons.pin_outlined,
      _ => Icons.document_scanner_outlined,
    };

/// "8 threads, 4 requests at a time" (one request at a time goes without saying).
String hubLoadText(HubLimits l) {
  final threads = countText(l.threads,
      ar1: 'خيط واحد', ar2: 'خيطان', arFew: '{n} خيوط', arMany: '{n} خيطًا', en1: '1 thread', en: '{n} threads');
  if (l.maxConcurrency <= 1) return threads;
  final at = countText(l.maxConcurrency,
      ar1: 'طلب واحد', ar2: 'طلبان معًا', arFew: '{n} طلبات معًا', arMany: '{n} طلبًا معًا', en1: '1 request', en: '{n} at a time');
  return '$threads${t('، ', ', ')}$at';
}

/// "today" / "yesterday" / "20 Nov".
String hubDay(DateTime at) {
  final d = AppTime.toZone(at), now = AppTime.toZone(DateTime.now().toUtc());
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (days == 0) return t('اليوم', 'today');
  if (days == 1) return t('أمس', 'yesterday');
  return AppTime.date(at, pattern: d.year == now.year ? 'd MMMM' : 'd MMM y');
}

/// The tasks tab: a card per task (active, fallback and previous model), then the supporting roles. A card opens its
/// task's sheet ([onOpen]): every model, the limits and the model source.
class HubTasksBoard extends StatelessWidget {
  const HubTasksBoard({
    super.key,
    required this.overview,
    this.downloads = const {},
    this.alerts = const [],
    this.actions = const AiModelsActions(),
    this.onOpen,
  });

  final HubOverview overview;
  final Map<int, HubDownload> downloads;
  final List<HubAlert> alerts;
  final AiModelsActions actions;
  final void Function(HubRole r)? onOpen;

  @override
  Widget build(BuildContext context) {
    final roles = overview.roles;
    final hasTasks = roles.any((r) => r.isTask);
    bool main(HubRole r) => r.isTask || r.role == 'embedding' || (!hasTasks && (r.role == 'generation' || r.role == 'exam_grading'));
    final first = [...roles.where((r) => main(r) && r.role != 'embedding'), ...roles.where((r) => r.role == 'embedding')];
    final rest = [for (final r in roles) if (!main(r)) r];
    Widget grid(List<HubRole> list) => SupGrid(
          gap: AppSpace.md + AppSpace.hair,
          children: [
            for (final r in list)
              HubTaskCard(
                key: ValueKey('role_${r.role}'),
                role: r,
                download: _downloadOf(r),
                actions: actions,
                onOpen: onOpen == null ? null : () => onOpen!(r),
              ),
          ],
        );
    final line = hubTaskLine(overview.task('exam_grading'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final a in alerts) ...[
        SupBanner(tone: SupBannerTone.warn, text: hubAlertText(a)),
        AppSpace.gapMd,
      ],
      grid(first),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: AppSpace.lg),
        AppSectionTitle(t('نماذج داعمة', 'Supporting models')),
        if (line != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(line, key: const ValueKey('models.task.exam_grading'), style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        grid(rest),
      ],
    ]);
  }

  /// The download this role waits for: its pending model's, else one of a model made for it alone.
  (HubModel, HubDownload)? _downloadOf(HubRole r) {
    for (final m in r.models) {
      final d = downloads[m.id];
      if (d != null && (r.pending?.modelId == m.id || m.role == r.role)) return (m, d);
    }
    return null;
  }
}

/// One task: its mark and name, its load, the three model slots, a running download and an activation in progress.
class HubTaskCard extends StatelessWidget {
  const HubTaskCard({super.key, required this.role, this.download, this.actions = const AiModelsActions(), this.onOpen});

  final HubRole role;
  final (HubModel, HubDownload)? download;
  final AiModelsActions actions;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = role;
    final shared = r.mode == 'shared';
    final active = r.mode == 'off'
        ? null
        : shared
            ? (r.sharedActive == null ? null : hubRefLabel(r.sharedActive!))
            : r.active == null
                ? null
                : hubModelLabel(r.activeModel, role: r, ref: r.active);
    Widget slot(String label, KitTone? tone, String? name, {Widget? end}) => Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm - AppSpace.hair, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
          decoration: BoxDecoration(
            color: Color.alphaBlend(c.kit.track.withValues(alpha: .35), c.cardBg),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Row(children: [
            SupTag(label, tone: tone),
            AppSpace.gapSm,
            Expanded(
              child: Text(name == null ? '—' : bidiIsolate(name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
            ?end,
          ]),
        );
    final d = download;
    final pending = r.pending;
    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SupGlyph(hubRoleIcon(r.role), supRoleTone(context)),
          AppSpace.gapSm,
          Expanded(
            child: Text(hubRoleName(r.role), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
          ),
          AppSpace.gapXs,
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.chip - AppSpace.lg), child: SupTag(hubLoadText(r.limits))),
        ]),
        AppSpace.gapSm,
        slot(
          r.mode == 'off'
              ? t('متوقف', 'Off')
              : shared
                  ? t('مشترك', 'Shared')
                  : t('المُفعّل', 'Active'),
          r.mode == 'off' ? null : c.kit.ok,
          active,
        ),
        AppSpace.gapSm,
        slot(t('الاحتياطي', 'Fallback'), c.kit.accent(AppAccent.sky),
            r.fallback == null ? null : hubModelLabel(r.byId(r.fallbackId), role: r, ref: r.fallback)),
        AppSpace.gapSm,
        slot(
          t('السابق', 'Previous'),
          null,
          r.previous == null ? null : hubModelLabel(r.previousModel, role: r, ref: r.previous),
          end: r.previousId == null || actions.onRollback == null
              ? null
              : HubIconButton(
                  key: ValueKey('rollback_${r.role}'),
                  icon: Icons.history_rounded,
                  tooltip: t('رجوع', 'Roll back'),
                  plain: true,
                  onTap: () => actions.onRollback!(r),
                ),
        ),
        if (d != null) ...[
          AppSpace.gapSm,
          Row(children: [
            Expanded(
              child: Text(
                  '${d.$2.paused ? t('التنزيل متوقف', 'Paused') : t('يُنزَّل الآن', 'Downloading')}: ${bidiIsolate(hubModelLabel(d.$1, role: r))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context)),
            ),
            AppSpace.gapXs,
            Text(d.$2.fraction == null ? '' : appPercent((d.$2.fraction! * 100).floor()),
                style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          ]),
          AppSpace.gapXs,
          HubBar(value: d.$2.fraction ?? 0),
        ],
        // a download shows its own bar; every other step of an activation says what it waits for
        if (pending != null && !(pending.stage == 'downloading' && d != null)) ...[
          AppSpace.gapSm,
          _PendingStrip(role: r, actions: actions),
        ],
      ]),
    );
  }
}

/// A small bordered icon button of a model's row ([danger]: the red one, [plain]: no edge); 48 px to touch on a phone's
/// height, 34 px to look at.
class HubIconButton extends StatelessWidget {
  const HubIconButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.danger = false, this.plain = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool danger, plain;

  static const double _size = AppSpace.xl + AppSpace.hair;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = danger ? c.kit.error.ink : c.textMedium;
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppTouch.min / 2,
          child: SizedBox(
            width: _size + AppSpace.xs,
            height: plain ? _size : AppTouch.min,
            child: Center(
              child: Container(
                width: _size,
                height: _size,
                decoration: plain
                    ? null
                    : BoxDecoration(
                        color: c.cardBg,
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        border: Border.all(color: danger ? c.kit.error.color.withValues(alpha: .35) : c.divider, width: AppBorder.strong),
                      ),
                child: Icon(icon, size: AppIconSize.sm, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tasks tab's side card: disk, memory and processor of the model server as bars, and "Use the recommended models".
class HubServerCard extends StatelessWidget {
  const HubServerCard({super.key, required this.system, this.onApplyDefaults});

  final HubSystem? system;
  final VoidCallback? onApplyDefaults;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = system;
    Widget bar(String label, String value, double? used, KitTone? tone) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.md - AppSpace.hair),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(label, style: AppType.bodyStrong(context)),
              AppSpace.gapXs,
              Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: AppType.meta(context))),
            ]),
            if (used != null) ...[
              AppSpace.gapXs,
              HubBar(value: used, tone: tone),
            ],
          ]),
        );
    double? share(int? free, int? total) => free == null || total == null || total <= 0 ? null : 1 - free / total;
    String gb(int mb) => appNumber(mb / 1000, decimals: mb < 100000 && mb % 1000 != 0 ? 1 : 0);
    String of(int? free, int? total) => free == null
        ? '—'
        : total == null
            ? t('${hubMb(free)} متاحة', '${hubMb(free)} free')
            : t('${gb(total - free)} من ${gb(total)} GB', '${gb(total - free)} of ${gb(total)} GB');
    final cpu = s?.cpuPct;
    return AppCard(
      padding: const EdgeInsets.all(SupPanel.pad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(t('الخادم', 'Server'), style: AppType.section(context)),
        AppSpace.gapSm,
        bar(t('القرص', 'Disk'), of(s?.diskFreeMb, s?.diskTotalMb), share(s?.diskFreeMb, s?.diskTotalMb), null),
        bar(t('الذاكرة', 'Memory'), of(s?.ramAvailableMb, s?.ramTotalMb), share(s?.ramAvailableMb, s?.ramTotalMb), c.kit.accent(AppAccent.sky)),
        if (s?.cpuCount != null)
          bar(
            t('المعالج', 'Processor'),
            [
              countText(s!.cpuCount!,
                  ar1: 'نواة واحدة', ar2: 'نواتان', arFew: '{n} أنوية', arMany: '{n} نواة', en1: '1 core', en: '{n} cores'),
              if (cpu != null) t('ضغط ${appPercent(cpu)}', '${appPercent(cpu)} busy'),
            ].join(t('، ', ', ')),
            cpu == null ? null : cpu / 100,
            c.kit.ok,
          ),
        if (onApplyDefaults != null)
          AppButton.secondary(
            key: const ValueKey('server_apply_defaults'),
            icon: Icons.check_rounded,
            label: t('استخدام النماذج الموصى بها', 'Use the recommended models'),
            size: AppButtonSize.sm,
            expand: true,
            onPressed: onApplyDefaults,
          ),
      ]),
    );
  }
}

/// The models tab: every model on the hub once, its size, source, status and last test, with its next step (Activate,
/// Download, Pause), the health test and Delete; a bordered card per model on a phone.
class AiModelsFlatList extends StatelessWidget {
  const AiModelsFlatList({super.key, required this.overview, this.downloads = const {}, this.busy = const {}, this.actions = const AiModelsActions()});

  final HubOverview overview;
  final Map<int, HubDownload> downloads;
  final Set<int> busy;
  final AiModelsActions actions;

  String _status(HubRole r, HubModel m) {
    final d = downloads[m.id];
    if (d != null) return d.paused ? 'paused' : 'downloading';
    if (overview.roles.any((x) => x.activeId == m.id)) return 'active';
    if (m.isFallback || overview.roles.any((x) => x.fallbackId == m.id)) return 'fallback';
    return r.statusOf(m);
  }

  Widget _badge(BuildContext context, HubRole r, HubModel m) {
    final k = context.colors.kit;
    final st = _status(r, m);
    final f = downloads[m.id]?.fraction;
    final label = switch (st) {
      'downloading' => t('يُنزَّل', 'Downloading'),
      'fallback' => t('احتياطي', 'Fallback'),
      _ => hubStatusLabel(st),
    };
    return SupTag(
      [label, if (f != null) appPercent((f * 100).floor())].join(' '),
      tone: switch (st) {
        'active' => k.ok,
        'fallback' => k.accent(AppAccent.sky),
        'downloading' || 'paused' => k.warn,
        'failed' => k.error,
        _ => null,
      },
    );
  }

  static String _source(HubModel m) => m.recommendedFor.isNotEmpty
      ? t('موصى به', 'Recommended')
      : m.source == 'ollama'
          ? t('مضاف بالاسم', 'Added by name')
          : hubSourceLabel(m.source);

  static String _test(HubModel m) {
    final x = m.lastTest;
    if (x == null) return '—';
    final ok = x.ok ? t('سليم', 'Healthy') : t('لم ينجح', 'Failed');
    return x.at == null ? ok : '$ok${t('، ', ', ')}${hubDay(x.at!)}';
  }

  Widget _acts(BuildContext context, HubRole r, HubModel m) {
    final x = _RowActions(r, m, downloads[m.id], actions, busy.contains(m.id));
    final p = x.primary;
    final d = x.d;
    // in use: deleting it is the server's to refuse, with its own words
    final rest = x.menu.where((e) => e.$1 == 'fallback' || e.$1 == 'activate').toList();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (x.busy)
        const SizedBox(
            width: AppTouch.min,
            height: AppTouch.min,
            child: Center(child: SizedBox(width: AppIconSize.md, height: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: AppBorder.focus))))
      else if (p != null && d == null && !x.activeAnywhere(overview))
        Flexible(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpace.hair),
            child: AppButton.secondary(key: ValueKey('flat_${p.$4}'), label: p.$1, size: AppButtonSize.sm, onPressed: p.$3),
          ),
        )
      else if (p != null && d != null)
        HubIconButton(key: ValueKey('flat_${p.$4}'), icon: p.$2, tooltip: p.$1, onTap: p.$3),
      if (d != null && actions.onCancelDownload != null)
        HubIconButton(
            icon: Icons.close_rounded, tooltip: t('إلغاء التنزيل', 'Cancel download'), danger: true, onTap: () => actions.onCancelDownload!(d)),
      if (d == null && m.onDisk && actions.onTest != null)
        HubIconButton(icon: Icons.shield_outlined, tooltip: t('اختبار السلامة', 'Run health test'), onTap: () => actions.onTest!(m)),
      if (d == null && m.onDisk && actions.onDelete != null)
        HubIconButton(icon: Icons.delete_outline_rounded, tooltip: t('حذف', 'Delete'), danger: true, onTap: () => actions.onDelete!(m)),
      if (rest.isNotEmpty)
        PopupMenuButton<String>(
          tooltip: t('المزيد', 'More'),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: context.colors.textMedium),
          onSelected: x.run,
          itemBuilder: (_) => [for (final e in rest) PopupMenuItem(value: e.$1, child: Text(e.$2))],
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // each model once, with the first role that lists it
    final rows = <int, (HubRole, HubModel)>{};
    for (final r in overview.roles) {
      for (final m in r.models) {
        rows.putIfAbsent(m.id, () => (r, m));
      }
    }
    if (rows.isEmpty) return AppEmpty(icon: Icons.memory_rounded, title: t('لا نماذج بعد', 'No models yet'));
    final list = rows.values.toList();
    final name = AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700);
    final cellText = AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w500);

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < AppWidth.reading.max) {
          Widget line(String label, Widget value, {bool last = false}) => Column(children: [
                const SupDashedLine(),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSpace.xl),
                  child: Row(children: [
                    Text(label, style: AppType.meta(context)),
                    AppSpace.gapSm,
                    Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: value)),
                  ]),
                ),
              ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, (r, m)) in list.indexed) ...[
              if (i > 0) AppSpace.gapSm,
              Container(
                key: ValueKey('flat_row_${m.id}'),
                padding: const EdgeInsets.fromLTRB(AppSpace.md - AppSpace.hair, AppSpace.xs, AppSpace.md - AppSpace.hair, AppSpace.xxs),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: c.divider, width: AppBorder.strong),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: AppSpace.xl),
                        child: Align(
                          widthFactor: 1,
                          heightFactor: 1,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(bidiIsolate(m.name), maxLines: 2, overflow: TextOverflow.ellipsis, style: name),
                        ),
                      ),
                      _acts(context, r, m),
                    ],
                  ),
                  line(t('الحجم', 'Size'), Text(hubSizeUnit(hubBytes(m.sizeBytes)), style: cellText)),
                  line(t('المصدر', 'Source'), Text(_source(m), maxLines: 1, overflow: TextOverflow.ellipsis, style: cellText)),
                  line(t('الحالة', 'Status'), _badge(context, r, m)),
                  line(t('آخر اختبار', 'Last test'), Text(_test(m), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                ]),
              ),
            ],
          ]);
        }
        Widget head(String s) =>
            Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600));
        const flex = [27, 11, 14, 14, 16];
        Widget cell(int i, Widget w) =>
            Expanded(flex: flex[i], child: Padding(padding: const EdgeInsetsDirectional.only(end: AppSpace.sm), child: w));
        const endWidth = AppWidth.chip + AppSpace.xxl;
        const side = EdgeInsetsDirectional.only(start: AppSpace.sm, end: AppSpace.xs);
        final edge = Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: side.add(const EdgeInsets.symmetric(vertical: AppSpace.sm)),
            decoration: BoxDecoration(border: edge),
            child: Row(children: [
              cell(0, head(t('النموذج', 'Model'))),
              cell(1, head(t('الحجم', 'Size'))),
              cell(2, head(t('المصدر', 'Source'))),
              cell(3, head(t('الحالة', 'Status'))),
              cell(4, head(t('آخر اختبار', 'Last test'))),
              const SizedBox(width: endWidth),
            ]),
          ),
          for (final (r, m) in list)
            Container(
              key: ValueKey('flat_row_${m.id}'),
              padding: side.add(const EdgeInsets.symmetric(vertical: AppSpace.xxs)),
              decoration: BoxDecoration(border: edge),
              child: Row(children: [
                cell(0, Text(bidiIsolate(m.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: name)),
                cell(1, Text(hubSizeUnit(hubBytes(m.sizeBytes)), maxLines: 1, style: cellText)),
                cell(2, Text(_source(m), maxLines: 1, overflow: TextOverflow.ellipsis, style: cellText)),
                cell(3, Align(alignment: AlignmentDirectional.centerStart, child: _badge(context, r, m))),
                cell(4, Text(_test(m), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                SizedBox(width: endWidth, child: Align(alignment: AlignmentDirectional.centerEnd, child: _acts(context, r, m))),
              ]),
            ),
        ]);
      }),
    );
  }
}

/// The change log: when, what changed and who did it; dashed lines between the rows. [trailing] sits at the end of the
/// title (the task filter).
class AiModelsHistory extends StatelessWidget {
  const AiModelsHistory({super.key, required this.audit, this.overview, this.me, this.trailing});

  final List<HubAudit> audit;
  final HubOverview? overview;
  final int? me;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SupPanel(title: t('سجل التغييرات', 'Change log'), trailing: trailing, children: [
      if (audit.isEmpty)
        AppEmpty(icon: Icons.history_rounded, title: t('لا تغييرات بعد', 'No changes yet'))
      else
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, a) in audit.indexed) ...[
            if (i > 0) const SupDashedLine(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: AppSpace.xxxl + AppSpace.md,
                  child: Text(a.at == null ? '' : _when(a.at!), maxLines: 2, style: AppType.meta(context)),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_title(a), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                    if (_more(a) case final more when more.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.hair),
                      Text(more, style: AppType.meta(context).copyWith(color: c.textMedium)),
                    ],
                    const SizedBox(height: AppSpace.hair),
                    Text(a.actorName ?? hubActor(a.actor, me), style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ],
        ]),
    ]);
  }

  /// Today and yesterday with the time, an older day alone.
  String _when(DateTime at) {
    final d = hubDay(at);
    return d == t('اليوم', 'today') || d == t('أمس', 'yesterday') ? '$d ${AppTime.time(at)}' : d;
  }

  String _ref(Object? id) {
    final m = overview?.model(id is int ? id : int.tryParse('${id ?? ''}'));
    return m == null ? (id == null ? '—' : '#$id') : hubRefLabel(m.ref);
  }

  /// The model of a row; a deleted one is gone from the library: its ref is in `old`.
  String? _model(HubAudit a) {
    if (a.modelId == null) return null;
    final old = a.old ?? const {};
    final gone = overview?.model(a.modelId) == null ? old['ref'] : null;
    return gone == null ? _ref(a.modelId) : hubRefLabel('$gone');
  }

  String _title(HubAudit a) {
    final n = a.next ?? const {}, o = a.old ?? const {};
    final role = a.role == null ? null : hubRoleName(a.role!);
    String name(Object v) => bidiIsolate(hubRefLabel('$v'));
    final now = n['ref'] ?? n['active'], was = o['ref'] ?? o['active'];
    if (const {'activate', 'seed_active', 'rollback'}.contains(a.action) && role != null && (now != null || a.modelId != null)) {
      final to = now == null ? bidiIsolate(_model(a)!) : name(now);
      final from = was == null || was == now ? null : name(was);
      return a.action == 'rollback'
          ? t('رجوع «$role» إلى $to${from == null ? '' : ' بدل $from'}', '$role rolled back to $to${from == null ? '' : ' from $from'}')
          : t('تفعيل $to لمهمة «$role»${from == null ? '' : ' بدل $from'}', '$to activated for $role${from == null ? '' : ' instead of $from'}');
    }
    if (a.action == 'set_fallback' && role != null) {
      return n['fallback_id'] == null
          ? t('إزالة النموذج الاحتياطي لمهمة «$role»', 'Fallback of $role removed')
          : t('${bidiIsolate(_ref(n['fallback_id']))} احتياطي لمهمة «$role»', '${bidiIsolate(_ref(n['fallback_id']))} set as the fallback of $role');
    }
    final model = _model(a);
    return [hubAuditAction(a.action), if (model != null) bidiIsolate(model) else ?role].join(': ');
  }

  /// What the title leaves out: the limits that changed, why a test failed, the room a delete gave back.
  String _more(HubAudit a) {
    final n = a.next ?? const {}, o = a.old ?? const {};
    final change = switch (a.action) {
      'set_limits' => [
          for (final e in n.entries)
            if (!e.key.startsWith('_') && o[e.key] != e.value) '${hubLimitName(e.key)}: ${_value(o[e.key])} $dirArrow ${_value(e.value)}',
        ].join(t('، ', ', ')),
      'health_test' => n['ok'] == true ? t('نجح', 'passed') : '${t('لم ينجح', 'failed')}${n['error'] == null ? '' : ': ${bidiIsolate('${n['error']}')}'}',
      'delete' => n['freed_bytes'] is num ? t('حُرّر ${hubBytes((n['freed_bytes'] as num).toInt())}', 'freed ${hubBytes((n['freed_bytes'] as num).toInt())}') : null,
      'fallback' => '${o['active'] ?? ''} $dirArrow ${n['served_by'] ?? ''}',
      _ => null,
    };
    return [if (change != null && change.isNotEmpty) change, ?a.detail].join(' · ');
  }

  static String _value(Object? v) => v == null ? '—' : v is num ? appNumber(v) : hubPriorityLabel('$v');
}
