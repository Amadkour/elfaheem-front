// lib/features/org/govorg/go_p8_fin_pages.dart — gov-org Phase 8 screens added to the finance hub (B2): wallets with
// receipts and status moves, entitlement cards with their sheets, fee schedules and the authority limits. The server
// decides who may do what (FIN-R11, R21, R24); every page body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_common.dart';
import 'go_fin_api.dart';
import 'go_fin_models.dart' show goMoney;
import 'go_fin_pages.dart' show GoFinNote, GoSpendFilePage;
import 'go_models.dart';
import 'go_p8_form.dart';
import 'go_p8_models.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(onTap: onTap, padding: const EdgeInsets.all(AppSpace.md), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

Widget _row(BuildContext context, String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(children: [
        Expanded(child: Text(label, style: AppType.meta(context))),
        const SizedBox(width: AppSpace.sm),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: AppType.bodyStrong(context))),
      ]),
    );

String _egp(double v) => gs('fin_egp_n').replaceAll('{n}', goMoney(v));

AppTone _tone(String status) => switch (status) {
      'active' || 'approved' || 'sent_to_accounts' => AppTone.success,
      'suspended' || 'returned' || 'in_review' => AppTone.warning,
      'closed' || 'retired' => AppTone.neutral,
      _ => AppTone.info,
    };

Widget _add(String label, VoidCallback onTap) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: AppButton(label: label, variant: AppButtonVariant.secondary, onPressed: onTap),
    );

String _kind(String prefix, String v) {
  final s = gs('${prefix}_$v');
  return s == 'gov.${prefix}_$v' ? v : s;
}

// ═════ wallets ═════

const walletKinds = ['state_budget', 'special_fund', 'special_unit', 'paid_program', 'grant'];

class GoWalletsBody extends StatelessWidget {
  const GoWalletsBody({super.key, required this.wallets, this.onAdd, this.onMove, this.onReceipt});

  final List<GoWallet> wallets;
  final VoidCallback? onAdd;
  final void Function(GoWallet w, String to)? onMove;
  final void Function(GoWallet w)? onReceipt;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[_add(gs('p8_wallet_add'), onAdd!), _gap],
        if (wallets.isEmpty) AppEmpty(icon: Icons.account_balance_wallet_rounded, title: gs('p8_wallets_none')),
        for (final w in wallets)
          _card([
            Text(w.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: _kind('p8_wk', w.kind), tone: AppTone.brand, dense: true),
              AppStatusBadge(label: _kind('p8_ws', w.status), tone: _tone(w.status), dense: true),
            ]),
            _gap,
            _row(context, gs('p8_income'), _egp(w.income)),
            _row(context, gs('p8_spending'), _egp(w.spending)),
            if (w.spendable != null) _row(context, gs('p8_spendable'), _egp(w.spendable!)),
            if (w.shares.isNotEmpty) Text(w.shares.join(' · '), style: AppType.meta(context)),
            if (w.legalRef != null && w.legalRef!.isNotEmpty) Text('${gs('p8_legal_ref')}: ${w.legalRef}', style: AppType.meta(context)),
            if (onMove != null || onReceipt != null) ...[
              _gap,
              _chips([
                if (onReceipt != null && w.status == 'active') AppButton(label: gs('p8_receipt'), size: AppButtonSize.sm, onPressed: () => onReceipt!(w)),
                if (onMove != null)
                  for (final m in w.moves) AppButton(label: _kind('p8_wm', m), size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: () => onMove!(w, m)),
              ]),
            ],
          ]),
      ]);
}

