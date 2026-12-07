// lib/features/admin/governance/audit_log_page.dart
//
// The admin activity log (docs/redesign/api/governance.md §2; AdmSupport audit, admin 048): every write an admin or the
// super admin made, newest first, 50 a page, as sentences (audit_words.dart). The area chips, the text and the days
// narrow it; the result, the person and the exact action are in the filter sheet behind the three dots. A row opens
// beside the list (a page on a phone): who, the area, the device, the address, and what changed (the server never keeps
// secrets). Times through AppTime. Kill switch `admin.audit_log`.
//
// AuditLogTable / AuditLogDetails are the plain-values parts (tested by the layout harness).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart' show EntityNavigator;
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;

import '../adm_kit.dart';
import '../cfg_common.dart';
import 'audit_words.dart';
import 'gov_api.dart';

export 'audit_words.dart' show auditActionLabel;

KitTone _auditTone(BuildContext context, AuditRow row) {
  final k = context.colors.kit;
  if (!row.ok) return k.error;
  return switch (auditArea(row.action)) {
    'approvals' => k.ok,
    'accounts' => k.warmTone,
    'courses' => k.accent(AppAccent.sky),
    'exports' => k.accent(AppAccent.grape),
    'messages' => k.accent(AppAccent.mint),
    'money' => k.accent(AppAccent.sun),
    'security' => k.accent(AppAccent.pink),
    _ => k.primaryTone,
  };
}

String _target(AuditRow r) => (r.targetName ?? '').isNotEmpty ? r.targetName! : (r.targetId == null ? '' : '#${appDigits(r.targetId!)}');

/// The rows as the design's table.
class AuditLogTable extends StatelessWidget {
  const AuditLogTable({super.key, required this.rows, required this.onTap, this.selected, this.open = false});

  final List<AuditRow> rows;
  final ValueChanged<AuditRow> onTap;
  final int? selected;
  final bool open;

  @override
  Widget build(BuildContext context) => AdmTable<AuditRow>(
        rows: rows,
        rowId: (r) => r.id,
        open: open,
        selected: (r) => r.id == selected,
        onTap: onTap,
        columns: [
          AdmCol(
            label: 'ad6_al_op'.tr,
            flex: 5,
            cell: (context, r) => AdmTwoLines(
              leading: AdmGlyph(auditIcon(r.action), _auditTone(context, r), size: AppTouch.min - AppSpace.sm),
              title: auditTitle(r),
              line: [
                if (_target(r).isNotEmpty) _target(r),
                if (open || MediaQuery.sizeOf(context).width < AppWidth.phoneMax) r.actorName,
              ].join('، '),
            ),
          ),
          AdmCol(
            label: 'ow_al_who'.tr,
            flex: 2,
            whileOpen: false,
            phone: false,
            cell: (context, r) => Text(r.actorName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
          ),
          AdmCol(
            label: 'ad6_al_area'.tr,
            flex: 2,
            whileOpen: false,
            phone: false,
            cell: (_, r) => AppStatusBadge(label: auditAreaLabel(auditArea(r.action)), dense: true),
          ),
          AdmCol(
            label: 'ad6_al_time'.tr,
            flex: 2,
            cell: (context, r) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (r.at != null) Text(mdAgo(r.at), style: AppType.meta(context)),
              if (!r.ok) AppStatusBadge(label: 'a2f_al_refused'.tr, tone: AppTone.danger, dense: true),
            ]),
          ),
        ],
      );
}

/// One row opened: who, the area, the device, the address, what changed.
class AuditLogDetails extends StatelessWidget {
  const AuditLogDetails({super.key, required this.row, this.onClose});

  final AuditRow row;
  final VoidCallback? onClose;

