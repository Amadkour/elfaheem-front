// lib/features/org/govorg/go_slc_admin_pages.dart — gov-org Phase 11 admin screens over the existing B9 routes:
// the staff activities board (create, then submit / approve / open / held / close / cancel, one next step per
// status), the crisis risk register (list, 5x5 matrix, add) and the drill log (list, record). The server decides who
// may do what; job postings and surveys have no route yet, so they have no screen here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show askText;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_models.dart' show gs;
import 'go_requests_pages.dart' show goDate;
import 'go_slc_api.dart';
import 'go_slc_models.dart';
import 'go_slc_pages.dart' show slcCommittee;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

/// The next step the server accepts for an event in [status] (SLC event flow), or none.
List<String> slcNextEventSteps(GoSlcEvent e) => switch (e.status) {
      'draft' => const ['submit', 'cancel'],
      'review' => const ['approve', 'cancel'],
      'approved' => const ['open', 'cancel'],
      'open_for_signup' => const ['held', 'cancel'],
      'held' => const ['close'],
      _ => const <String>[],
    };

// ═════ activities board (staff) ═════

class GoEventsAdminBody extends StatelessWidget {
  const GoEventsAdminBody({super.key, required this.events, this.onCreate, this.onStep});

  final List<GoSlcEvent> events;
  final VoidCallback? onCreate;
  final void Function(GoSlcEvent e, String step)? onStep;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onCreate != null) ...[
          AppButton(label: gs('slc_event_new'), icon: Icons.add_rounded, onPressed: onCreate),
          _gap,
        ],
        if (events.isEmpty) AppEmpty(icon: Icons.celebration_rounded, title: gs('slc_events_none')),
        for (final e in events)
          _card([
            Text(e.title, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: e.statusAr.isEmpty ? e.status : e.statusAr, tone: e.open ? AppTone.success : AppTone.neutral, dense: true),
              if (e.committee != null) AppStatusBadge(label: slcCommittee(e.committee!), dense: true),
              if (e.startsAt != null) AppStatusBadge(label: goDate(e.startsAt), dense: true),
              if (e.capacity != null) AppStatusBadge(label: gs('slc_seats_n').replaceAll('{n}', '${e.signed}').replaceAll('{m}', '${e.capacity}'), dense: true),
            ]),
            if (e.venue != null) ...[_gap, Text(e.venue!, style: AppType.meta(context))],
            if (e.status == 'approved' && e.blockers.isNotEmpty) ...[
              _gap,
              GoNoticeLine(tone: AppTone.warning, icon: Icons.lock_clock_rounded, message: '${gs('slc_blocked')} ${e.blockers.join('، ')}'),
            ],
            if (onStep != null && slcNextEventSteps(e).isNotEmpty) ...[
              _gap,
              _chips([
                for (final s in slcNextEventSteps(e))
                  AppButton(
                    label: _l('slc_step_$s', s),
                    variant: s == 'cancel' ? AppButtonVariant.danger : (s == slcNextEventSteps(e).first ? AppButtonVariant.primary : AppButtonVariant.secondary),
                    onPressed: () => onStep!(e, s),
                  ),
              ]),
            ],
          ]),
      ]);
}

class GoEventsAdminPage extends StatelessWidget {
  const GoEventsAdminPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_events_admin'),
      child: GoLoader<(List<GoSlcEvent>, bool)>(
        load: api.events,
        builder: (context, d, reload) => GoEventsAdminBody(
          events: d.$1,
          onCreate: d.$2
              ? () async {
                  final title = await askText(context, title: gs('slc_event_title'));
                  if (title == null || title.trim().isEmpty) return;
                  if ((await orgCall(() => api.createEvent({'title': title.trim()}), ok: gs('saved'))).ok) await reload();
                }
              : null,
          onStep: d.$2
              ? (e, s) async {
                  if (s == 'cancel' && !await appConfirm(context, message: gs('slc_event_cancel_q'), danger: true)) return;
                  Map<String, dynamic> body = const {};
                  if (s == 'close') {
                    if (!context.mounted) return;
                    final r = await askText(context, title: gs('slc_event_report'), multiline: true);
                    if (r == null || r.trim().isEmpty) return;
                    body = {'report': r.trim(), 'settled': true};
                  }
                  if ((await orgCall(() => api.eventAction(e.id, s, body), ok: gs('saved'))).ok) await reload();
                }
              : null,
        ),
      ),
    );
  }
}

