// lib/features/org/govorg/go_prw_pages.dart — gov-org Phase 9 screens (B3; D-2640 – D-2646).
// The Warehouses home (three big verbs استلام / صرف / ارتجاع, smaller tiles with counters, «المطلوب منك اليوم»), the
// issue queue (one confirmation sentence and «تأكيد الصرف», only quantities typed), the shelf view (boxes coloured by
// min–max, each with its text), «العهد» (by people / places / awaiting acknowledgement / leaving), «عهدتي» (cards
// by room, «أُقرّ بالاستلام», position / condition / move between my rooms), the asset identity card (signed in) and
// its public QR card, stocktakes (count, variance table, approve), receipts, scrapping and the stagnant radar, the
// needs basket and the procurement case stepper. The server decides who may do what; every page body takes plain
// values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import 'package:flutter_education_app/core/offline/app_connectivity.dart';

import '../../admin/admin_common.dart' show askText;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_common.dart';
import 'go_models.dart';
import 'go_prw_api.dart';
import 'go_prw_models.dart';
import 'go_prw_more_models.dart';
import 'go_prw_offline.dart';
import 'go_requests_pages.dart' show goDate;
import 'go_space_pages.dart' show GoQrReportPage;

part 'go_prw_more_pages.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(BuildContext context, List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

Widget _section(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xs),
      child: Semantics(header: true, child: Text(text, style: AppType.section(context))),
    );

/// A translated label with the raw key as the fallback.
String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

Widget _status(String s) => GovStatusChip(label: _l('pw_st_$s', s), category: pwChip(s));

AppTone _levelTone(String level) => switch (level) {
      'red' => AppTone.danger,
      'amber' => AppTone.warning,
      _ => AppTone.success,
    };

Future<String?> _pick(BuildContext context, String title, List<(String, String)> options) => showAppDialog<String>(
      context,
      title: title,
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (k, label) in options) ListTile(title: Text(label), onTap: () => Navigator.pop(context, k)),
      ]),
    );

IconData _tileIcon(String key) => switch (key) {
      'receive' => Icons.move_to_inbox_rounded,
      'issue' => Icons.outbox_rounded,
      'return' => Icons.assignment_return_rounded,
      'shelves' => Icons.shelves,
      'stocktake' => Icons.fact_check_rounded,
      'custody' => Icons.badge_rounded,
      'disposal' => Icons.recycling_rounded,
      _ => Icons.insights_rounded,
    };

// ═════ the Warehouses home (screen 1) ═════

class GoPrwHomeBody extends StatelessWidget {
  const GoPrwHomeBody({super.key, required this.home, this.onTile});

  final PwHome home;
  final void Function(String key)? onTile;

  /// The tiles this front opens.
  static const opens = {'receive', 'issue', 'return', 'shelves', 'stocktake', 'custody', 'disposal', 'reports'};

  int _count(String key) => home.big.firstWhere((t) => t.key == key, orElse: () => PwTile(key: key)).count ?? 0;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        for (final t in home.big)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppActionCard(
              icon: _tileIcon(t.key),
              title: gs('pw_tile_${t.key}'),
              subtitle: gs('pw_tile_${t.key}_sub'),
              badge: t.count ?? 0,
              onTap: onTile == null ? null : () => onTile!(t.key),
            ),
          ),
        _gap,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final t in home.small)
            if (opens.contains(t.key))
              AppButton(
                label: (t.count ?? 0) == 0 ? gs('pw_tile_${t.key}') : '${gs('pw_tile_${t.key}')} (${t.count})',
                icon: _tileIcon(t.key),
                variant: AppButtonVariant.secondary,
                onPressed: onTile == null ? null : () => onTile!(t.key),
              ),
        ]),
        _section(context, gs('pw_today')),
        if (home.today.isEmpty) Text(gs('pw_today_none'), style: AppType.meta(context)),
        for (final (k, _) in home.today)
          _card(context, [Text(gs('pw_today_$k').replaceAll('{n}', '${_count(k)}'), style: AppType.body(context))],
              onTap: onTile == null ? null : () => onTile!(k)),
      ]);
}

class GoPrwHomePage extends StatelessWidget {
  const GoPrwHomePage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_home_title'),
        child: GoLoader<PwHome>(
          load: GoPrwApi(orgId).home,
          builder: (context, h, reload) => GoPrwHomeBody(
            home: h,
            onTile: (k) async {
              final page = switch (k) {
                'receive' => GoReceiptsPage(orgId: orgId),
                'issue' => GoIssueQueuePage(orgId: orgId),
                'return' || 'custody' => GoCustodyPage(orgId: orgId),
                'shelves' => GoShelvesPage(orgId: orgId),
                'stocktake' => GoStocktakesPage(orgId: orgId),
                'disposal' => GoDisposalsPage(orgId: orgId),
                'reports' => GoPrwKpisPage(orgId: orgId),
                _ => null,
              };
              if (page == null) return;
              await goPush(context, page);
              await reload();
            },
          ),
        ),
      );
}