  EntityRef? get _entity {
    final id = int.tryParse(row.targetId ?? '');
    if (id == null || auditIcon(row.action) == Icons.delete_outline_rounded) return null;
    return switch (row.targetType) {
      'course' || 'courses' => EntityRef(EntityKind.course, id),
      'category' || 'categories' => EntityRef(EntityKind.category, id),
      'teacher' || 'teachers' => EntityRef(EntityKind.teacher, id),
      'student' || 'students' => EntityRef(EntityKind.student, id),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final at = row.at;
    var before = row.before, changes = row.changes;
    // "pending → published" of a server without `before`: its two sides
    if (before == null && changes.values.any((v) => '$v'.contains('→'))) {
      before = {for (final e in changes.entries) if ('${e.value}'.contains('→')) e.key: '${e.value}'.split('→').first.trim()};
      changes = {for (final e in changes.entries) e.key: '${e.value}'.contains('→') ? '${e.value}'.split('→').last.trim() : e.value};
    }
    final after = changes.isNotEmpty ? auditChanges(changes) : (row.summary ?? '');
    final role = row.actorRole.isEmpty ? null : 'role_${row.actorRole.replaceAll('-', '_')}'.tr;
    final entity = _entity;
    return AdmPane(
      leading: AdmGlyph(auditIcon(row.action), _auditTone(context, row)),
      title: auditTitle(row),
      subtitle: at == null ? null : '${mdAgo(at)}، ${appDigits(AppTime.dateTime(at))}',
      onClose: onClose,
      children: [
        AdmFactGrid(facts: [
          AdmFact(label: 'ow_al_who'.tr, value: [row.actorName, ?role].join('، ')),
          AdmFact(label: 'ad6_al_area'.tr, value: auditAreaLabel(auditArea(row.action))),
          AdmFact(label: 'ow_al_device'.tr, value: auditDevice(row.userAgent) ?? '—'),
          AdmFact(label: 'ow_al_ip'.tr, value: auditIp(row.ip) ?? '—', ltr: true),
          if (_target(row).isNotEmpty) AdmFact(label: 'ow_al_target'.tr, value: _target(row)),
          if (!row.ok) AdmFact(label: 'ow_al_result'.tr, value: '${'ow_al_refused'.tr} (${appDigits('${row.statusCode}')})'),
        ]),
        if (after.isNotEmpty || before != null) ...[
          AdmSecHeading(title: 'ad6_al_changed'.tr),
          AdmBeforeAfter(before: before == null ? null : appDigits(auditChanges(before)), after: appDigits(after)),
        ],
        if (entity != null)
          AppButton.secondary(
            label: 'ad6_al_open_${entity.kind.name}'.tr,
            icon: Icons.open_in_new_rounded,
            size: AppButtonSize.sm,
            expand: true,
            onPressed: () => EntityNavigator.open(context, entity),
          ),
        Text('${row.method} ${row.path}', textDirection: TextDirection.ltr, style: AppType.meta(context)),
      ],
    );
  }
}

class AdminAuditLogPage extends StatefulWidget {
  const AdminAuditLogPage({super.key});

  @override
  State<AdminAuditLogPage> createState() => _AdminAuditLogPageState();
}

class _AdminAuditLogPageState extends State<AdminAuditLogPage> {
  static const _size = 50;

  final _api = GovApi();
  AuditFilter _f = const AuditFilter();
  AuditFacets _facets = const AuditFacets();
  List<AuditRow> _rows = const [];
  int _page = 1, _total = 0, _gen = 0;
  bool _loading = true;
  Object? _error;

  /// The open row; null: the first one, until the person closes it.
  int? _open;
  bool _closed = false;

  /// The hero's figures (null until read): the last 7 days, and of them the exports and the approvals; every refused one.
  int? _week, _exports, _approvals, _refused;

  @override
  void initState() {
    super.initState();
    _load();
    _figures();
    _api.facets().then((f) {
      if (mounted) setState(() => _facets = f);
    }).catchError((_) {});
  }

  static DateTime get _weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
  }

  Future<void> _figures() async {
    final from = _weekStart;
    try {
      final r = await Future.wait([
        _api.audit(AuditFilter(from: from), size: 1),
        _api.audit(AuditFilter(from: from, action: 'export'), size: 1),
        _api.audit(AuditFilter(from: from, action: 'approve'), size: 1),
        _api.audit(const AuditFilter(ok: false), size: 1),
      ]);
      if (!mounted) return;
      setState(() {
        _week = r[0].total;
        _exports = r[1].total;
        _approvals = r[2].total;
        _refused = r[3].total;
      });
    } catch (_) {}
  }

