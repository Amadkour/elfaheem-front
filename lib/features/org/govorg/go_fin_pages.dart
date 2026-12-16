// lib/features/org/govorg/go_fin_pages.dart — gov-org Phase 8 screens, B2 Financial Affairs (D-2630 – D-2639).
// The finance overview (eight tiles), «أبواب الموازنة» (six jars with four layers each and the light of every line),
// «رحلة الصرف» (five grouped columns, the return-reasons checklist), the spend file with the actions the server
// offers, advances, «مستحقاتي» (entitlements, advances, fees, clearance), the reconciliations and the Dean's money
// page. Every amount carries «للمتابعة فقط — المرجع الرسمي GFMIS». Every page body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show askText;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_fin_api.dart';
import 'go_fin_models.dart';
import 'go_models.dart';
import 'go_p8_fin_pages.dart';
import 'go_requests_pages.dart' show goDate;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

String _egp(double v) => gs('fin_egp_n').replaceAll('{n}', goMoney(v));

AppTone finColorTone(String color) => switch (color) {
      'red' => AppTone.danger,
      'amber' => AppTone.warning,
      _ => AppTone.success,
    };

/// The GFMIS note under every amount (FIN-R6, R22).
class GoFinNote extends StatelessWidget {
  const GoFinNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty ? const SizedBox.shrink() : GoNoticeLine(message: text, icon: Icons.account_balance_rounded);
}

/// One label · value row of the four layers.
Widget _row(BuildContext context, String label, String value, {AppTone? tone}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(children: [
        Expanded(child: Text(label, style: AppType.meta(context))),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.end,
              style: AppType.bodyStrong(context).copyWith(color: tone == null ? null : appToneColor(context, tone))),
        ),
      ]),
    );

// ═════ overview ═════

class GoFinOverviewBody extends StatelessWidget {
  const GoFinOverviewBody({super.key, required this.overview, this.onTile});

  final GoFinOverview overview;
  final void Function(String key)? onTile;

  static IconData icon(String key) => switch (key) {
        'budget' => Icons.savings_rounded,
        'journey' => Icons.route_rounded,
        'advances' => Icons.request_quote_rounded,
        'entitlements' => Icons.workspace_premium_rounded,
        'fees' => Icons.receipt_long_rounded,
        'wallets' => Icons.account_balance_wallet_rounded,
        'limits' => Icons.verified_user_rounded,
        'reconcile' => Icons.compare_arrows_rounded,
        _ => Icons.insert_chart_rounded,
      };

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (overview.yearLabel != null) ...[
          _chips([AppStatusBadge(label: '${gs('fin_year')} ${overview.yearLabel}', tone: AppTone.brand, dense: true)]),
          _gap,
        ],
        if (overview.empty != null) ...[GoQuiet(overview.empty!, icon: Icons.savings_rounded), _gap],
        for (final t in overview.tiles) ...[
          AppActionCard(icon: icon(t.key), title: t.label, badge: t.count, onTap: onTile == null ? null : () => onTile!(t.key)),
          _gap,
        ],
        if (overview.isHead) ...[
          AppActionCard(icon: icon('limits'), title: gs('p8_limits_title'), onTap: onTile == null ? null : () => onTile!('limits')),
          _gap,
        ],
        GoFinNote(overview.note),
      ]);
}

class GoFinOverviewPage extends StatelessWidget {
  const GoFinOverviewPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_title'),
        child: GoLoader<GoFinOverview>(
          load: () => GoFinApi(orgId).overview(),
          builder: (context, o, reload) => GoFinOverviewBody(
            overview: o,
            onTile: (k) async {
              final page = switch (k) {
                'budget' => GoJarsPage(orgId: orgId),
                'journey' => GoJourneyPage(orgId: orgId),
                'advances' => GoAdvancesPage(orgId: orgId),
                'reconcile' => GoReconPage(orgId: orgId),
                'wallets' => GoWalletsPage(orgId: orgId),
                'entitlements' => GoCardsPage(orgId: orgId),
                'fees' => GoSchedulesPage(orgId: orgId),
                'limits' => GoLimitsPage(orgId: orgId),
                _ => null,
              };
              if (page == null) {
                showAppNotice(gs('fin_tile_soon'));
                return;
              }
              await goPush(context, page);
              await reload();
            },
          ),
        ),
      );
}

// ═════ jars ═════

class GoJarCard extends StatelessWidget {
  const GoJarCard({super.key, required this.jar});

  final GoJar jar;