// ═════ issue (screen 3, PRW-AC22) ═════

class GoIssueQueueBody extends StatelessWidget {
  const GoIssueQueueBody({super.key, required this.issues, this.onConfirm, this.onPartial});

  final List<PwIssue> issues;
  final void Function(PwIssue x)? onConfirm;
  final void Function(PwIssue x)? onPartial;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return AppEmpty(icon: Icons.outbox_rounded, title: gs('pw_queue_empty'));
    return ListView(padding: _pad, children: [
      for (final x in issues)
        _card(context, [
          Row(children: [
            Expanded(child: Text(x.number ?? '#${x.id}', style: AppType.bodyStrong(context))),
            _status(x.status),
          ]),
          _gap,
          for (final l in x.lines)
            Text(
              '${l.name}: ${pwQty(l.remaining)} ${l.uom}'
              '${l.available == null ? '' : ' · ${gs('pw_available')} ${pwQty(l.available!)}'}',
              style: AppType.meta(context),
            ),
          if (x.space != null) Text('${gs('pw_space')}: ${x.space}', style: AppType.meta(context)),
          _gap,
          Text(x.sentence, style: AppType.body(context)),
          _gap,
          _chips([
            if (onConfirm != null) AppButton(label: gs('pw_confirm_issue'), icon: Icons.check_rounded, onPressed: () => onConfirm!(x)),
            if (onPartial != null) AppButton(label: gs('pw_partial'), variant: AppButtonVariant.ghost, onPressed: () => onPartial!(x)),
          ]),
        ]),
    ]);
  }
}

class GoIssueQueuePage extends StatelessWidget {
  const GoIssueQueuePage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_tile_issue'),
      child: GoLoader<List<PwIssue>>(
        load: api.issueQueue,
        builder: (context, xs, reload) => GoIssueQueueBody(
          issues: xs,
          onConfirm: (x) async {
            if ((await orgCall(() => api.fulfil(x.id, const {}), ok: gs('pw_issued'))).ok) await reload();
          },
          onPartial: (x) async {
            final qty = <int, double>{};
            for (final l in x.lines) {
              final v = double.tryParse(await askText(context, title: '${l.name} (${gs('pw_qty')})') ?? '');
              if (v != null) qty[l.catalogId] = v;
            }
            if (qty.isEmpty) return;
            if ((await orgCall(() => api.fulfil(x.id, qty), ok: gs('pw_issued'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ shelves (screen 4) ═════

class GoShelvesBody extends StatelessWidget {
  const GoShelvesBody({super.key, required this.shelves, this.onWarehouse, this.onItem});

  final PwShelves shelves;
  final void Function(int id)? onWarehouse;
  final void Function(PwItemBox b)? onItem;

  @override
  Widget build(BuildContext context) {
    final s = shelves;
    final ws = s.warehouses;
    final idx = ws.indexWhere((w) => w.$1 == s.warehouseId);
    return ListView(padding: _pad, children: [
      if (ws.length > 1)
        AppTabs(
          items: [for (final w in ws) AppTabItem(w.$2)],
          index: idx < 0 ? 0 : idx,
          onChanged: (i) => onWarehouse?.call(ws[i].$1),
        ),
      _gap,
      if (s.emptyText != null) AppEmpty(icon: Icons.shelves, title: s.emptyText!),
      for (final (label, boxes) in s.rows) ...[
        _section(context, label),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final b in boxes)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppSpace.xxl * 3, maxWidth: AppSpace.xxl * 5),
              child: AppCard(
                onTap: onItem == null ? null : () => onItem!(b),
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(b.name, style: AppType.bodyStrong(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(b.code, style: AppType.meta(context)),
                  _gap,
                  AppStatusBadge(label: '${pwQty(b.balance)} ${b.uom} · ${gs('pw_level_${b.level}')}', tone: _levelTone(b.level), dense: true),
                ]),
              ),
            ),
        ]),
      ],
    ]);
  }
}

class GoShelvesPage extends StatefulWidget {
  const GoShelvesPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoShelvesPage> createState() => _GoShelvesPageState();
}

class _GoShelvesPageState extends State<GoShelvesPage> {
  int? _wid;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_tile_shelves'),
        child: GoLoader<PwShelves>(
          key: ValueKey(_wid),
          load: () => GoPrwApi(widget.orgId).shelves(warehouseId: _wid),
          builder: (context, s, _) => GoShelvesBody(shelves: s, onWarehouse: (id) => setState(() => _wid = id)),
        ),
      );
}

// ═════ custody (screens 5, 6; PRW-AC11) ═════

class GoCustodyCard extends StatelessWidget {
  const GoCustodyCard({super.key, required this.rec, this.onAck, this.onEdit, this.showPerson = false});

  final PwCustody rec;
  final VoidCallback? onAck;
  final VoidCallback? onEdit;
  final bool showPerson;

  @override
  Widget build(BuildContext context) {
    final r = rec;
    return _card(context, [
      Text(r.tag == null ? r.itemName : '${r.itemName} · ${r.tag}', style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        _status(r.status),
        if (r.kind == 'sub') AppStatusBadge(label: gs('pw_sub'), dense: true),
        if (r.assetId == null) AppStatusBadge(label: '${pwQty(r.qty)} ${r.uom}', dense: true),
        if (r.condition != null) AppStatusBadge(label: _l('sp_cond_${r.condition}', r.condition!), dense: true),
      ]),
      if (showPerson && r.person != null) ...[_gap, Text('${gs('pw_custodian')}: ${r.person}', style: AppType.meta(context))],
      if (r.position != null) Text('${gs('pw_position')}: ${r.position}', style: AppType.meta(context)),
      if (onAck != null || onEdit != null) ...[
        _gap,
        _chips([
          if (onAck != null) AppButton(label: gs('pw_ack'), icon: Icons.verified_rounded, onPressed: onAck),
          if (onEdit != null) AppButton(label: gs('pw_edit'), icon: Icons.edit_rounded, variant: AppButtonVariant.ghost, onPressed: onEdit),
        ]),
      ],
    ]);
  }
}

class GoMyCustodyBody extends StatelessWidget {
  const GoMyCustodyBody({super.key, required this.data, this.onAck, this.onEdit});

