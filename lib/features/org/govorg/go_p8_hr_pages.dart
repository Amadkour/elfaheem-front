// lib/features/org/govorg/go_p8_hr_pages.dart — gov-org Phase 8 screens added to the staff hub (B1): career decisions
// (append-only, a correction supersedes), the promotion case with its stages, performance reports, and the unit's
// monthly attendance sheet. The server decides who may do what (HR-R10, R25, R37); every body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_common.dart';
import 'go_hr_api.dart';
import 'go_models.dart';
import 'go_p8_form.dart';
import 'go_p8_models.dart';
import 'go_requests_pages.dart' show goDate;
import 'go_acad_pages.dart' show GoNoticeLine;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(onTap: onTap, padding: const EdgeInsets.all(AppSpace.md), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

Widget _add(String label, VoidCallback onTap) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton(label: label, variant: AppButtonVariant.secondary, onPressed: onTap),
    );

String _k(String prefix, String v) {
  final s = gs('${prefix}_$v');
  return s == 'gov.${prefix}_$v' ? v : s;
}

String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ═════ career decisions ═════

const decisionKinds = ['appointment', 'confirmation', 'promotion', 'transfer', 'assignment', 'secondment', 'leave', 'increment', 'sanction', 'emeritus', 'end', 'status'];

class GoDecisionsBody extends StatelessWidget {
  const GoDecisionsBody({super.key, required this.decisions, this.onAdd, this.onCorrect});

  final List<GoDecision> decisions;
  final VoidCallback? onAdd;
  final void Function(GoDecision d)? onCorrect;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[_add(gs('p8_dec_add'), onAdd!), _gap],
        if (decisions.isEmpty) AppEmpty(icon: Icons.gavel_rounded, title: gs('p8_dec_none')),
        for (final d in decisions)
          _card([
            Text('${_k('p8_dk', d.kind)} · ${gs('hr_dec_no')} ${d.number}', style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              if (d.issuedOn != null) AppStatusBadge(label: goDate(d.issuedOn), dense: true),
              if (d.superseded) AppStatusBadge(label: gs('p8_dec_superseded'), tone: AppTone.neutral, dense: true),
              if (d.supersedesId != null) AppStatusBadge(label: gs('p8_dec_correction'), tone: AppTone.info, dense: true),
            ]),
            if (d.persons.isNotEmpty) ...[_gap, Text(d.persons.join(' · '), style: AppType.meta(context))],
            if (d.authority != null && d.authority!.isNotEmpty) Text(d.authority!, style: AppType.meta(context)),
            if (onCorrect != null && !d.superseded) ...[
              _gap,
              Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('p8_dec_correct'), size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: () => onCorrect!(d))),
            ],
          ]),
      ]);
}

