// lib/features/admin/governance/audit_log_page.dart
//
// The admin activity log (docs/redesign/api/governance.md §2): every write an admin or the super admin made, newest
// first, filtered by text, result, person, action and a day range, 50 at a time with "Load more". A row opens its
// details (the person, the target, the address, the device, what changed; the server never keeps secrets). Times
// through AppTime. Kill switch `admin.audit_log`.
//
// Redesign A2x/f (AdmSupport audit, admin 048): the hero ("who did what, and when") with this week's actions, the
// people in the log and the refused ones; one card with the search, the result chips, Dates and Filters, then the
// rows (glyph, action, person · target, time).
//
// AuditLogTile / AuditLogDetails are the plain-values parts (tested by the layout harness).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;

import '../adm_kit.dart' show admRole;
import '../cfg_common.dart';
import '../sup/sup_kit.dart';
import '../sup/sup_parts_f.dart';
import 'gov_api.dart';

/// "publish_queue.approve" → a translated name when the app knows it, else the server's text as is.
String auditActionLabel(String action) {
  final key = 'ow_al_act_${action.replaceAll('.', '_')}';
  final t = key.tr;
  return t == key ? action : t;
}

IconData _auditIcon(AuditRow row) => switch (row.method) {
      'DELETE' => Icons.delete_outline_rounded,
      'POST' => Icons.add_circle_outline_rounded,
      _ => Icons.edit_outlined,
    };

KitTone _auditTone(BuildContext context, AuditRow row) {
  final k = context.colors.kit;
  if (!row.ok) return k.error;
  return switch (row.method) {
    'DELETE' => k.hotTone,
    'POST' => k.ok,
    _ => k.primaryTone,
  };
}

/// One row: the glyph, the action, the person and the target, the time (a refused one wears its status).
class AuditLogTile extends StatelessWidget {
  const AuditLogTile({super.key, required this.row, this.onTap, this.divider = true});

  final AuditRow row;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return SupListRow(
      icon: _auditIcon(row),
      tone: _auditTone(context, row),
      title: auditActionLabel(row.action),
      meta: [row.actorName, if (row.target.isNotEmpty) row.target].join(' · '),
      divider: divider,
      onTap: onTap,
      end: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        if (row.at != null) Text(mdAgo(row.at), style: AppType.meta(context)),
        if (!row.ok) ...[
          const SizedBox(height: AppSpace.xxs),
          AppStatusBadge(label: '${row.statusCode}', tone: AppTone.danger, dense: true),
        ],
      ]),
    );
  }
}

/// The details of one row (a sheet): the header, four boxes (by, section, device, address), what changed, the rest.
class AuditLogDetails extends StatelessWidget {
  const AuditLogDetails({super.key, required this.row});

  final AuditRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget box(String label, String? value, {bool ltr = false}) => Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            border: Border.all(color: c.divider, width: AppBorder.hairline),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xxs),
            Text((value ?? '').isEmpty ? '—' : value!,
                textDirection: ltr ? TextDirection.ltr : null,
                style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700),
                softWrap: true),
          ]),
        );
    Widget pair(Widget a, Widget b) => LayoutBuilder(
        builder: (context, box) => supPair(box.maxWidth, a, b, min: AppWidth.strip));
    final at = row.at;
    final changes = row.changes.entries.toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SupGlyph(_auditIcon(row), _auditTone(context, row)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(auditActionLabel(row.action), style: AppType.section(context)),
              if (at != null) Text('${mdAgo(at)} · ${AppTime.dateTime(at)}', style: AppType.meta(context)),
            ]),
          ),
        ]),
        AppSpace.gapMd,
        pair(box('ow_al_who'.tr, row.actorRole.isEmpty ? row.actorName : '${row.actorName} (${row.actorRole})'),
            box('ow_al_target'.tr, row.target)),
        AppSpace.gapSm,
        pair(box('ow_al_device'.tr, row.userAgent), box('ow_al_ip'.tr, row.ip, ltr: true)),
        AppSpace.gapSm,
        box('ow_al_result'.tr, '${row.statusCode} · ${(row.ok ? 'ow_al_ok' : 'ow_al_refused').tr}'),
        if ((row.summary ?? '').isNotEmpty) ...[AppSpace.gapSm, box('ow_al_summary'.tr, row.summary)],
        if (changes.isNotEmpty) ...[
          AppSpace.gapMd,
          Text('ow_al_changes'.tr, style: AppType.section(context)),
          AppSpace.gapSm,
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: c.kit.ok.tint,
              border: Border.all(color: c.kit.ok.color, width: AppBorder.hairline),
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              for (final e in changes)
                Text('${e.key}: ${e.value}', style: AppType.body(context).copyWith(color: c.kit.ok.ink), softWrap: true),
            ]),
          ),
        ],
        AppSpace.gapSm,
        Text('${row.method} ${row.path}', textDirection: TextDirection.ltr, style: AppType.meta(context)),
      ]),
    );
  }
}

