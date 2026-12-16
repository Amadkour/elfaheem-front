// lib/features/org/govorg/timetable/go_tt_findings.dart — the conflicts drawer «الملاحظات» (plan §4.5, TT-F06).
// Two groups: «يجب حلُّها» (hard) and «يُستحسن مراجعتها» (soft). Each line is one sentence with up to three ready fixes
// from POST /fixes; a button applies the server's ops through the controller and the finding goes away. The body takes
// plain values (findings + callbacks), so the layout tests need no controller.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show t;
import '../../org_v3.dart' show orgErrorText;
import 'go_tt_api.dart';
import 'go_tt_controller.dart';
import 'go_tt_models.dart';

String _s(String key, String ar, String en) {
  final v = translate(key);
  return v == key ? t(ar, en) : v;
}

/// Opens the drawer on top of the grid. [onRepairAll] (the build's `repair` mode, T8) shows «أصلح الكل تلقائيًا» when given.
Future<void> showGoTtFindingsDrawer(BuildContext context, GoTtController c, {Future<void> Function()? onRepairAll, void Function(GoTtFinding f)? onLocate}) =>
    showAppSheet<void>(context, (_) => GoTtFindingsPanel(controller: c, onRepairAll: onRepairAll, onLocate: onLocate));

/// The drawer bound to the grid's controller: loads fixes on demand and applies one.
class GoTtFindingsPanel extends StatelessWidget {
  const GoTtFindingsPanel({super.key, required this.controller, this.onRepairAll, this.onLocate});

  final GoTtController controller;
  final Future<void> Function()? onRepairAll;
  final void Function(GoTtFinding f)? onLocate;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final b = controller.board;
          return GoTtFindingsBody(
            findings: b?.findings ?? const [],
            unplaced: b?.unplaced ?? 0,
            busy: controller.busy,
            canEdit: (b?.canEdit ?? false) && (b?.isDraft ?? false),
            notice: controller.notice,
            noticeIsError: controller.noticeIsError,
            loadFixes: (f) => controller.api.fixes(controller.versionId, f),
            onApply: (fix) async {
              await controller.applyFix(fix);
            },
            onRepairAll: onRepairAll,
            onLocate: onLocate,
          );
        },
      );
}

class GoTtFindingsBody extends StatelessWidget {
  const GoTtFindingsBody({
    super.key,
    required this.findings,
    this.unplaced = 0,
    this.busy = false,
    this.canEdit = true,
    this.notice,
    this.noticeIsError = false,
    this.loadFixes,
    this.onApply,
    this.onRepairAll,
    this.onLocate,
    this.highlight,
  });

  final List<GoTtFinding> findings;
  final int unplaced;
  final bool busy;
  final bool canEdit;
  final String? notice;
  final bool noticeIsError;
  final Future<List<GoTtFix>> Function(GoTtFinding f)? loadFixes;
  final Future<void> Function(GoTtFix fix)? onApply;
  final Future<void> Function()? onRepairAll;
  final void Function(GoTtFinding f)? onLocate;

  /// The finding the publish page linked to (matched by code + keys): drawn with a brand outline.
  final GoTtFinding? highlight;