class GoWalletsPage extends StatelessWidget {
  const GoWalletsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('p8_wallets_title'),
      child: GoLoader<List<GoWallet>>(
        load: api.wallets,
        builder: (context, ws, reload) => GoWalletsBody(
          wallets: ws,
          onAdd: () async {
            final v = await goForm(context, title: gs('p8_wallet_add'), fields: [
              GoField('kind', gs('p8_wallet_kind'), kind: GoFieldKind.choice, required: true, options: [for (final k in walletKinds) (value: k, label: _kind('p8_wk', k))]),
              GoField('name', gs('p8_name'), required: true),
              GoField('legal_ref', gs('p8_legal_ref')),
              GoField('legal_is_law', gs('p8_legal_is_law'), kind: GoFieldKind.flag),
              GoField('established_on', gs('p8_established_on'), kind: GoFieldKind.date),
            ]);
            if (v == null) return;
            if ((await orgCall(() => api.saveWallet({...v, if (v['established_on'] == '') 'established_on': null}), ok: gs('saved'))).ok) await reload();
          },
          onMove: (w, to) async {
            if (!await appConfirm(context, message: '${w.name} — ${_kind('p8_wm', to)}', danger: to == 'closed')) return;
            if ((await orgCall(() => api.walletStatus(w.id, to), ok: gs('saved'))).ok) await reload();
          },
          onReceipt: (w) async {
            final v = await goForm(context, title: '${gs('p8_receipt')} — ${w.name}', fields: [
              GoField('amount', gs('p8_amount'), kind: GoFieldKind.number, required: true),
              GoField('channel', gs('p8_channel')),
              GoField('ext_ref', gs('p8_ext_ref')),
              GoField('on', gs('p8_on'), kind: GoFieldKind.date),
            ]);
            if (v == null) return;
            if ((await orgCall(() => api.receipt(w.id, {...v, if (v['on'] == '') 'on': null}), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ entitlement cards and sheets ═════

class GoCardsBody extends StatelessWidget {
  const GoCardsBody({super.key, required this.cards, this.onEdit, this.onSheet});

  final List<GoCard> cards;
  final void Function(GoCard c)? onEdit, onSheet;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (cards.isEmpty) AppEmpty(icon: Icons.workspace_premium_rounded, title: gs('p8_cards_none')),
        for (final c in cards)
          _card([
            Text(c.name, style: AppType.bodyStrong(context)),
            if (c.sentence != null && c.sentence!.isNotEmpty) Text(c.sentence!, style: AppType.meta(context)),
            _gap,
            _chips([
              AppStatusBadge(label: _kind('p8_cs', c.status), tone: _tone(c.status), dense: true),
              if (c.cap != null) AppStatusBadge(label: '${gs('p8_cap')}: ${goMoney(c.cap!)}', dense: true),
            ]),
            if (c.rates.isEmpty && c.emptyRate != null) ...[_gap, Text(c.emptyRate!, style: AppType.meta(context))],
            for (final r in c.rates.entries) _row(context, _kind('p8_rate', r.key), _egp(r.value)),
            if (c.legalBasis != null && c.legalBasis!.isNotEmpty) Text('${gs('p8_legal_basis')}: ${c.legalBasis}', style: AppType.meta(context)),
            if (c.approvalRef != null && c.approvalRef!.isNotEmpty) Text('${gs('p8_approval_ref')}: ${c.approvalRef}', style: AppType.meta(context)),
            if (onEdit != null || onSheet != null) ...[
              _gap,
              _chips([
                if (onEdit != null && c.status != 'retired') AppButton(label: gs('p8_edit'), size: AppButtonSize.sm, variant: AppButtonVariant.secondary, onPressed: () => onEdit!(c)),
                if (onSheet != null && c.status == 'active') AppButton(label: gs('p8_sheet_new'), size: AppButtonSize.sm, onPressed: () => onSheet!(c)),
              ]),
            ],
          ]),
      ]);
}

class GoCardsPage extends StatelessWidget {
  const GoCardsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('p8_cards_title'),
      child: GoLoader<List<GoCard>>(
        load: api.cards,
        builder: (context, cs, reload) => GoCardsBody(
          cards: cs,
          onEdit: (c) async {
            final keys = c.rates.isEmpty ? <String>['unit'] : c.rates.keys.toList();
            final v = await goForm(context, title: c.name, fields: [
              for (final k in keys) GoField('rate_$k', _kind('p8_rate', k), kind: GoFieldKind.number, initial: c.rates[k]?.toString()),
              GoField('cap', gs('p8_cap'), kind: GoFieldKind.number, initial: c.cap?.toString()),
              GoField('legal_basis', gs('p8_legal_basis'), initial: c.legalBasis, multiline: true),
              GoField('approval_ref', gs('p8_approval_ref'), initial: c.approvalRef),
              GoField('activate', gs('p8_activate'), kind: GoFieldKind.flag, initial: '${c.status == 'active'}'),
            ]);
            if (v == null) return;
            final body = <String, dynamic>{
              'rates': {for (final k in keys) if (v['rate_$k'] != null) k: v['rate_$k']},
              'cap': v['cap'],
              'legal_basis': v['legal_basis'],
              'approval_ref': v['approval_ref'],
              if (v['activate'] == true && c.status != 'active') 'status': 'active',
            };
            if ((await orgCall(() => api.saveCard(c.id, body), ok: gs('saved'))).ok) await reload();
          },
          onSheet: (c) async {
            final v = await goForm(context, title: '${gs('p8_sheet_new')} — ${c.name}', fields: [GoField('period', gs('p8_period'), required: true)]);
            if (v == null) return;
            final r = await orgCall(() => api.newSheet({'card_id': c.id, 'period': v['period']}), ok: gs('saved'));
            if (!r.ok || !context.mounted) return;
            await goPush(context, GoSheetPage(orgId: orgId, sheetId: GoSheet.fromJson(r.map).id));
          },
        ),
      ),
    );
  }
}

class GoSheetBody extends StatelessWidget {
  const GoSheetBody({super.key, required this.sheet, this.onAction, this.onFile});

  final GoSheet sheet;
  final void Function(String action)? onAction;
  final VoidCallback? onFile;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card([
          Text(sheet.period, style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            AppStatusBadge(label: _kind('p8_ss', sheet.status), tone: _tone(sheet.status), dense: true),
            AppStatusBadge(label: _egp(sheet.total), tone: AppTone.brand, dense: true),
          ]),
          if (onAction != null && sheet.actions.isNotEmpty) ...[
            _gap,
            _chips([for (final a in sheet.actions) AppButton(label: _kind('p8_sa', a), size: AppButtonSize.sm, variant: a == 'return' ? AppButtonVariant.secondary : AppButtonVariant.primary, onPressed: () => onAction!(a))]),
          ],
          if (onFile != null && sheet.spendFileId != null) ...[
            _gap,
            _add(gs('p8_sheet_file'), onFile!),
          ],
        ]),
        if (sheet.rows.isEmpty) AppEmpty(icon: Icons.list_alt_rounded, title: gs('p8_sheet_rows_none')),
        for (final r in sheet.rows)
          _card([
            Row(children: [
              Expanded(child: Text(r.name, style: AppType.bodyStrong(context))),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: Text(_egp(r.net), textAlign: TextAlign.end, style: AppType.bodyStrong(context))),
            ]),
            if (r.basis.isNotEmpty) Text(r.basis.join(' · '), style: AppType.meta(context)),
            if (r.exception) ...[_gap, _chips([AppStatusBadge(label: gs('p8_capped'), tone: AppTone.warning, dense: true)])],
          ]),
        GoFinNote(sheet.note),
      ]);
}