  final PwMyCustody data;
  final void Function(PwCustody r)? onAck;
  final void Function(PwCustody r)? onEdit;

  @override
  Widget build(BuildContext context) {
    if (data.groups.isEmpty) return AppEmpty(icon: Icons.badge_rounded, title: gs('pw_mine_empty'));
    return ListView(padding: _pad, children: [
      if (data.pending > 0) ...[
        AppStatusBadge(label: gs('pw_pending_n').replaceAll('{n}', '${data.pending}'), tone: AppTone.warning),
        _gap,
      ],
      for (final g in data.groups) ...[
        _section(context, g.title),
        for (final r in g.items)
          GoCustodyCard(
            rec: r,
            showPerson: !r.mine,
            onAck: r.canAck && onAck != null ? () => onAck!(r) : null,
            onEdit: r.assetId != null && r.status == 'active' && onEdit != null ? () => onEdit!(r) : null,
          ),
      ],
    ]);
  }
}

class GoMyCustodyPage extends StatelessWidget {
  const GoMyCustodyPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_mine_title'),
      child: GoLoader<PwMyCustody>(
        load: api.myCustody,
        builder: (context, d, reload) => GoMyCustodyBody(
          data: d,
          onAck: (r) async {
            if ((await orgCall(() => api.ack(r.id), ok: gs('pw_acked'))).ok) await reload();
          },
          onEdit: (r) async {
            final what = await _pick(context, r.itemName, [
              ('position', gs('pw_position')),
              ('condition', gs('pw_condition')),
              if (d.mySpaces.length > 1) ('space', gs('pw_move')),
            ]);
            if (what == null || !context.mounted) return;
            Map<String, dynamic>? body;
            if (what == 'position') {
              final v = await askText(context, title: gs('pw_position'));
              if (v != null && v.isNotEmpty) body = {'position': v};
            } else if (what == 'condition') {
              final c = await _pick(context, gs('pw_condition'), [for (final k in const ['working', 'faulty', 'under_repair']) (k, _l('sp_cond_$k', k))]);
              if (c != null) body = {'condition': c};
            } else {
              final s = await _pick(context, gs('pw_move'), [for (final (id, n) in d.mySpaces) if (id != r.spaceId) ('$id', n)]);
              if (s != null) body = {'space_id': int.parse(s)};
            }
            if (body == null) return;
            if ((await orgCall(() => api.editAsset(r.assetId!, body!), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

const _custodyTabs = ['people', 'places', 'pending', 'leaving'];

class GoCustodyBody extends StatelessWidget {
  const GoCustodyBody({super.key, required this.tab, required this.list, this.onTab});

  final int tab;
  final PwCustodyList list;
  final ValueChanged<int>? onTab;

  @override
  Widget build(BuildContext context) {
    final empty = list.groups.isEmpty && list.rows.isEmpty;
    return ListView(padding: _pad, children: [
      AppTabs(items: [for (final k in _custodyTabs) AppTabItem(gs('pw_tab_$k'))], index: tab, onChanged: (i) => onTab?.call(i)),
      _gap,
      if (empty) Text(gs('pw_tab_empty'), style: AppType.meta(context)),
      for (final r in list.rows) GoCustodyCard(rec: r, showPerson: true),
      for (final g in list.groups) ...[
        _section(context, '${g.title} (${g.items.length})'),
        for (final r in g.items) GoCustodyCard(rec: r, showPerson: tab == 1),
      ],
    ]);
  }
}

class GoCustodyPage extends StatefulWidget {
  const GoCustodyPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoCustodyPage> createState() => _GoCustodyPageState();
}

class _GoCustodyPageState extends State<GoCustodyPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_tile_custody'),
        child: GoLoader<PwCustodyList>(
          key: ValueKey(_tab),
          load: () => GoPrwApi(widget.orgId).custody(_custodyTabs[_tab]),
          builder: (context, l, _) => GoCustodyBody(tab: _tab, list: l, onTab: (i) => setState(() => _tab = i)),
        ),
      );
}

// ═════ the asset identity card (screen 7, PRW-AC13) ═════

class GoAssetBody extends StatelessWidget {
  const GoAssetBody({super.key, required this.asset});

  final PwAsset asset;

  @override
  Widget build(BuildContext context) {
    final a = asset;
    return ListView(padding: _pad, children: [
      _card(context, [
        Text(a.name, style: AppType.bodyStrong(context)),
        Text(a.tag, style: AppType.meta(context)),
        _gap,
        _chips([
          GovStatusChip(label: a.statusText.isEmpty ? _l('pw_st_${a.status}', a.status) : a.statusText, category: pwChip(a.status)),
          if (a.warrantyDays != null)
            AppStatusBadge(
              label: a.warrantyDays! >= 0 ? gs('pw_warranty_n').replaceAll('{n}', '${a.warrantyDays}') : gs('pw_warranty_over'),
              tone: a.warrantyDays! <= 30 ? AppTone.warning : AppTone.neutral,
              dense: true,
            ),
        ]),
        if (a.custodian != null) ...[_gap, Text('${gs('pw_custodian')}: ${a.custodian}', style: AppType.meta(context))],
        if (a.space != null) Text('${gs('pw_space')}: ${a.space}', style: AppType.meta(context)),
        if (a.serial != null) Text('${gs('pw_serial')}: ${a.serial}', style: AppType.meta(context)),
      ]),
      _section(context, gs('pw_maintenance')),
      if (a.maintenance.isEmpty) Text(gs('pw_none'), style: AppType.meta(context)),
      for (final (sector, st) in a.maintenance) Text('${_l('sp_sector_$sector', sector)} · ${_l('sp_tk_$st', st)}', style: AppType.meta(context)),
      _section(context, gs('pw_custody_history')),
      for (final (who, st) in a.custody) Text('$who · ${_l('pw_st_$st', st)}', style: AppType.meta(context)),
    ]);
  }
}

class GoAssetPage extends StatelessWidget {
  const GoAssetPage({super.key, required this.orgId, required this.assetId});

  final int orgId;
  final int assetId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_asset_title'),
        child: GoLoader<PwAsset>(load: () => GoPrwApi(orgId).asset(assetId), builder: (context, a, _) => GoAssetBody(asset: a)),
      );
}

/// The signed-out card: the name, the tag, the faculty and «إبلاغ عن عطل» — nothing else.
class GoAssetPublicBody extends StatelessWidget {
  const GoAssetPublicBody({super.key, required this.card, this.onFault});

  final PwPublicAsset card;
  final VoidCallback? onFault;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card(context, [
          Text(card.name, style: AppType.headline(context)),
          _gap,
          Text(card.tag, style: AppType.meta(context)),
          Text(card.org, style: AppType.meta(context)),
        ]),
        if (onFault != null && card.spaceToken != null) AppButton(label: gs('pw_fault'), icon: Icons.report_problem_rounded, onPressed: onFault),
      ]);
}

class GoAssetPublicPage extends StatelessWidget {
  const GoAssetPublicPage({super.key, required this.orgId, required this.token});

  final int orgId;
  final String token;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_asset_title'),
        child: GoLoader<PwPublicAsset>(
          load: () => GoPrwApi(orgId).publicAsset(token),
          builder: (context, c, _) => GoAssetPublicBody(
            card: c,
            onFault: c.spaceToken == null ? null : () => goPush(context, GoQrReportPage(orgId: orgId, token: c.spaceToken!)),
          ),
        ),
      );
}

// ═════ stocktake (screen 8) ═════

class GoStocktakeBody extends StatelessWidget {
  const GoStocktakeBody({super.key, required this.stocktake, this.onCount, this.onAction, this.pending = const {}, this.onSync});