  @override
  Widget build(BuildContext context) {
    final j = jar;
    final used = j.allocated <= 0 ? 0.0 : ((j.reserved + j.committed + j.spent) / j.allocated).clamp(0.0, 1.0);
    return _card([
      Text('${gs('fin_chapter')} ${j.chapter} · ${j.name}', style: AppType.bodyStrong(context)),
      _gap,
      Semantics(
        label: gs('fin_used_pct').replaceAll('{n}', '${(used * 100).round()}'),
        child: LinearProgressIndicator(value: used.toDouble(), backgroundColor: context.colors.kit.track),
      ),
      _gap,
      _row(context, gs('fin_allocated'), _egp(j.allocated)),
      _row(context, gs('fin_reserved'), _egp(j.reserved)),
      _row(context, gs('fin_committed'), _egp(j.committed)),
      _row(context, gs('fin_spent'), _egp(j.spent)),
      _row(context, gs('fin_available'), _egp(j.available), tone: j.available < 0 ? AppTone.danger : null),
      for (final l in j.lines) ...[
        const Divider(),
        Text(l.code == null ? l.name : '${l.code} · ${l.name}', style: AppType.body(context)),
        const SizedBox(height: AppSpace.xxs),
        _chips([AppStatusBadge(label: '${gs('fin_light_${l.color}')} · ${goMoney(l.available)}', tone: finColorTone(l.color), dense: true)]),
      ],
    ]);
  }
}

class GoJarsBody extends StatelessWidget {
  const GoJarsBody({super.key, required this.jars});

  final GoJars jars;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (jars.yearLabel != null) ...[_chips([AppStatusBadge(label: '${gs('fin_year')} ${jars.yearLabel}', tone: AppTone.brand, dense: true)]), _gap],
        if (jars.banner != null) ...[GoNoticeLine(message: jars.banner!, icon: Icons.compare_arrows_rounded, tone: AppTone.warning), _gap],
        if (jars.yearEndDays != null) ...[GoNoticeLine(message: gs('fin_year_end_n').replaceAll('{n}', '${jars.yearEndDays}'), icon: Icons.hourglass_bottom_rounded), _gap],
        if (jars.jars.every((j) => j.lines.isEmpty)) AppEmpty(icon: Icons.savings_rounded, title: gs('fin_jars_none')),
        for (final j in jars.jars) GoJarCard(jar: j),
        GoFinNote(jars.note),
      ]);
}

class GoJarsPage extends StatelessWidget {
  const GoJarsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_jars_title'),
        child: GoLoader<GoJars>(load: () => GoFinApi(orgId).jars(), builder: (context, j, _) => GoJarsBody(jars: j)),
      );
}

// ═════ the journey ═════

class GoSpendFileTile extends StatelessWidget {
  const GoSpendFileTile({super.key, required this.file, this.onTap});

  final GoSpendFile file;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final f = file;
    return _card(onTap: onTap, [
      Text(f.title, style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        AppStatusBadge(label: f.statusAr.isEmpty ? f.status : f.statusAr, tone: f.status == 'returned' || f.status == 'refused' ? AppTone.warning : AppTone.info, dense: true),
        AppStatusBadge(label: _egp(f.actual ?? f.estimate), dense: true),
        if (f.daysWaiting > 0) AppStatusBadge(label: gs('fin_days_n').replaceAll('{n}', '${f.daysWaiting}'), dense: true),
        if (f.clockDays != null) AppStatusBadge(label: gs('fin_clock_n').replaceAll('{n}', '${f.clockDays}'), tone: finColorTone(f.clockColor ?? 'green'), dense: true),
      ]),
      if (f.holder != null) ...[_gap, Text('${gs('fin_holder')}: ${f.holder}', style: AppType.meta(context))],
    ]);
  }
}

class GoJourneyBody extends StatelessWidget {
  const GoJourneyBody({super.key, required this.journey, this.onOpen});

  final GoJourney journey;
  final void Function(GoSpendFile f)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (journey.checklist.isNotEmpty)
          GoSection(
            title: gs('fin_checklist'),
            child: _card([
              for (final c in journey.checklist) _row(context, c.reason, gs('fin_times_n').replaceAll('{n}', '${c.count}')),
            ]),
          ),
        for (final col in journey.columns)
          GoSection(
            title: col.label,
            trailing: _chips([
              AppStatusBadge(label: '${col.count}', dense: true),
              if (col.oldestDays > 0) AppStatusBadge(label: gs('fin_oldest_n').replaceAll('{n}', '${col.oldestDays}'), tone: AppTone.warning, dense: true),
            ]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (col.files.isEmpty) GoQuiet(gs('fin_col_empty')),
              for (final f in col.files) GoSpendFileTile(file: f, onTap: onOpen == null ? null : () => onOpen!(f)),
            ]),
          ),
      ]);
}