class GoSheetPage extends StatelessWidget {
  const GoSheetPage({super.key, required this.orgId, required this.sheetId});

  final int orgId, sheetId;

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('p8_sheet_title'),
      child: GoLoader<GoSheet>(
        load: () => api.sheet(sheetId),
        builder: (context, s, reload) => GoSheetBody(
          sheet: s,
          onAction: (a) async {
            if (a == 'send' && !await appConfirm(context, message: gs('p8_sheet_send_q'))) return;
            if ((await orgCall(() => api.sheetAction(sheetId, a), ok: gs('saved'))).ok) await reload();
          },
          onFile: () => goPush(context, GoSpendFilePage(orgId: orgId, fileId: s.spendFileId!)),
        ),
      ),
    );
  }
}

// ═════ fee schedules ═════

class GoSchedulesBody extends StatelessWidget {
  const GoSchedulesBody({super.key, required this.schedules, this.onAdd});

  final List<GoFeeSchedule> schedules;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[_add(gs('p8_sched_add'), onAdd!), _gap],
        if (schedules.isEmpty) AppEmpty(icon: Icons.receipt_long_rounded, title: gs('p8_sched_none')),
        for (final s in schedules)
          _card([
            Text([if (s.programme != null && s.programme!.isNotEmpty) s.programme!, if (s.level != null && s.level!.isNotEmpty) s.level!].join(' · ').ifEmpty(gs('p8_sched_general')), style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: s.yearLabel, tone: AppTone.brand, dense: true),
              if (s.blockRegistration) AppStatusBadge(label: gs('p8_blocks_registration'), tone: AppTone.warning, dense: true),
            ]),
            _gap,
            for (final i in s.items) _row(context, i.name.isEmpty ? i.key : i.name, _egp(i.amount)),
          ]),
      ]);
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class GoSchedulesPage extends StatelessWidget {
  const GoSchedulesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('p8_sched_title'),
      child: GoLoader<List<GoFeeSchedule>>(
        load: api.schedules,
        builder: (context, ss, reload) => GoSchedulesBody(
          schedules: ss,
          onAdd: () async {
            final v = await goForm(context, title: gs('p8_sched_add'), fields: [
              GoField('programme', gs('p8_programme')),
              GoField('level', gs('p8_level')),
              GoField('year_label', gs('p8_year_label')),
              GoField('key_1', gs('p8_item_key'), required: true),
              GoField('name_1', gs('p8_item_name')),
              GoField('amount_1', gs('p8_item_amount'), kind: GoFieldKind.number, required: true),
              GoField('key_2', gs('p8_item_key_2')),
              GoField('name_2', gs('p8_item_name_2')),
              GoField('amount_2', gs('p8_item_amount_2'), kind: GoFieldKind.number),
              GoField('block_registration', gs('p8_block_registration'), kind: GoFieldKind.flag),
            ]);
            if (v == null) return;
            final items = [
              for (final n in const ['1', '2'])
                if ('${v['key_$n']}'.isNotEmpty && v['amount_$n'] != null) {'key': v['key_$n'], 'name_ar': v['name_$n'], 'amount': v['amount_$n']},
            ];
            final body = {'programme': v['programme'], 'level': v['level'], 'year_label': v['year_label'], 'items': items, 'block_registration': v['block_registration']};
            if ((await orgCall(() => api.saveSchedule(body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ authority limits ═════

class GoLimitsBody extends StatelessWidget {
  const GoLimitsBody({super.key, required this.limits, this.onAdd});

  final List<GoLimit> limits;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[_add(gs('p8_limit_add'), onAdd!), _gap],
        if (limits.isEmpty) AppEmpty(icon: Icons.verified_user_rounded, title: gs('p8_limits_none')),
        for (final l in limits)
          _card([
            Text(l.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: '${gs('p8_ceiling')}: ${goMoney(l.ceiling)}', tone: AppTone.brand, dense: true),
              for (final c in l.chapters) AppStatusBadge(label: '${gs('fin_chapter')} $c', dense: true),
            ]),
            if (l.decisionRef.isNotEmpty) ...[_gap, Text('${gs('p8_decision_ref')}: ${l.decisionRef}', style: AppType.meta(context))],
          ]),
      ]);
}

class GoLimitsPage extends StatelessWidget {
  const GoLimitsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoFinApi(orgId);
    return OrgPushedPage(
      title: gs('p8_limits_title'),
      child: GoLoader<List<GoLimit>>(
        load: api.limits,
        builder: (context, ls, reload) => GoLimitsBody(
          limits: ls,
          onAdd: () async {
            final p = await pickGovPerson(context, orgId, title: gs('p8_limit_who'));
            if (p == null || !context.mounted) return;
            final v = await goForm(context, title: p.name, fields: [
              GoField('ceiling', gs('p8_ceiling'), kind: GoFieldKind.number, required: true),
              GoField('decision_ref', gs('p8_decision_ref'), required: true),
              GoField('starts_on', gs('p8_starts_on'), kind: GoFieldKind.date),
              GoField('ends_on', gs('p8_ends_on'), kind: GoFieldKind.date),
            ]);
            if (v == null) return;
            final body = {'user_id': p.id, 'ceiling': v['ceiling'], 'decision_ref': v['decision_ref'], if (v['starts_on'] != '') 'starts_on': v['starts_on'], if (v['ends_on'] != '') 'ends_on': v['ends_on']};
            if ((await orgCall(() => api.saveLimit(body), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}