class GoDecisionsPage extends StatelessWidget {
  const GoDecisionsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoHrApi(orgId);
    return OrgPushedPage(
      title: gs('p8_dec_title'),
      child: GoLoader<List<GoDecision>>(
        load: api.decisions,
        builder: (context, ds, reload) => GoDecisionsBody(
          decisions: ds,
          onAdd: () async {
            final p = await pickGovPerson(context, orgId, title: gs('p8_dec_who'));
            if (p == null || !context.mounted) return;
            final v = await goForm(context, title: p.name, fields: [
              GoField('kind', gs('p8_dec_kind'), kind: GoFieldKind.choice, required: true, options: [for (final k in decisionKinds) (value: k, label: _k('p8_dk', k))]),
              GoField('number', gs('p8_dec_number'), required: true),
              GoField('issued_on', gs('p8_dec_issued_on'), kind: GoFieldKind.date, required: true, initial: _iso(DateTime.now())),
              GoField('scan_url', gs('p8_dec_scan'), required: true),
              GoField('authority', gs('p8_dec_authority')),
              GoField('effective_on', gs('p8_dec_effective_on'), kind: GoFieldKind.date),
            ]);
            if (v == null) return;
            final body = {...v, 'person_ids': [p.id], if (v['effective_on'] == '') 'effective_on': null};
            if ((await orgCall(() => api.addDecision(body), ok: gs('saved'))).ok) await reload();
          },
          onCorrect: (d) async {
            final v = await goForm(context, title: gs('p8_dec_correct'), subtitle: '${gs('hr_dec_no')} ${d.number}', fields: [
              GoField('number', gs('p8_dec_number'), required: true, initial: d.number),
              GoField('issued_on', gs('p8_dec_issued_on'), kind: GoFieldKind.date, required: true, initial: d.issuedOn),
              GoField('scan_url', gs('p8_dec_scan'), required: true, initial: d.scanUrl),
            ]);
            if (v == null) return;
            if ((await orgCall(() => api.correctDecision(d.id, v), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ promotion ═════

class GoPromotionBody extends StatelessWidget {
  const GoPromotionBody({super.key, required this.promotion, this.onResearch, this.onMove});

  final GoPromotion promotion;
  final VoidCallback? onResearch;
  final void Function(String to)? onMove;

  @override
  Widget build(BuildContext context) {
    final p = promotion;
    return ListView(padding: _pad, children: [
      _card([
        Text('${gs('p8_promo_to')} ${p.targetAr}', style: AppType.bodyStrong(context)),
        _gap,
        _chips([
          AppStatusBadge(label: p.statusAr.isEmpty ? p.status : p.statusAr, tone: p.status == 'granted' ? AppTone.success : AppTone.brand, dense: true),
          if (p.eligibleOn != null) AppStatusBadge(label: '${gs('p8_promo_eligible')}: ${goDate(p.eligibleOn)}', dense: true),
        ]),
        if (p.ringLabel.isNotEmpty) ...[_gap, Text(p.ringLabel, style: AppType.meta(context))],
        _gap,
        Semantics(label: gs('p8_promo_complete_n').replaceAll('{n}', '${p.completeness}'), child: LinearProgressIndicator(value: p.completeness.clamp(0, 100) / 100, backgroundColor: context.colors.kit.track)),
        const SizedBox(height: AppSpace.xxs),
        Text(gs('p8_promo_complete_n').replaceAll('{n}', '${p.completeness}'), style: AppType.meta(context)),
      ]),
      if (p.status == 'preparing' && !p.canSubmit && p.blocked != null) ...[GoNoticeLine(message: p.blocked!, icon: Icons.info_outline_rounded, tone: AppTone.warning), _gap],
      GoSection(
        title: gs('p8_promo_research'),
        trailing: onResearch != null && p.status == 'preparing' ? AppButton(label: gs('p8_promo_add_research'), size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: onResearch) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.research.isEmpty) GoQuiet(gs('p8_promo_research_none')),
          for (final r in p.research) _card([Text(r, style: AppType.body(context))]),
        ]),
      ),
      if (onMove != null && p.moves.isNotEmpty)
        GoSection(
          title: gs('p8_promo_moves'),
          child: _chips([
            for (final m in p.moves)
              AppButton(
                label: _k('p8_pm', m),
                size: AppButtonSize.sm,
                variant: m == 'withdrawn' || m == 'returned' || m == 'not_qualified' ? AppButtonVariant.secondary : AppButtonVariant.primary,
                onPressed: () => onMove!(m),
              ),
          ]),
        ),
      if (p.history.isNotEmpty)
        GoSection(
          title: gs('p8_promo_history'),
          child: _card([
            for (final h in p.history) Text('${_k('p8_pm', h.status)} · ${goDate(h.on)}', style: AppType.meta(context)),
          ]),
        ),
    ]);
  }
}

/// Opens (or returns) the signed-in faculty member's own promotion case, or [caseId] for the HR desk.
class GoPromotionPage extends StatelessWidget {
  const GoPromotionPage({super.key, required this.orgId, this.caseId});

  final int orgId;
  final int? caseId;

  @override
  Widget build(BuildContext context) {
    final api = GoHrApi(orgId);
    return OrgPushedPage(
      title: gs('p8_promo_title'),
      child: GoLoader<GoPromotion>(
        load: () async {
          final p = caseId == null ? await api.openPromotion() : await api.promotion(caseId!);
          return p;
        },
        builder: (context, p, reload) => GoPromotionBody(
          promotion: p,
          onResearch: () async {
            final v = await goForm(context, title: gs('p8_promo_add_research'), fields: [
              GoField('title', gs('p8_promo_r_title'), required: true, multiline: true),
              GoField('venue', gs('p8_promo_r_venue')),
              GoField('year', gs('p8_promo_r_year'), kind: GoFieldKind.number),
              GoField('similarity', gs('p8_promo_r_similarity'), kind: GoFieldKind.number),
            ]);
            if (v == null) return;
            if ((await orgCall(() => api.promotionResearch(p.id, v), ok: gs('saved'))).ok) await reload();
          },
          onMove: (to) async {
            Map<String, dynamic> body = const {};
            if (to == 'granted' || to == 'not_qualified') {
              final v = await goForm(context, title: _k('p8_pm', to), fields: [
                GoField('number', gs('p8_dec_number'), required: true),
                GoField('issued_on', gs('p8_dec_issued_on'), kind: GoFieldKind.date, required: true, initial: _iso(DateTime.now())),
                GoField('scan_url', gs('p8_dec_scan'), required: true),
              ]);
              if (v == null) return;
              body = v;
            } else if (!await appConfirm(context, message: _k('p8_pm', to), danger: to == 'withdrawn')) {
              return;
            }
            if ((await orgCall(() => api.promotionMove(p.id, to, body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ performance reports ═════

const perfGrades = ['excellent', 'competent', 'above_average', 'average', 'weak'];

class GoPerfBody extends StatelessWidget {
  const GoPerfBody({super.key, required this.reports, this.own = true, this.onAction, this.onNew});

  final List<GoPerfReport> reports;
  final bool own;
  final void Function(GoPerfReport r, String action)? onAction;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onNew != null) ...[_add(gs('p8_perf_new'), onNew!), _gap],
        if (reports.isEmpty) AppEmpty(icon: Icons.assignment_turned_in_rounded, title: gs('p8_perf_none')),
        for (final r in reports)
          _card([
            Text('${gs('p8_perf_year')} ${r.year}${own || r.name.isEmpty ? '' : ' · ${r.name}'}', style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: _k('p8_pst', r.status), tone: r.status == 'closed' ? AppTone.neutral : AppTone.info, dense: true),
              if (r.gradeAr != null) AppStatusBadge(label: r.gradeAr!, tone: AppTone.brand, dense: true),
              if (r.daysLeft != null) AppStatusBadge(label: gs('p8_perf_days_left_n').replaceAll('{n}', '${r.daysLeft}'), tone: r.daysLeft! <= 3 ? AppTone.warning : AppTone.neutral, dense: true),
            ]),
            if (r.interim1 != null && r.interim1!.isNotEmpty) ...[_gap, Text('${gs('p8_perf_interim')} 1: ${r.interim1}', style: AppType.meta(context))],
            if (r.interim2 != null && r.interim2!.isNotEmpty) Text('${gs('p8_perf_interim')} 2: ${r.interim2}', style: AppType.meta(context)),
            if (onAction != null && r.actions(own: own).isNotEmpty) ...[
              _gap,
              _chips([for (final a in r.actions(own: own)) AppButton(label: _k('p8_pa', a), size: AppButtonSize.sm, onPressed: () => onAction!(r, a))]),
            ],
          ]),
      ]);
}

/// [userId] null = the signed-in employee's own reports; set = a report desk for that employee (HR or direct head).
class GoPerfPage extends StatelessWidget {
  const GoPerfPage({super.key, required this.orgId, this.userId});

  final int orgId;
  final int? userId;

  @override
  Widget build(BuildContext context) {
    final api = GoHrApi(orgId);
    return OrgPushedPage(
      title: gs('p8_perf_title'),
      child: GoLoader<List<GoPerfReport>>(
        load: () => api.perf(userId: userId),
        builder: (context, rs, reload) => GoPerfBody(
          reports: rs,
          own: userId == null,
          onNew: userId == null ? null : () async {
            final v = await goForm(context, title: gs('p8_perf_new'), fields: [GoField('year', gs('p8_perf_year'), kind: GoFieldKind.number, required: true, initial: '${DateTime.now().year}')]);
            if (v == null) return;
            if ((await orgCall(() => api.newPerf(userId!, (v['year'] as num).toInt()), ok: gs('saved'))).ok) await reload();
          },
          onAction: (r, a) async {
            Map<String, dynamic> body = const {};
            if (a == 'interim') {
              final v = await goForm(context, title: gs('p8_perf_interim'), fields: [GoField('note', gs('p8_perf_note'), required: true, multiline: true)]);
              if (v == null) return;
              body = v;
            } else if (a == 'final' || a == 'grievance_decide') {
              final v = await goForm(context, title: _k('p8_pa', a), fields: [
                GoField('grade', gs('p8_perf_grade'), kind: GoFieldKind.choice, required: a == 'final', options: [for (final g in perfGrades) (value: g, label: _k('p8_grade', g))]),
              ]);
              if (v == null) return;
              body = {if ('${v['grade']}'.isNotEmpty) 'grade': v['grade']};
            } else if (!await appConfirm(context, message: _k('p8_pa', a))) {
              return;
            }
            if ((await orgCall(() => api.perfAction(r.id, a, body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ attendance ═════

class GoAttendanceBody extends StatelessWidget {
  const GoAttendanceBody({super.key, required this.sheet, this.onPrev, this.onNext, this.onException, this.onAction});

  final GoAttendanceSheet sheet;
  final VoidCallback? onPrev, onNext, onException;
  final void Function(String action)? onAction;

  List<String> get _actions => switch (sheet.status) {
        'open' => const ['sign'],
        'head_signed' => const ['close', 'reopen'],
        _ => const [],
      };

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card([
          Row(children: [
            IconButton(tooltip: gs('p8_prev'), onPressed: onPrev, icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: Text(sheet.month, textAlign: TextAlign.center, style: AppType.bodyStrong(context))),
            IconButton(tooltip: gs('p8_next'), onPressed: onNext, icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          _chips([AppStatusBadge(label: _k('p8_as', sheet.status), tone: sheet.status == 'unit_closed' ? AppTone.success : AppTone.info, dense: true)]),
          if (sheet.reopenReason != null && sheet.reopenReason!.isNotEmpty) ...[_gap, Text('${gs('p8_att_reopen_reason')}: ${sheet.reopenReason}', style: AppType.meta(context))],
          if (onAction != null && _actions.isNotEmpty) ...[
            _gap,
            _chips([for (final a in _actions) AppButton(label: _k('p8_aa', a), size: AppButtonSize.sm, variant: a == 'reopen' ? AppButtonVariant.secondary : AppButtonVariant.primary, onPressed: () => onAction!(a))]),
          ],
        ]),
        GoSection(
          title: gs('p8_att_exceptions'),
          trailing: onException != null && sheet.status == 'open' ? AppButton(label: gs('p8_att_add'), size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: onException) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (sheet.exceptions.isEmpty) GoQuiet(gs('p8_att_none')),
            for (final e in sheet.exceptions) _card([Text('${sheet.nameOf(e.userId)} · ${goDate(e.day)}', style: AppType.bodyStrong(context)), if (e.note.isNotEmpty) Text(e.note, style: AppType.meta(context))]),
          ]),
        ),
        if (sheet.leaves.isNotEmpty)
          GoSection(
            title: gs('p8_att_leaves'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final l in sheet.leaves) _card([Text('${l.name} · ${l.type}', style: AppType.bodyStrong(context)), Text('${goDate(l.from)} — ${goDate(l.to)}', style: AppType.meta(context))]),
            ]),
          ),
      ]);
}

class GoAttendancePage extends StatefulWidget {
  const GoAttendancePage({super.key, required this.orgId, required this.deptId});

  final int orgId, deptId;

  @override
  State<GoAttendancePage> createState() => _GoAttendancePageState();
}

class _GoAttendancePageState extends State<GoAttendancePage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  final _key = GlobalKey<GoLoaderState<GoAttendanceSheet>>();

  GoHrApi get _api => GoHrApi(widget.orgId);
  String get _m => '${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}';

  void _shift(int by) {
    setState(() => _month = DateTime(_month.year, _month.month + by));
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('p8_att_title'),
        child: GoLoader<GoAttendanceSheet>(
          key: _key,
          load: () => _api.attendance(widget.deptId, _m),
          builder: (context, s, reload) => GoAttendanceBody(
            sheet: s,
            onPrev: () => _shift(-1),
            onNext: () => _shift(1),
            onException: () async {
              final v = await goForm(context, title: gs('p8_att_add'), fields: [
                GoField('user_id', gs('p8_att_member'), kind: GoFieldKind.choice, required: true, options: [for (final m in s.members) (value: '${m.userId}', label: m.name)]),
                GoField('day', gs('p8_att_day'), kind: GoFieldKind.date, required: true, initial: '$_m-01'),
                GoField('note', gs('p8_perf_note')),
              ]);
              if (v == null) return;
              final list = [
                for (final e in s.exceptions) {'user_id': e.userId, 'day': e.day, 'note': e.note},
                {'user_id': int.parse('${v['user_id']}'), 'day': v['day'], 'note': v['note']},
              ];
              if ((await orgCall(() => _api.attendanceAction('exceptions', widget.deptId, _m, {'exceptions': list}), ok: gs('saved'))).ok) await reload();
            },
            onAction: (a) async {
              Map<String, dynamic> body = const {};
              if (a == 'reopen') {
                final v = await goForm(context, title: gs('p8_aa_reopen'), fields: [GoField('reason', gs('p8_att_reopen_reason'), required: true, multiline: true)]);
                if (v == null) return;
                body = v;
              } else if (!await appConfirm(context, message: _k('p8_aa', a))) {
                return;
              }
              if ((await orgCall(() => _api.attendanceAction(a, widget.deptId, _m, body), ok: gs('saved'))).ok) await reload();
            },
          ),
        ),
      );
}