// ═════ risk register ═════

/// The 5x5 matrix as small cells (rows = likelihood, columns = impact); a darker cell holds more risks.
class GoRiskMatrix extends StatelessWidget {
  const GoRiskMatrix({super.key, required this.matrix});

  final List<List<int>> matrix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = matrix.length - 1; i >= 0; i--)
        Row(children: [
          for (var j = 0; j < matrix[i].length; j++)
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(AppSpace.xxs),
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                decoration: BoxDecoration(
                  color: matrix[i][j] == 0 ? c.cardBg2 : ((i + 1) * (j + 1) >= 15 ? c.danger : ((i + 1) * (j + 1) >= 8 ? c.warning : c.success)).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Center(child: Text('${matrix[i][j]}', style: AppType.meta(context))),
              ),
            ),
        ]),
    ]);
  }
}

class GoRisksBody extends StatelessWidget {
  const GoRisksBody({super.key, required this.data, this.onAdd});

  final GoSlcRisks data;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[
          AppButton(label: gs('slc_risk_new'), icon: Icons.add_rounded, onPressed: onAdd),
          _gap,
        ],
        if (data.risks.isEmpty) AppEmpty(icon: Icons.shield_outlined, title: gs('slc_risks_none')),
        if (data.matrix.isNotEmpty && data.risks.isNotEmpty) GoSection(title: gs('slc_risk_matrix'), child: GoRiskMatrix(matrix: data.matrix)),
        for (final r in data.risks)
          _card([
            Text(r.hazard, style: AppType.bodyStrong(context)),
            if (r.location != null) Text(r.location!, style: AppType.meta(context)),
            _gap,
            _chips([
              AppStatusBadge(label: gs('slc_risk_score').replaceAll('{n}', '${r.score}'), tone: r.score >= 15 ? AppTone.danger : (r.score >= 8 ? AppTone.warning : AppTone.success), dense: true),
              AppStatusBadge(label: gs('slc_risk_lik').replaceAll('{n}', '${r.likelihood}'), dense: true),
              AppStatusBadge(label: gs('slc_risk_imp').replaceAll('{n}', '${r.impact}'), dense: true),
              if (r.reviewOn != null) AppStatusBadge(label: gs('slc_risk_review').replaceAll('{d}', goDate(r.reviewOn)), tone: AppTone.info, dense: true),
            ]),
          ]),
      ]);
}

class GoRisksPage extends StatelessWidget {
  const GoRisksPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_risks'),
      child: GoLoader<GoSlcRisks>(
        load: api.risks,
        builder: (context, d, reload) => GoRisksBody(
          data: d,
          onAdd: () async {
            final hazard = await askText(context, title: gs('slc_risk_hazard'));
            if (hazard == null || hazard.trim().isEmpty || !context.mounted) return;
            final lik = int.tryParse(await askText(context, title: gs('slc_risk_lik_q')) ?? '');
            if (lik == null || lik < 1 || lik > 5 || !context.mounted) return;
            final imp = int.tryParse(await askText(context, title: gs('slc_risk_imp_q')) ?? '');
            if (imp == null || imp < 1 || imp > 5) return;
            if ((await orgCall(() => api.saveRisk({'hazard': hazard.trim(), 'likelihood': lik, 'impact': imp}), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ drills ═════

class GoDrillsBody extends StatelessWidget {
  const GoDrillsBody({super.key, required this.drills, this.onAdd});

  final List<GoSlcDrill> drills;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[
          AppButton(label: gs('slc_drill_new'), icon: Icons.add_rounded, onPressed: onAdd),
          _gap,
        ],
        if (drills.isEmpty) AppEmpty(icon: Icons.directions_run_rounded, title: gs('slc_drills_none')),
        for (final d in drills)
          _card([
            Text(goDate(d.on), style: AppType.bodyStrong(context)),
            if (d.details != null && d.details!.isNotEmpty) ...[_gap, Text(d.details!, style: AppType.body(context))],
          ]),
      ]);
}

class GoDrillsPage extends StatelessWidget {
  const GoDrillsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_drills'),
      child: GoLoader<List<GoSlcDrill>>(
        load: api.drills,
        builder: (context, d, reload) => GoDrillsBody(
          drills: d,
          onAdd: () async {
            final t = await askText(context, title: gs('slc_drill_details'), multiline: true);
            if (t == null || t.trim().isEmpty) return;
            if ((await orgCall(() => api.saveDrill({'details': t.trim()}), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}