  Future<void> _load({int page = 1}) async {
    final gen = ++_gen;
    setState(() => _loading = true);
    try {
      final p = await _api.audit(_f, page: page, size: _size);
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows = p.items;
        _page = page;
        _total = p.total;
        _error = null;
        _open = null;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      if (_rows.isEmpty) {
        setState(() => _error = e);
      } else {
        showAppNotice(cfgErrorMessage(e), error: true);
      }
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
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

  /// What the filter holds, up to 1,000 rows.
  Future<void> _export() async {
    final rows = <AuditRow>[];
    try {
      for (var p = 1; p <= 1000 ~/ _size; p++) {
        final r = await _api.audit(_f, page: p, size: _size);
        rows.addAll(r.items);
        if (!r.hasMore) break;
      }
    } catch (e) {
      showAppNotice(cfgErrorMessage(e), error: true);
      return;
    }
    if (!mounted) return;
    await showAppExportSheet(
      context,
      bilingualExport(() => AppTableExport(
            id: 'admin.audit_log',
            title: 'ow_al_title'.tr,
            columns: [
              AppExportColumn('at', 'ad6_al_time'.tr, type: AppColType.dateTime),
              AppExportColumn('op', 'ad6_al_op'.tr, locked: true, total: AppTotal.count),
              AppExportColumn('target', 'ow_al_target'.tr),
              AppExportColumn('who', 'ow_al_who'.tr),
              AppExportColumn('area', 'ad6_al_area'.tr),
              AppExportColumn('changes', 'ad6_al_changed'.tr),
              AppExportColumn('result', 'ow_al_result'.tr, visible: false),
            ],
            rows: [
              for (final r in rows)
                {
                  'at': r.at?.toIso8601String(),
                  'op': auditTitle(r),
                  'target': (r.targetName ?? '').isNotEmpty ? r.targetName : (r.targetId == null ? '' : '#${r.targetId}'),
                  'who': r.actorName,
                  'area': auditAreaLabel(auditArea(r.action)),
                  'changes': auditChanges(r.changes),
                  'result': (r.ok ? 'ow_al_ok' : 'ow_al_refused').tr,
                },
            ],
          )),
    );
  }

  /// The result, the person and the exact action in one sheet.
  Future<void> _filters() async {
    await showAppSheet<void>(
      context,
      (ctx) => AppSheetContent(
        icon: Icons.filter_alt_outlined,
        title: 'a2f_filters'.tr,
        children: [
          AppTabs(
            expand: true,
            items: [AppTabItem('a2f_all'.tr), AppTabItem('a2f_al_done'.tr), AppTabItem('a2f_al_refused'.tr)],
            index: _f.ok == null ? 0 : (_f.ok! ? 1 : 2),
            onChanged: (i) {
              Navigator.pop(ctx);
              _apply(i == 0 ? _f.copy(clearOk: true) : _f.copy(ok: i == 1));
            },
          ),
          AppSpace.gapSm,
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
            value: _facets.actions.contains(_f.action) ? _f.action : '',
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

  void _tap(AuditRow r, bool split) {
    if (split) {
      setState(() {
        _open = r.id;
        _closed = false;
      });
    } else {
      admPushPane<void>(context, title: 'ad6_al_details'.tr, builder: (_) => AuditLogDetails(row: r));
    }
  }

  Widget _card(BuildContext context, bool split, AuditRow? open) {
    final from = _f.from, to = _f.to;
    final dated = from != null || to != null;
    final days = !dated
        ? 'a2f_dc_dates'.tr
        : appDigits('${from == null ? '…' : AppTime.wall(from, pattern: 'd MMM')} – ${to == null ? '…' : AppTime.wall(to, pattern: 'd MMM')}');
    final area = auditAreas.where((a) => a.$2 == _f.action).firstOrNull;
    final exact = area == null && (_f.action ?? '').isNotEmpty;
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.phoneMax;
    final Widget body;
    if (_rows.isEmpty) {
      body = _loading
          ? const AppListSkeleton(withAvatar: false, padding: EdgeInsets.zero)
          : AppEmpty(icon: Icons.history_rounded, title: 'ow_al_empty'.tr, message: 'ow_al_empty_d'.tr);
    } else {
      body = AuditLogTable(rows: _rows, selected: open?.id, open: open != null, onTap: (r) => _tap(r, split));
    }
    return AdmListCard(children: [
      AdmToolbar(
        search: AppSearchField(
          hint: 'a2f_al_search'.tr,
          onChanged: (v) {
            if (v.trim() != (_f.q ?? '')) _apply(_f.copy(q: v.trim()));
          },
        ),
        trailing: [
          AdmFiltersChip(
            label: days,
            icon: Icons.date_range_rounded,
            count: dated ? 1 : 0,
            onTap: dated ? () => _apply(_f.copy(clearDays: true)) : _pickDays,
          ),
          if (wide) AdmFiltersChip(label: 'md_p5_export'.tr, icon: Icons.file_download_outlined, count: 0, onTap: _export),
        ],
        menu: AdmTableMenu(items: [
          AdmMenuItem(icon: Icons.filter_alt_outlined, label: 'a2f_filters'.tr, onTap: _filters),
          AdmMenuItem(icon: Icons.file_download_outlined, label: 'md_p5_export'.tr, onTap: _export),
        ]),
      ),
      Wrap(spacing: AppSpace.xxs + AppSpace.hair, runSpacing: AppSpace.xxs, children: [
        AppChoiceChip(label: 'a2f_all'.tr, selected: (_f.action ?? '').isEmpty, onTap: () => _apply(_f.copy(clearAction: true))),
        for (final a in auditAreas) AppChoiceChip(label: auditAreaLabel(a.$1), selected: area == a, onTap: () => _apply(_f.copy(action: a.$2))),
        if (exact) AdmFilterTag(label: auditActionLabel(_f.action!), onClear: () => _apply(_f.copy(clearAction: true))),
        if (_f.actorId != null)
          AdmFilterTag(
            label: _facets.actors.where((a) => a.id == _f.actorId).firstOrNull?.name ?? '#${_f.actorId}',
            onClear: () => _apply(_f.copy(clearActor: true)),
          ),
        if (_f.ok != null) AdmFilterTag(label: (_f.ok! ? 'a2f_al_done' : 'a2f_al_refused').tr, onClear: () => _apply(_f.copy(clearOk: true))),
      ]),
      body,
      if (_total > 0) AdmPager(page: _page, pages: (_total / _size).ceil(), total: _total, size: _size, onPage: (p) => _load(page: p)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    String fig(int? v) => v == null ? '—' : appNumber(v);
    final open = _closed ? null : _rows.where((r) => r.id == _open).firstOrNull ?? _rows.firstOrNull;
    return AdmPage(
      pageKey: const ValueKey(kAuditLogKey),
      title: 'ow_al_title'.tr,
      kicker: 'ow_al_title'.tr,
      headline: 'a2f_al_head'.tr,
      subtitle: 'a2f_al_line'.tr,
      onRefresh: _refresh,
      helpPageId: 'admin.users',
      width: AppWidth.full,
      ride: true,
      stats: [
        AppHeroStat(value: fig(_week), label: 'a2f_al_week'.tr),
        AppHeroStat(
          value: appNumber(_facets.actors.length),
          label: countText(_facets.actors.length, ar1: 'مشرف في السجل', ar2: 'مشرفان في السجل', arFew: 'مشرفين في السجل', arMany: 'مشرفًا في السجل', en1: 'admin in the log', en: 'admins in the log'),
        ),
        AppHeroStat(value: fig(_exports), label: 'ad6_al_exports'.tr, onTap: () => _apply(AuditFilter(from: _weekStart, to: DateTime.now(), action: 'export'))),
        if ((_refused ?? 0) > 0 && (_approvals ?? 0) == 0)
          AppHeroStat(value: fig(_refused), label: 'a2f_al_refused'.tr, onTap: () => _apply(const AuditFilter(ok: false)))
        else
          AppHeroStat(value: fig(_approvals), label: 'ad6_al_approvals'.tr, onTap: () => _apply(AuditFilter(from: _weekStart, to: DateTime.now(), action: 'approve'))),
      ],
      body: AdmSplit(
        pane: open == null ? null : AuditLogDetails(key: ValueKey('audit-${open.id}'), row: open, onClose: () => setState(() => _closed = true)),
        children: (context, split) => [
          if (_error != null && _rows.isEmpty)
            AppCard(child: cfgErrorState(_error, onRetry: _load))
          else
            _card(context, split, split ? open : null),
        ],
      ),
    );
  }
}