  final PwStocktake stocktake;

  /// Counts typed on this device and not yet sent (line key → value); drawn over the server's numbers.
  final Map<String, double> pending;
  final VoidCallback? onSync;
  final void Function(PwCountLine l)? onCount;
  final void Function(String action)? onAction;

  @override
  Widget build(BuildContext context) {
    final s = stocktake;
    final review = s.status == 'review' || s.status == 'approved';
    return ListView(padding: _pad, children: [
      Row(children: [Expanded(child: Text(_l('pw_count_${s.type}', s.type), style: AppType.bodyStrong(context))), _status(s.status)]),
      _gap,
      if (pending.isNotEmpty)
        _card(context, [
          Row(children: [
            const Icon(Icons.cloud_off_rounded, size: AppSpace.lg),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(gs('pw_offline_saved').replaceAll('{n}', '${pending.length}'), style: AppType.body(context))),
          ]),
          if (onSync != null) ...[_gap, AppButton(label: gs('pw_sync_now'), variant: AppButtonVariant.secondary, icon: Icons.sync_rounded, onPressed: onSync)],
        ]),
      if (s.total > 0)
        Semantics(
          label: gs('pw_progress_n').replaceAll('{n}', '${s.done}').replaceAll('{t}', '${s.total}'),
          child: LinearProgressIndicator(value: s.done / s.total, minHeight: AppSpace.xs),
        ),
      _gap,
      for (final l in s.lines)
        _card(context, [
          Text(l.name, style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            AppStatusBadge(label: '${gs('pw_book')} ${pwQty(l.book)}', dense: true),
            if (pending.containsKey(l.key))
              AppStatusBadge(label: '${gs('pw_counted')} ${pwQty(pending[l.key]!)} · ${gs('pw_on_device')}', tone: AppTone.warning, icon: Icons.cloud_off_rounded, dense: true)
            else
              AppStatusBadge(label: l.counted == null ? gs('pw_not_counted') : '${gs('pw_counted')} ${pwQty(l.counted!)}', dense: true),
            if (review && l.kind != null)
              AppStatusBadge(
                label: '${gs('pw_var_${l.kind}')} ${pwQty(l.variance.abs())}',
                tone: l.kind == 'shortage' ? AppTone.danger : AppTone.info,
                icon: l.kind == 'shortage' ? Icons.remove_circle_outline_rounded : Icons.add_circle_outline_rounded,
                dense: true,
              ),
          ]),
        ], onTap: s.status == 'counting' && onCount != null ? () => onCount!(l) : null),
      _gap,
      if (onAction != null)
        _chips([
          if (s.status == 'planned') AppButton(label: gs('pw_count_start'), onPressed: () => onAction!('start')),
          if (s.status == 'counting') AppButton(label: gs('pw_count_review'), onPressed: () => onAction!('review')),
          if (s.status == 'review') AppButton(label: gs('pw_count_approve'), onPressed: () => onAction!('approve')),
          if (s.status == 'planned' || s.status == 'counting') AppButton(label: gs('pw_cancel'), variant: AppButtonVariant.ghost, onPressed: () => onAction!('cancel')),
        ]),
    ]);
  }
}