class GoJourneyPage extends StatelessWidget {
  const GoJourneyPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_journey_title'),
        child: GoLoader<GoJourney>(
          load: () => GoFinApi(orgId).journey(),
          builder: (context, j, reload) => GoJourneyBody(
            journey: j,
            onOpen: (f) async {
              await goPush(context, GoSpendFilePage(orgId: orgId, fileId: f.id));
              await reload();
            },
          ),
        ),
      );
}

// ═════ one spend file ═════

class GoSpendFileBody extends StatelessWidget {
  const GoSpendFileBody({super.key, required this.file, this.onAction});

  final GoSpendFile file;
  final void Function(String action)? onAction;

  @override
  Widget build(BuildContext context) {
    final f = file;
    return ListView(padding: _pad, children: [
      GoSpendFileTile(file: f),
      _card([
        _row(context, gs('fin_estimate'), _egp(f.estimate)),
        if (f.actual != null) _row(context, gs('fin_actual'), _egp(f.actual!)),
        _row(context, gs('fin_reserved'), _egp(f.reserved)),
        _row(context, gs('fin_committed'), _egp(f.committed)),
        _row(context, gs('fin_spent'), _egp(f.spent)),
        if (f.official != null) _row(context, gs('fin_official_ref'), f.official!),
        if (f.preparer != null) _row(context, gs('fin_preparer'), f.preparer!),
      ]),
      if (f.atUniversity && f.status == 'committed') ...[GoNoticeLine(message: gs('fin_to_university'), icon: Icons.account_balance_rounded, tone: AppTone.warning), _gap],
      if (f.returns.isNotEmpty)
        GoSection(
          title: gs('fin_returns'),
          child: _card([for (final r in f.returns) Text('• $r', style: AppType.body(context))]),
        ),
      if (onAction != null && f.actions.isNotEmpty)
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final a in f.actions)
            AppButton(
              label: _l('fin_act_$a', a),
              variant: a == 'cancel' || a == 'return' ? AppButtonVariant.secondary : AppButtonVariant.primary,
              onPressed: () => onAction!(a),
            ),
        ]),
    ]);
  }
}

class GoSpendFilePage extends StatelessWidget {
  const GoSpendFilePage({super.key, required this.orgId, required this.fileId});

  final int orgId, fileId;