class AdminAuditLogPage extends StatefulWidget {
  const AdminAuditLogPage({super.key});

  @override
  State<AdminAuditLogPage> createState() => _AdminAuditLogPageState();
}

class _AdminAuditLogPageState extends State<AdminAuditLogPage> {
  final _api = GovApi();
  AuditFilter _f = const AuditFilter();
  AuditFacets _facets = const AuditFacets();
  final List<AuditRow> _rows = [];
  int _page = 1, _total = 0;
  bool _hasMore = false, _loading = true, _more = false;
  Object? _error;

  /// The hero's figures: actions in the last 7 days and refused ones (null until read).
  int? _week, _refused;

  @override
  void initState() {
    super.initState();
    _load();
    _figures();
    _api.facets().then((f) {
      if (mounted) setState(() => _facets = f);
    }).catchError((_) {});
  }

  Future<void> _figures() async {
    final now = DateTime.now();
    try {
      final r = await Future.wait([
        _api.audit(AuditFilter(from: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6))), size: 1),
        _api.audit(const AuditFilter(ok: false), size: 1),
      ]);
      if (mounted) {
        setState(() {
          _week = r[0].total;
          _refused = r[1].total;
        });
      }
    } catch (_) {}
  }

  Future<void> _load({bool more = false}) async {
    setState(() => more ? _more = true : _loading = true);
    try {
      final p = await _api.audit(_f, page: more ? _page + 1 : 1);
      if (!mounted) return;
      setState(() {
        if (!more) _rows.clear();
        _rows.addAll(p.items);
        _page = more ? _page + 1 : 1;
        _total = p.total;
        _hasMore = p.hasMore;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_rows.isEmpty) {
        setState(() => _error = e);
      } else {
        showAppNotice(cfgErrorMessage(e), error: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _more = false;
        });
      }
    }
  }

  void _apply(AuditFilter f) {
    setState(() => _f = f);
    _load();
  }

  Future<void> _refresh() async {
    _figures();
    await _load();
  }

  Future<void> _pickDays() async {
    final now = DateTime.now();
    final from = _f.from, to = _f.to;
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: from != null && to != null ? DateTimeRange(start: from, end: to) : null,
    );
    if (r == null || !mounted) return;
    _apply(_f.copy(from: r.start, to: r.end));
  }

  /// Person and action in one sheet (the card's "Filters").
  Future<void> _filters() async {
    await showAppSheet<void>(
      context,
      (ctx) => AppSheetContent(
        icon: Icons.filter_alt_outlined,
        title: 'a2f_filters'.tr,
        children: [
          AppDropdown<int>(
            key: const ValueKey('audit_log.actor'),
            value: _f.actorId ?? 0,
            decoration: InputDecoration(labelText: 'ow_al_f_actor'.tr),
            items: [
              DropdownMenuItem(value: 0, child: Text('ow_al_everyone'.tr)),
              for (final a in _facets.actors) DropdownMenuItem(value: a.id, child: Text(a.name.isEmpty ? '#${a.id}' : a.name)),
            ],
            onChanged: (v) {
              Navigator.pop(ctx);
              _apply(v == null || v == 0 ? _f.copy(clearActor: true) : _f.copy(actorId: v));
            },
          ),
          AppSpace.gapSm,
          AppDropdown<String>(
            key: const ValueKey('audit_log.action'),
            value: _f.action ?? '',
            decoration: InputDecoration(labelText: 'ow_al_f_action'.tr),
            items: [
              DropdownMenuItem(value: '', child: Text('ow_al_all_actions'.tr)),
              for (final a in _facets.actions) DropdownMenuItem(value: a, child: Text(auditActionLabel(a))),
            ],
            onChanged: (v) {
              Navigator.pop(ctx);
              _apply((v ?? '').isEmpty ? _f.copy(clearAction: true) : _f.copy(action: v));
            },
          ),
          if (!_f.isEmpty || _f.ok != null) ...[
            AppSpace.gapMd,
            AppButton.ghost(
              label: 'ow_al_clear'.tr,
              icon: Icons.filter_alt_off_rounded,
              onPressed: () {
                Navigator.pop(ctx);
                _apply(AuditFilter(q: _f.q));
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _card(BuildContext context) {
    final from = _f.from, to = _f.to;
    final dated = from != null || to != null;
    final days = !dated
        ? 'a2f_dc_dates'.tr
        : '${from == null ? '…' : AppTime.wall(from, pattern: 'd MMM')} – ${to == null ? '…' : AppTime.wall(to, pattern: 'd MMM')}';
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppChoiceChip(label: 'a2f_all'.tr, selected: _f.ok == null, onTap: () => _apply(_f.copy(clearOk: true))),
      AppChoiceChip(label: 'a2f_al_done'.tr, selected: _f.ok == true, onTap: () => _apply(_f.copy(ok: true))),
      AppChoiceChip(label: 'a2f_al_refused'.tr, selected: _f.ok == false, onTap: () => _apply(_f.copy(ok: false))),
      AppChoiceChip(
        label: days,
        icon: Icons.date_range_rounded,
        selected: dated,
        onTap: dated ? () => _apply(_f.copy(clearDays: true)) : _pickDays,
      ),
      AppChoiceChip(
        label: 'a2f_filters'.tr,
        icon: Icons.filter_alt_outlined,
        selected: _f.actorId != null || (_f.action ?? '').isNotEmpty,
        onTap: _filters,
      ),
    ]);
    final search = AppSearchField(
      hint: 'a2f_al_search'.tr,
      dense: true,
      onChanged: (v) => _apply(_f.copy(q: v)),
    );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        search,
        AppSpace.gapSm,
        chips,
        AppSpace.gapSm,
        if (_loading && _rows.isEmpty)
          const AppListSkeleton(withAvatar: false, padding: EdgeInsets.zero)
        else if (_rows.isEmpty)
          AppEmpty(icon: Icons.history_rounded, title: 'ow_al_empty'.tr, message: 'ow_al_empty_d'.tr)
        else
          for (var i = 0; i < _rows.length; i++)
            AuditLogTile(
              row: _rows[i],
              divider: i < _rows.length - 1,
              onTap: () => showAppSheet<void>(context, (_) => AuditLogDetails(row: _rows[i])),
            ),
        if (_hasMore) ...[
          AppSpace.gapSm,
          Center(
            child: AppButton.secondary(
                label: 'ow_al_more'.tr, icon: Icons.expand_more_rounded, busy: _more, onPressed: _more ? null : () => _load(more: true)),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    String fig(int? v) => v == null ? '—' : supNumber(v);
    final found = countText(_total,
        ar1: 'نتيجة واحدة', ar2: 'نتيجتان', arFew: '{n} نتائج', arMany: '{n} نتيجة', en1: 'One result', en: '{n} results');
    return SupPage(
      pageKey: const ValueKey(kAuditLogKey),
      role: admRole(context),
      title: 'ow_al_title'.tr,
      kicker: 'ow_al_title'.tr,
      headline: 'a2f_al_head'.tr,
      line: _loading && _rows.isEmpty ? 'a2f_al_line'.tr : '${'a2f_al_line'.tr} $found.',
      onRefresh: _refresh,
      helpPageId: 'admin.users',
      width: AppWidth.content,
      stats: [
        AppHeroStat(value: fig(_week), label: 'a2f_al_week'.tr),
        AppHeroStat(value: supNumber(_facets.actors.length), label: 'a2f_al_people'.tr),
        AppHeroStat(value: fig(_refused), label: 'a2f_al_refused'.tr),
        AppHeroStat(value: supNumber(_facets.actions.length), label: 'a2f_al_kinds'.tr),
      ],
      body: _error != null && _rows.isEmpty
          ? cfgErrorState(_error, onRetry: _load)
          : ListView(padding: SupPage.bodyPadding(context), children: [_card(context)]),
    );
  }
}