class GoStocktakePage extends StatefulWidget {
  const GoStocktakePage({super.key, required this.orgId, required this.id});

  final int orgId;
  final int id;

  @override
  State<GoStocktakePage> createState() => _GoStocktakePageState();
}

class _GoStocktakePageState extends State<GoStocktakePage> {
  final _key = GlobalKey<GoLoaderState<PwStocktake>>();
  Map<String, double> _pending = {};

  @override
  void initState() {
    super.initState();
    PwCountStore.instance.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    PwCountStore.instance.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final p = await PwCountStore.instance.pending(widget.orgId, widget.id);
    if (mounted) setState(() => _pending = {for (final x in p) x.key: x.counted});
  }

  /// Sends what is saved when the phone is online; the page reloads only after the server took something.
  Future<void> _sync() async {
    if ((await PwCountStore.instance.flush()) > 0) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(widget.orgId);
    final id = widget.id;
    return OrgPushedPage(
      title: gs('pw_tile_stocktake'),
      child: GoLoader<PwStocktake>(
        key: _key,
        load: () => api.stocktake(id),
        builder: (context, s, reload) => GoStocktakeBody(
          stocktake: s,
          pending: _pending,
          onSync: AppConnectivity.instance.isOnline ? _sync : null,
          onCount: (l) async {
            final v = double.tryParse(await askText(context, title: '${l.name} (${gs('pw_counted')})') ?? '');
            if (v == null) return;
            // saved on the device first, with its own client id: a lost connection loses nothing, a resend is dropped
            // by the server (PRW-AC18); online it goes out at once, offline the reconnect hook sends it
            await PwCountStore.instance.add(PwPendingCount(orgId: widget.orgId, stocktakeId: id, key: l.key, counted: v, clientId: PwCountStore.newClientId()));
            if (AppConnectivity.instance.isOnline) {
              await _sync();
            } else if (context.mounted) {
              showAppNotice(gs('pw_offline_kept'));
            }
          },
          onAction: (a) async {
            await PwCountStore.instance.flush(); // the review needs every typed count on the server
            if ((await orgCall(() => api.stocktakeAction(id, a), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

class GoStocktakesPage extends StatelessWidget {
  const GoStocktakesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_tile_stocktake'),
        child: GoLoader<List<PwStocktake>>(
          load: GoPrwApi(orgId).stocktakes,
          builder: (context, xs, reload) => xs.isEmpty
              ? AppEmpty(icon: Icons.fact_check_rounded, title: gs('pw_counts_empty'))
              : ListView(padding: _pad, children: [
                  for (final s in xs)
                    _card(context, [
                      Row(children: [Expanded(child: Text(_l('pw_count_${s.type}', s.type), style: AppType.bodyStrong(context))), _status(s.status)]),
                    ], onTap: () async {
                      await goPush(context, GoStocktakePage(orgId: orgId, id: s.id));
                      await reload();
                    }),
                ]),
        ),
      );
}

// ═════ receipts (screen 2), disposals and the stagnant radar (screen 11) ═════

class GoReceiptsBody extends StatelessWidget {
  const GoReceiptsBody({super.key, required this.receipts, this.onPost, this.onDecide, this.onNew});

  final List<PwReceipt> receipts;
  final void Function(PwReceipt r)? onPost;
  final void Function(PwReceipt r)? onDecide;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      if (onNew != null) ...[AppButton(label: gs('pw_receive_new'), icon: Icons.add_rounded, onPressed: onNew), _gap],
      if (receipts.isEmpty) AppEmpty(icon: Icons.move_to_inbox_rounded, title: gs('pw_receipts_empty')),
      for (final r in receipts)
        _card(context, [
          Row(children: [Expanded(child: Text('#${r.id} · ${_l('pw_src_${r.source}', r.source)}', style: AppType.bodyStrong(context))), _status(r.status)]),
          _gap,
          for (final (name, delivered, accepted) in r.lines)
            Text('$name: ${pwQty(delivered)}${accepted == null ? '' : ' · ${gs('pw_accepted')} ${pwQty(accepted)}'}', style: AppType.meta(context)),
          if (r.withdrawBy != null) Text(gs('pw_withdraw_by').replaceAll('{d}', r.withdrawBy!), style: AppType.meta(context)),
          if ((r.status == 'provisional' || r.status == 'under_inspection') && onDecide != null) ...[
            _gap,
            AppButton(label: gs('pw_decide'), variant: AppButtonVariant.secondary, icon: Icons.fact_check_rounded, onPressed: () => onDecide!(r)),
          ],
          if (r.status == 'decided' && onPost != null) ...[_gap, AppButton(label: gs('pw_post_receipt'), onPressed: () => onPost!(r))],
        ]),
    ]);
  }
}

class GoReceiptsPage extends StatelessWidget {
  const GoReceiptsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_tile_receive'),
      child: GoLoader<PwReceiptsData>(
        load: api.receiptsData,
        builder: (context, rs, reload) => GoReceiptsBody(
          receipts: rs.list,
          onNew: () async {
            await goPush(context, GoReceiveWizardPage(orgId: orgId));
            await reload();
          },
          onDecide: (r) async {
            await goPush(context, GoReceiptDecisionPage(orgId: orgId, id: r.id));
            await reload();
          },
          onPost: (r) async {
            if ((await orgCall(() => api.postReceipt(r.id), ok: gs('pw_posted'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

class GoDisposalsBody extends StatelessWidget {
  const GoDisposalsBody({super.key, required this.disposals, required this.stagnant});

  final List<PwDisposal> disposals;
  final List<PwStagnant> stagnant;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _section(context, gs('pw_disposals')),
        if (disposals.isEmpty) Text(gs('pw_none'), style: AppType.meta(context)),
        for (final d in disposals)
          _card(context, [
            Row(children: [Expanded(child: Text('#${d.id} · ${_l('pw_cls_${d.cls}', d.cls)}', style: AppType.bodyStrong(context))), _status(d.status)]),
            if (d.tags.isNotEmpty) Text(d.tags.join('، '), style: AppType.meta(context)),
          ]),
        _section(context, gs('pw_stagnant')),
        if (stagnant.isEmpty) Text(gs('pw_stagnant_empty'), style: AppType.meta(context)),
        for (final s in stagnant)
          _card(context, [
            Text(s.name, style: AppType.bodyStrong(context)),
            Text('${s.warehouse} · ${pwQty(s.qty)} ${s.uom} · ${gs('pw_last_move')} ${s.lastMove}', style: AppType.meta(context)),
          ]),
      ]);
}

class GoDisposalsPage extends StatelessWidget {
  const GoDisposalsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_tile_disposal'),
      child: GoLoader<(List<PwDisposal>, List<PwStagnant>)>(
        load: () async => (await api.disposals(), await api.stagnant()),
        builder: (context, d, _) => GoDisposalsBody(disposals: d.$1, stagnant: d.$2),
      ),
    );
  }
}

// ═════ the needs basket (screen 9, PRW-AC2) and the procurement case (screen 10) ═════

class GoBasketBody extends StatelessWidget {
  const GoBasketBody({super.key, required this.lines, this.selected = const {}, this.onToggle, this.onPlan, this.onCase});

  final List<PwBasketLine> lines;
  final Set<String> selected;
  final void Function(PwBasketLine l)? onToggle;
  final VoidCallback? onPlan;
  final VoidCallback? onCase;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return AppEmpty(icon: Icons.shopping_basket_rounded, title: gs('pw_basket_empty'));
    return ListView(padding: _pad, children: [
      for (final l in lines)
        _card(context, [
          Row(children: [
            Checkbox(value: selected.contains(l.key), onChanged: onToggle == null ? null : (_) => onToggle!(l)),
            Expanded(child: Text('${l.name} · ${pwQty(l.total)} ${l.uom}', style: AppType.bodyStrong(context))),
          ]),
          _chips([
            for (final (unit, q) in l.units) AppStatusBadge(label: '$unit: ${pwQty(q)}', dense: true),
            if (l.urgent) AppStatusBadge(label: gs('pw_urgent'), tone: AppTone.warning, dense: true),
            if (l.commonUse) AppStatusBadge(label: gs('pw_common_use'), tone: AppTone.info, dense: true),
          ]),
        ], onTap: onToggle == null ? null : () => onToggle!(l)),
      _gap,
      _chips([
        if (onPlan != null) AppButton(label: gs('pw_to_plan'), onPressed: selected.isEmpty ? null : onPlan),
        if (onCase != null) AppButton(label: gs('pw_to_case'), variant: AppButtonVariant.secondary, onPressed: selected.isEmpty ? null : onCase),
      ]),
    ]);
  }
}

class GoBasketPage extends StatefulWidget {
  const GoBasketPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoBasketPage> createState() => _GoBasketPageState();
}

class _GoBasketPageState extends State<GoBasketPage> {
  final _sel = <String>{};

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(widget.orgId);
    return OrgPushedPage(
      title: gs('pw_basket_title'),
      child: GoLoader<List<PwBasketLine>>(
        load: api.basket,
        builder: (context, ls, reload) => GoBasketBody(
          lines: ls,
          selected: _sel,
          onToggle: (l) => setState(() => _sel.contains(l.key) ? _sel.remove(l.key) : _sel.add(l.key)),
          onPlan: () async {
            if ((await orgCall(() => api.createPlan(_sel.toList()), ok: gs('saved'))).ok) {
              _sel.clear();
              await reload();
            }
          },
          onCase: () async {
            final subject = await askText(context, title: gs('pw_case_subject'));
            if (subject == null || subject.isEmpty || !context.mounted) return;
            final est = double.tryParse(await askText(context, title: gs('pw_estimate')) ?? '') ?? 0;
            final ids = [for (final l in ls) if (_sel.contains(l.key)) ...l.lineIds];
            if ((await orgCall(() => api.createCase(ids, subject, est), ok: gs('saved'))).ok) {
              _sel.clear();
              await reload();
            }
          },
        ),
      ),
    );
  }
}

AppTone _lightTone(String l) => switch (l) {
      'green' => AppTone.success,
      'amber' => AppTone.warning,
      _ => AppTone.danger,
    };

class GoCaseBody extends StatelessWidget {
  const GoCaseBody({super.key, required this.procCase, this.onMethod, this.more, this.roles = const PwRoles(), this.onAction});

  final PwCase procCase;

  /// The committees, sessions, award window, complaint and orders; null draws the first-pass page only.
  final PwCaseMore? more;
  final PwRoles roles;
  final void Function(String action)? onAction;
  final void Function(PwMethod m)? onMethod;

  @override
  Widget build(BuildContext context) {
    final c = procCase;
    return ListView(padding: _pad, children: [
      _card(context, [
        Text(c.subject, style: AppType.bodyStrong(context)),
        _gap,
        _chips([
          _status(c.status),
          AppStatusBadge(label: '${gs('pw_estimate')}: ${pwQty(c.estimate)}', dense: true),
          AppStatusBadge(label: gs('pw_light_${c.budgetLight}'), tone: _lightTone(c.budgetLight), dense: true),
          if (c.method != null) AppStatusBadge(label: c.method!, tone: AppTone.info, dense: true),
        ]),
        if (c.blocked != null) ...[_gap, Text(c.blocked!, style: AppType.body(context))],
      ]),
      _section(context, gs('pw_steps')),
      for (final (label, done, current) in c.steps)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Row(children: [
            Icon(done ? Icons.check_circle_rounded : (current ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
                size: AppSpace.lg, color: done ? appToneColor(context, AppTone.success) : null),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(label, style: current ? AppType.bodyStrong(context) : AppType.body(context))),
          ]),
        ),
      _section(context, gs('pw_advisor')),
      for (final m in c.methods)
        _card(context, [
          Text(m.name, style: AppType.bodyStrong(context)),
          Text(_l('pw_approver_${m.level}', m.level), style: AppType.meta(context)),
          if (onMethod != null && c.status == 'budget_confirmed') ...[_gap, AppButton(label: gs('pw_choose'), variant: AppButtonVariant.secondary, onPressed: () => onMethod!(m))],
        ]),
      if (c.mofRep || c.stateCouncil)
        _chips([
          if (c.mofRep) AppStatusBadge(label: gs('pw_mof_rep'), tone: AppTone.warning, dense: true),
          if (c.stateCouncil) AppStatusBadge(label: gs('pw_state_council'), tone: AppTone.warning, dense: true),
        ]),
      if (c.offers.isNotEmpty) ...[
        _section(context, gs('pw_offers')),
        for (final o in c.offers)
          _card(context, [
            Row(children: [
              Expanded(child: Text(o.supplier, style: AppType.bodyStrong(context))),
              if (o.id == c.lowestId) AppStatusBadge(label: gs('pw_lowest'), tone: AppTone.success, dense: true),
            ]),
            Text('${pwQty(o.total)}${o.preferred ? ' · ${gs('pw_local_pref')}' : ''}', style: AppType.meta(context)),
          ]),
      ],
      if (more != null) ...pwCaseExtras(context, c, more!, roles, onAction),
    ]);
  }
}

class GoCasePage extends StatelessWidget {
  const GoCasePage({super.key, required this.orgId, required this.caseId});

  final int orgId;
  final int caseId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_case_title'),
      width: AppWidth.reading,
      child: GoLoader<(PwCase, PwCaseMore, PwRoles)>(
        load: () => api.caseFull(caseId),
        builder: (context, d, reload) => GoCaseBody(
          procCase: d.$1,
          more: d.$2,
          roles: d.$3,
          onMethod: (m) => pwChooseMethod(context, api, orgId, d.$1, d.$2, m, reload),
          onAction: (a) => pwRunCaseAction(context, api, orgId, d.$1, d.$2, a, reload),
        ),
      ),
    );
  }
}

class GoCasesPage extends StatelessWidget {
  const GoCasesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_cases_title'),
        child: GoLoader<List<PwCaseRow>>(
          load: GoPrwApi(orgId).cases,
          builder: (context, cs, reload) => cs.isEmpty
              ? AppEmpty(icon: Icons.folder_open_rounded, title: gs('pw_cases_empty'))
              : ListView(padding: _pad, children: [
                  for (final c in cs)
                    _card(context, [
                      Row(children: [Expanded(child: Text(c.subject, style: AppType.bodyStrong(context))), _status(c.status)]),
                      Text(pwQty(c.estimate), style: AppType.meta(context)),
                    ], onTap: () async {
                      await goPush(context, GoCasePage(orgId: orgId, caseId: c.id));
                      await reload();
                    }),
                ]),
        ),
      );
}

// ═════ entries ═════

/// The unit Overview cards of the Warehouses and Procurement units.
List<Widget> goPrwUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.templateKeys.contains('warehouses')) ...[
        AppActionCard(icon: Icons.warehouse_rounded, title: gs('pw_home_title'), subtitle: gs('pw_home_sub'), onTap: () => goPush(context, GoPrwHomePage(orgId: orgId))),
      ],
      if (u.templateKeys.contains('procurement')) ...[
        AppActionCard(icon: Icons.shopping_basket_rounded, title: gs('pw_basket_title'), subtitle: gs('pw_basket_sub'), onTap: () => goPush(context, GoBasketPage(orgId: orgId))),
        AppActionCard(icon: Icons.folder_open_rounded, title: gs('pw_cases_title'), subtitle: gs('pw_cases_sub'), onTap: () => goPush(context, GoCasesPage(orgId: orgId))),
        AppActionCard(icon: Icons.storefront_rounded, title: gs('pw_suppliers_title'), subtitle: gs('pw_suppliers_sub'), onTap: () => goPush(context, GoSuppliersPage(orgId: orgId))),
      ],
      if (u.templateKeys.contains('warehouses') || u.templateKeys.contains('procurement'))
        AppActionCard(icon: Icons.tune_rounded, title: gs('pw_settings_title'), subtitle: gs('pw_settings_sub'), onTap: () => goPush(context, GoPrwSettingsPage(orgId: orgId))),
    ];

/// «عهدتي» on the home of every staff member who holds custody (hidden when nothing is registered on him).
class GoPrwHomeCards extends StatelessWidget {
  const GoPrwHomeCards({super.key, required this.orgId, required this.staff});

  final int orgId;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    if (!staff) return const SizedBox.shrink();
    return FutureBuilder<PwMyCustody>(
      future: () async {
        try {
          return await GoPrwApi(orgId).myCustody();
        } catch (_) {
          return const PwMyCustody();
        }
      }(),
      builder: (context, s) {
        final d = s.data;
        if (d == null || d.groups.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppActionCard(
            icon: Icons.badge_rounded,
            title: gs('pw_mine_title'),
            subtitle: gs('pw_mine_sub'),
            badge: d.pending,
            onTap: () => goPush(context, GoMyCustodyPage(orgId: orgId)),
          ),
          _gap,
        ]);
      },
    );
  }
}