  /// The few fields each action needs; the server validates and names what is missing.
  Future<Map<String, dynamic>?> _ask(BuildContext context, String action) async {
    Future<String?> t(String key) => askText(context, title: gs(key));
    switch (action) {
      case 'commit':
      case 'top_up':
        final no = await t('fin_ask_commitment');
        if (no == null || no.isEmpty || !context.mounted) return null;
        if (!await appConfirm(context, message: gs('fin_commit_statements'))) return null;
        final body = <String, dynamic>{'commitment_no': no, 'line_allows': true, 'credit_suffices': true};
        if (action == 'top_up' && context.mounted) body['amount'] = await t('fin_ask_amount');
        return body;
      case 'to_review':
        final v = await t('fin_ask_actual');
        return v == null || v.isEmpty ? null : {'actual': v};
      case 'return':
        final r = await t('fin_ask_reason');
        return r == null || r.isEmpty ? null : {'reason': r};
      case 'order':
        final no = await t('fin_ask_order');
        if (no == null || no.isEmpty || !context.mounted) return null;
        if (!await appConfirm(context, message: gs('fin_order_signatures'))) return null;
        return {'order_no': no, 'first_signature': true, 'second_signature': true};
      case 'pay':
        final r = await t('fin_ask_official');
        return r == null || r.isEmpty ? null : {'official_ref': r};
      case 'cancel':
        return await appConfirm(context, message: gs('fin_cancel_q'), danger: true) ? const {} : null;
      default:
        return const {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('fin_file_title'),
      child: GoLoader<GoSpendFile>(
        load: () => api.file(fileId),
        builder: (context, f, reload) => GoSpendFileBody(
          file: f,
          onAction: (a) async {
            final body = await _ask(context, a);
            if (body == null) return;
            if ((await orgCall(() => api.fileAction(fileId, a, body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ advances ═════

class GoAdvanceTile extends StatelessWidget {
  const GoAdvanceTile({super.key, required this.advance});

  final GoAdvance advance;

  @override
  Widget build(BuildContext context) {
    final v = advance;
    return _card([
      Text(v.purpose, style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        AppStatusBadge(label: v.statusAr.isEmpty ? v.status : v.statusAr, tone: v.status == 'overdue' ? AppTone.danger : AppTone.info, dense: true),
        AppStatusBadge(label: _egp(v.amount), dense: true),
        if (v.daysLeft != null && v.status != 'settled') AppStatusBadge(label: gs('fin_days_left_n').replaceAll('{n}', '${v.daysLeft}'), tone: (v.daysLeft ?? 0) < 0 ? AppTone.danger : AppTone.neutral, dense: true),
      ]),
      _gap,
      Text('${v.holder} · ${gs('fin_remaining')}: ${goMoney(v.remaining)}', style: AppType.meta(context)),
      if (v.dueOn != null) Text('${gs('fin_due_on')}: ${goDate(v.dueOn)}', style: AppType.meta(context)),
      if (v.overdueNotice != null) ...[_gap, GoNoticeLine(message: v.overdueNotice!, icon: Icons.warning_amber_rounded, tone: AppTone.danger)],
    ]);
  }
}

class GoAdvancesBody extends StatelessWidget {
  const GoAdvancesBody({super.key, required this.advances});

  final List<GoAdvance> advances;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (advances.isEmpty) AppEmpty(icon: Icons.request_quote_rounded, title: gs('fin_adv_none')),
        for (final v in advances) GoAdvanceTile(advance: v),
      ]);
}

class GoAdvancesPage extends StatelessWidget {
  const GoAdvancesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_adv_title'),
        child: GoLoader<List<GoAdvance>>(load: () => GoFinApi(orgId).advances(), builder: (context, a, _) => GoAdvancesBody(advances: a)),
      );
}

// ═════ my dues ═════

class GoDuesBody extends StatelessWidget {
  const GoDuesBody({super.key, required this.dues});

  final GoDues dues;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card([
          Row(children: [
            Icon(dues.cleared ? Icons.verified_rounded : Icons.pending_actions_rounded, size: AppIconSize.md, color: appToneColor(context, dues.cleared ? AppTone.success : AppTone.warning)),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(gs(dues.cleared ? 'fin_cleared' : 'fin_has_dues'), style: AppType.bodyStrong(context))),
          ]),
        ]),
        GoSection(
          title: gs('fin_fees'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (dues.charges.isEmpty) GoQuiet(gs('fin_fees_none')),
            for (final c in dues.charges)
              _card([
                Text(c.name, style: AppType.bodyStrong(context)),
                _gap,
                _chips([
                  AppStatusBadge(label: c.statusAr.isEmpty ? c.status : c.statusAr, tone: c.remaining > 0 ? AppTone.warning : AppTone.success, dense: true),
                  AppStatusBadge(label: '${gs('fin_remaining')}: ${goMoney(c.remaining)}', dense: true),
                  if (c.refunded > 0) AppStatusBadge(label: '${gs('p8_refunded')}: ${goMoney(c.refunded)}', tone: AppTone.info, dense: true),
                ]),
                for (final i in c.instalments) ...[
                  _gap,
                  _row(context, goDate(i.dueOn), '${goMoney(i.paid)} / ${goMoney(i.amount)}', tone: i.paid >= i.amount ? AppTone.success : null),
                ],
              ]),
          ]),
        ),
        if (dues.entitlements.isNotEmpty)
          GoSection(
            title: gs('fin_entitlements'),
            child: _card([for (final e in dues.entitlements) _row(context, '${e.card} · ${e.period}', _egp(e.net))]),
          ),
        if (dues.advances.isNotEmpty)
          GoSection(
            title: gs('fin_adv_title'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final v in dues.advances) GoAdvanceTile(advance: v)]),
          ),
        GoFinNote(dues.note),
      ]);
}

class GoDuesPage extends StatelessWidget {
  const GoDuesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_dues_title'),
        child: GoLoader<GoDues>(load: () => GoFinApi(orgId).myDues(), builder: (context, d, _) => GoDuesBody(dues: d)),
      );
}

// ═════ reconciliation ═════

class GoReconBody extends StatelessWidget {
  const GoReconBody({super.key, required this.recs});