  @override
  Widget build(BuildContext context) {
    final hard = [for (final f in findings) if (f.hard) f];
    final soft = [for (final f in findings) if (!f.hard) f];
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        Semantics(header: true, child: Text(_s('gov_tt_find_title', 'الملاحظات', 'Findings'), style: AppType.pageTitle(context))),
        const SizedBox(height: AppSpace.xs),
        if (notice != null && notice!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppStatusBadge(label: notice!, tone: noticeIsError ? AppTone.danger : AppTone.info, icon: noticeIsError ? Icons.error_outline_rounded : Icons.info_outline_rounded),
          ),
        if (findings.isEmpty && unplaced == 0)
          AppEmpty(icon: Icons.check_circle_outline_rounded, title: _s('gov_tt_find_none_title', 'لا توجد ملاحظات', 'No findings'), message: _s('gov_tt_find_none_body', 'الجدول سليم ويمكن إرساله للمراجعة.', 'The timetable is clean and can go to review.'))
        else ...[
          if (onRepairAll != null && canEdit && hard.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: AppButton.secondary(label: _s('gov_tt_find_repair_all', 'أصلح الكل تلقائيًا', 'Fix all automatically'), icon: Icons.auto_fix_high_rounded, onPressed: busy ? null : () => onRepairAll!(), expand: true),
            ),
          if (unplaced > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: AppStatusBadge(label: _s('gov_tt_find_unplaced', 'لقاءات بلا موعد: ', 'Unplaced meetings: ') + '$unplaced', tone: AppTone.warning, icon: Icons.event_busy_rounded),
            ),
          if (hard.isNotEmpty) ..._group(context, _s('gov_tt_find_hard', 'يجب حلُّها', 'Must be fixed'), AppTone.danger, hard),
          if (soft.isNotEmpty) ..._group(context, _s('gov_tt_find_soft', 'يُستحسن مراجعتها', 'Worth reviewing'), AppTone.warning, soft),
        ],
      ],
    );
  }

  List<Widget> _group(BuildContext context, String title, AppTone tone, List<GoTtFinding> items) => [
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xs),
          child: Row(children: [
            Expanded(child: Semantics(header: true, child: Text(title, style: AppType.section(context)))),
            AppStatusBadge(label: '${items.length}', tone: tone, dense: true),
          ]),
        ),
        for (final f in items)
          GoTtFindingTile(
            key: ValueKey('gov_tt_finding_${f.code}_${f.keys.join(',')}'),
            finding: f,
            enabled: canEdit && !busy,
            loadFixes: loadFixes,
            onApply: onApply,
            onLocate: onLocate,
            highlighted: highlight != null && highlight!.code == f.code && highlight!.keys.join(',') == f.keys.join(','),
          ),
      ];
}

/// One finding: the sentence, a locate link and up to three fix buttons (embedded in the finding or loaded on demand).
class GoTtFindingTile extends StatefulWidget {
  const GoTtFindingTile({super.key, required this.finding, this.enabled = true, this.loadFixes, this.onApply, this.onLocate, this.highlighted = false});

  final GoTtFinding finding;
  final bool enabled;
  final Future<List<GoTtFix>> Function(GoTtFinding f)? loadFixes;
  final Future<void> Function(GoTtFix fix)? onApply;
  final void Function(GoTtFinding f)? onLocate;
  final bool highlighted;

  @override
  State<GoTtFindingTile> createState() => _TileState();
}

class _TileState extends State<GoTtFindingTile> {
  List<GoTtFix>? _fixes;
  bool _loading = false;
  String? _error;

  List<GoTtFix> get _shown => _fixes ?? widget.finding.fixes;

  Future<void> _load() async {
    if (widget.loadFixes == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.loadFixes!(widget.finding);
      if (mounted) setState(() => _fixes = r);
    } on Object catch (e) {
      if (mounted) setState(() => _error = orgErrorText(ApiException.from(e)));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.finding;
    final c = context.colors;
    final fixes = _shown.take(3).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(f.hard ? Icons.error_outline_rounded : Icons.warning_amber_rounded, size: AppIconSize.md, color: f.hard ? c.danger : c.warning),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(f.text.isEmpty ? f.code : f.text, style: widget.highlighted ? AppType.bodyStrong(context) : AppType.body(context))),
          ]),
          if (f.dates != null && f.dates!.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(f.dates!.take(4).join(' · '), style: AppType.meta(context))),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final fix in fixes)
              AppButton.secondary(
                key: ValueKey('gov_tt_fix_${fix.kind}_${fix.label}'),
                label: fix.label.isEmpty ? fix.kind : fix.label,
                size: AppButtonSize.sm,
                onPressed: widget.enabled && widget.onApply != null ? () => widget.onApply!(fix) : null,
              ),
            if (fixes.isEmpty && widget.loadFixes != null && f.hard)
              AppButton.tonal(label: _s('gov_tt_find_suggest', 'اقتراح حلول', 'Suggest fixes'), icon: Icons.lightbulb_outline_rounded, size: AppButtonSize.sm, busy: _loading, onPressed: widget.enabled && !_loading ? _load : null),
            if (widget.onLocate != null && f.keys.isNotEmpty)
              AppButton.tonal(label: _s('gov_tt_find_locate', 'عرض على الجدول', 'Show on grid'), icon: Icons.my_location_rounded, size: AppButtonSize.sm, onPressed: () => widget.onLocate!(f)),
          ]),
          if (_fixes != null && _fixes!.isEmpty && !_loading)
            Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(_s('gov_tt_find_no_fix', 'لا يوجد حل دون تغيير البيانات.', 'No fix without changing the data.'), style: AppType.meta(context))),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text(_error!, style: AppType.meta(context).copyWith(color: c.danger))),
        ]),
      ),
    );
  }
}