  final List<GoRecon> recs;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (recs.isEmpty) AppEmpty(icon: Icons.compare_arrows_rounded, title: gs('fin_rec_none')),
        for (final r in recs)
          _card([
            Row(children: [
              Expanded(child: Text(goDate(r.on), style: AppType.bodyStrong(context))),
              AppStatusBadge(label: _l('fin_rec_${r.status}', r.status), tone: r.status == 'closed' ? AppTone.success : AppTone.warning, dense: true),
            ]),
            if (r.officialBalance) ...[_gap, Text(gs('fin_rec_official'), style: AppType.meta(context))],
            for (final x in r.rows) ...[
              _gap,
              _row(context, '${gs('fin_chapter')} ${x.chapter}', '${gs('fin_drift')}: ${goMoney(x.drift)}', tone: x.drift.abs() > 0.001 ? AppTone.warning : null),
              if (x.note.isNotEmpty) Text(x.note, style: AppType.meta(context)),
            ],
          ]),
      ]);
}

class GoReconPage extends StatelessWidget {
  const GoReconPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_rec_title'),
        child: GoLoader<List<GoRecon>>(load: () => GoFinApi(orgId).reconciliations(), builder: (context, r, _) => GoReconBody(recs: r)),
      );
}

// ═════ the Dean's money page ═════

class GoDeanMoneyBody extends StatelessWidget {
  const GoDeanMoneyBody({super.key, required this.page, this.onOpen});

  final GoDeanMoney page;
  final void Function(GoSpendFile f)? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = page;
    return ListView(padding: _pad, children: [
      _card([
        _row(context, gs('fin_income'), _egp(p.income)),
        _row(context, gs('fin_allocated'), _egp(p.allocated)),
        _row(context, gs('fin_committed'), _egp(p.committed)),
        _row(context, gs('fin_spent'), _egp(p.spent)),
        for (final s in p.sentences) ...[_gap, Text(s, style: AppType.body(context))],
      ]),
      GoSection(
        title: gs('fin_awaiting_me'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (p.awaitingMe.isEmpty) GoQuiet(gs('fin_awaiting_none')),
          for (final f in p.awaitingMe) GoSpendFileTile(file: f, onTap: onOpen == null ? null : () => onOpen!(f)),
        ]),
      ),
      if (p.actions.isNotEmpty)
        GoSection(
          title: gs('fin_official_actions'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final r in p.actions)
              _card([
                Text(goDate(r.on), style: AppType.bodyStrong(context)),
                for (final x in r.rows) _row(context, '${gs('fin_chapter')} ${x.chapter}', '${gs('fin_official')}: ${goMoney(x.official)}'),
              ]),
          ]),
        ),
      if (p.stuck.isNotEmpty)
        GoSection(
          title: gs('fin_stuck'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final f in p.stuck) GoSpendFileTile(file: f, onTap: onOpen == null ? null : () => onOpen!(f)),
          ]),
        ),
      if (p.overdue.isNotEmpty)
        GoSection(
          title: gs('fin_overdue'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final v in p.overdue) GoAdvanceTile(advance: v)]),
        ),
      if (p.nearEmpty.isNotEmpty)
        GoSection(
          title: gs('fin_near_empty'),
          child: _card([
            for (final l in p.nearEmpty) _row(context, l.name, goMoney(l.available), tone: finColorTone(l.color)),
          ]),
        ),
      GoFinNote(p.note),
    ]);
  }
}

class GoDeanMoneyPage extends StatelessWidget {
  const GoDeanMoneyPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('fin_dean_title'),
        child: GoLoader<GoDeanMoney>(
          load: () => GoFinApi(orgId).dean(),
          builder: (context, p, reload) => GoDeanMoneyBody(
            page: p,
            onOpen: (f) async {
              await goPush(context, GoSpendFilePage(orgId: orgId, fileId: f.id));
              await reload();
            },
          ),
        ),
      );
}

/// «مستحقاتي» for everyone, «صفحة العميد المالية» for the Dean and the vice-deans.
List<Widget> goFinHomeCards(BuildContext context, int orgId, {required bool leader}) => [
      AppActionCard(icon: Icons.receipt_long_rounded, title: gs('fin_dues_title'), subtitle: gs('fin_dues_sub'), onTap: () => goPush(context, GoDuesPage(orgId: orgId))),
      _gap,
      if (leader) ...[
        AppActionCard(icon: Icons.insights_rounded, title: gs('fin_dean_title'), subtitle: gs('fin_dean_sub'), onTap: () => goPush(context, GoDeanMoneyPage(orgId: orgId))),
        _gap,
      ],
    ];

/// The Financial Affairs unit page: the finance overview.
List<Widget> goFinUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.templateKeys.contains('financial_affairs'))
        AppActionCard(icon: Icons.savings_rounded, title: gs('fin_title'), subtitle: gs('fin_sub'), onTap: () => goPush(context, GoFinOverviewPage(orgId: orgId))),
    ];
