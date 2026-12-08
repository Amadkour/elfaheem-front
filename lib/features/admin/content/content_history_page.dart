// lib/features/admin/content/content_history_page.dart — the content's change history: who changed what and when, each
// field before and after, newest first; undo a change, or bring a version back, after a confirmation (a revert is itself
// in the history). Opened for everything, for one bank, or for one row of it. The hub switches and the decisions on
// reported questions are listed too and change back on their own pages. Server: ../back/docs/hubs/api_content.md §4.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'package:flutter_education_app/features/games/admin/v4/editors/ed_kit.dart' show EdSelect;
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hubs_json.dart';

import '../adm_kit.dart';
import '../sup/sup_parts_d.dart' show SupConsequence, showSupConfirm;
import 'content_words.dart';

const kContentActions = ['create', 'update', 'delete', 'restore', 'review', 'revert', 'import'];

(IconData, KitTone) _mark(BuildContext context, String action) {
  final k = context.colors.kit;
  return switch (action) {
    'create' => (Icons.add_rounded, k.ok),
    'delete' => (Icons.delete_outline_rounded, k.error),
    'restore' => (Icons.restore_from_trash_outlined, k.accent(AppAccent.mint)),
    'review' => (Icons.fact_check_outlined, k.accent(AppAccent.grape)),
    'revert' => (Icons.settings_backup_restore_rounded, k.warn),
    'import' => (Icons.upload_file_rounded, k.accent(AppAccent.sky)),
    _ => (Icons.edit_outlined, k.primaryTone),
  };
}

String _table(String t) => contentWord('cm_tb_$t', t);

/// "Edited: Reminder, Surah Ash-Sharh, ayah 5"; its number when the server does not say what it is about.
String contentRevisionTitle(ContentRevision r) {
  final what = contentWord('cm_tb1_${r.table}', _table(r.table)), about = r.label.text;
  // a reference's numbers follow the app; a question or a title keeps its own
  final own = const {'reminders', 'quran_notes'}.contains(r.table) ? appDigits(about) : about;
  return '${contentWord('cm_a_${r.action}', r.action)}: '
      '${about.isNotEmpty ? '$what${AppConfig.lang == 'ar' ? '، ' : ', '}$own' : r.table == 'hub_switches' ? what : '$what ${appDigits(r.rowId)}'}';
}

class ContentHistoryPage extends StatefulWidget {
  const ContentHistoryPage({super.key, this.table, this.rowId, this.api});

  /// Opened on one bank, or on one row of it.
  final String? table, rowId;
  final AdminContentApi? api;

  @override
  State<ContentHistoryPage> createState() => _ContentHistoryPageState();
}

class _ContentHistoryPageState extends State<ContentHistoryPage> {
  static const _size = 50;

  late final AdminContentApi _api = widget.api ?? AdminContentApi();
  late String? _tableKey = widget.table;
  String? _action;
  List<ContentRevision> _rows = const [];
  List<String> _tables = const [];
  int _page = 1, _total = 0, _gen = 0;
  bool _loading = true, _closed = false;
  String? _error;
  int? _open;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int page = 1}) async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.revisions(table: _tableKey, rowId: widget.rowId, action: _action, skip: (page - 1) * _size, limit: _size);
      if (!mounted || gen != _gen) return;
      setState(() {
        _rows = r.page.items;
        _total = r.page.total;
        _tables = r.tables;
        _page = page;
        _open = null;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      final text = contentErrorText(e);
      setState(() => _error = text);
      if (_rows.isNotEmpty) showAppNotice(text, error: true);
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  void _narrow({String? table, String? action}) {
    setState(() {
      _tableKey = table;
      _action = action;
      _rows = const [];
    });
    _load();
  }

  /// [after]: that version again; otherwise as it was before the change.
  Future<bool> _revert(BuildContext context, ContentRevision r, bool after) async {
    final ok = await showSupConfirm(
      context,
      title: (after ? 'cm_back_title' : 'cm_undo_title').tr,
      message: contentRevisionTitle(r),
      confirmLabel: (after ? 'cm_back' : 'cm_undo').tr,
      icon: Icons.settings_backup_restore_rounded,
      consequences: [
        SupConsequence((after ? 'cm_back_c1' : (r.action == 'create' || r.action == 'import' ? 'cm_undo_create' : 'cm_undo_c1')).tr, warn: true),
        SupConsequence('cm_undo_c2'.tr),
      ],
    );
    if (!ok) return false;
    try {
      await _api.revert(r.id, after: after);
      showAppNotice('cm_undone'.tr);
      if (mounted) _load();
      return true;
    } catch (e) {
      showAppNotice(contentErrorText(e), error: true);
      return false;
    }
  }

  Widget _pane(BuildContext context, ContentRevision r, {VoidCallback? onClose, VoidCallback? onDone}) => ContentRevisionPane(
        key: ValueKey('content.rev.pane.${r.id}'),
        revision: r,
        onClose: onClose,
        onRevert: !r.revertible || !contentCanEdit()
            ? null
            : (after) async {
                if (await _revert(context, r, after)) onDone?.call();
              },
      );

  void _tap(ContentRevision r, bool split) {
    if (split) {
      setState(() {
        _open = r.id;
        _closed = false;
      });
      return;
    }
    admPushPane<void>(
      context,
      title: 'cm_changes'.tr,
      builder: (ctx) => _pane(ctx, r, onDone: () {
        if (ctx.mounted) Navigator.of(ctx).maybePop();
      }),
    );
  }

  Widget _row(ContentRevision r, bool split, int? open) {
    final (icon, tone) = _mark(context, r.action);
    final fields = r.changes.keys.map(contentFieldName).toSet().toList();
    final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
    return AdmPickRow(
      key: ValueKey('content.rev.${r.id}'),
      leading: AdmGlyph(icon, tone),
      title: contentRevisionTitle(r),
      line: [
        r.actorName.isEmpty ? 'cm_by_system'.tr : r.actorName,
        if (r.table != 'hub_switches' && r.action == 'update' && fields.isNotEmpty) fields.take(4).join(sep),
      ].join(sep),
      end: r.at == null ? null : Text(mdAgo(r.at), style: AppType.meta(context)),
      selected: split && r.id == open,
      onTap: () => _tap(r, split),
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = _closed ? null : _rows.where((r) => r.id == _open).firstOrNull ?? _rows.firstOrNull;
    final one = widget.rowId != null;
    return AdmPage(
      pageKey: const ValueKey(kContentManagerFeature),
      title: 'cm_history'.tr,
      kicker: 'cm_history'.tr,
      headline: (one ? 'cm_history_one' : 'cm_history_head').tr,
      subtitle: 'cm_history_line'.tr,
      helpPageId: 'admin.content_history',
      width: AppWidth.full,
      ride: true,
      onRefresh: _load,
      stats: [AppHeroStat(value: _loading && _rows.isEmpty ? '—' : appNumber(_total), label: 'cm_stat_changes'.tr)],
      body: AdmSplit(
        pane: open == null ? null : _pane(context, open, onClose: () => setState(() => _closed = true)),
        children: (context, split) => [
          AdmListCard(children: [
            LayoutBuilder(builder: (context, box) {
              final w = one || box.maxWidth < AppWidth.strip ? box.maxWidth : ((box.maxWidth - AppSpace.sm) / 2).floorToDouble();
              final known = {..._tables, ?_tableKey, if (_tables.isNotEmpty) 'question_stats'};
              return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                if (!one)
                  SizedBox(
                    width: w,
                    child: EdSelect<String>(
                      key: const ValueKey('content.rev.table'),
                      label: 'cm_f_table'.tr,
                      value: _tableKey ?? '',
                      options: [('', 'cm_all'.tr), for (final t in known) (t, _table(t))],
                      onChanged: (v) => _narrow(table: v.isEmpty ? null : v, action: _action),
                    ),
                  ),
                SizedBox(
                  width: w,
                  child: EdSelect<String>(
                    key: const ValueKey('content.rev.action'),
                    label: 'cm_f_action'.tr,
                    value: _action ?? '',
                    options: [('', 'cm_all'.tr), for (final a in kContentActions) (a, contentWord('cm_a_$a', a))],
                    onChanged: (v) => _narrow(table: _tableKey, action: v.isEmpty ? null : v),
                  ),
                ),
              ]);
            }),
            if (_error != null && _rows.isEmpty)
              AppErrorState(message: _error, onRetry: _load)
            else if (_loading && _rows.isEmpty)
              const AppListSkeleton(padding: EdgeInsets.zero)
            else if (_rows.isEmpty)
              AppEmpty(
                icon: Icons.history_rounded,
                title: 'cm_history_empty'.tr,
                message: 'cm_history_empty_d'.tr,
                actionLabel: _action != null || !one && _tableKey != null ? 'cm_clear_filters'.tr : null,
                onAction: _action != null || !one && _tableKey != null ? () => _narrow(table: one ? widget.table : null) : null,
              )
            else
              for (final r in _rows) _row(r, split, open?.id),
            if (_total > _size) AdmPager(page: _page, pages: (_total / _size).ceil(), total: _total, size: _size, onPage: (p) => _load(page: p)),
          ]),
        ],
      ),
    );
  }
}

/// One change: who, when, each field before and after, and the two ways back.
class ContentRevisionPane extends StatefulWidget {
  const ContentRevisionPane({super.key, required this.revision, this.onClose, this.onRevert});

  final ContentRevision revision;
  final VoidCallback? onClose;

  /// Null: not revertible from here, or not by this person.
  final Future<void> Function(bool after)? onRevert;

  @override
  State<ContentRevisionPane> createState() => _ContentRevisionPaneState();
}

class _ContentRevisionPaneState extends State<ContentRevisionPane> {
  /// Columns that say nothing to a person.
  static const _quiet = {'id', 'created_at', 'updated_at', 'created_by', 'updated_by', 'rev', 'content_hash', 'seed_key', 'edited_by_admin',
    'reviewed_by', 'ref', 'source_key'};

  bool _busy = false;

  Future<void> _go(bool after) async {
    setState(() => _busy = true);
    await widget.onRevert!(after);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.revision;
    final (icon, tone) = _mark(context, r.action);
    final at = r.at;
    final fresh = r.action == 'create' || r.action == 'import';
    final changes = [
      for (final e in r.changes.entries)
        if (!_quiet.contains(e.key) && !(fresh && (e.value.after == null || e.value.after == ''))) e,
    ];
    return AdmPane(
      leading: AdmGlyph(icon, tone),
      title: contentRevisionTitle(r),
      subtitle: at == null ? null : '${mdAgo(at)} · ${appDigits(AppTime.dateTime(at))}',
      onClose: widget.onClose,
      children: [
        AdmFactGrid(facts: [
          AdmFact(label: 'cm_f_who'.tr, value: r.actorName.isEmpty ? 'cm_by_system'.tr : r.actorName),
          AdmFact(label: 'cm_f_version'.tr, value: appNumber(r.rev)),
        ]),
        if ((r.note ?? '').isNotEmpty) AdmFact(label: 'cm_f_note'.tr, value: contentRevisionNote(r.note!), whole: true),
        if (changes.isNotEmpty) AdmSecHeading(title: 'cm_what_changed'.tr),
        for (final e in changes)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(contentFieldName(e.key), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.xxs),
            AdmBeforeAfter(before: fresh ? null : _value(e.key, e.value.before), after: _value(e.key, e.value.after)),
          ]),
        if (widget.onRevert != null)
          AdmDecision(children: [
            Text('cm_undo_d'.tr, style: AppType.meta(context)),
            AppButton.primary(
              key: const ValueKey('content.rev.undo'),
              label: 'cm_undo'.tr,
              icon: Icons.settings_backup_restore_rounded,
              expand: true,
              busy: _busy,
              onPressed: _busy ? null : () => _go(false),
            ),
            if (r.action != 'delete')
              AppButton.ghost(key: const ValueKey('content.rev.back'), label: 'cm_back'.tr, onPressed: _busy ? null : () => _go(true)),
          ])
        else if (!r.revertible)
          Text((r.table == 'hub_switches' ? 'cm_no_revert_switch' : 'cm_no_revert').tr, style: AppType.meta(context)),
      ],
    );
  }

  /// A long list or a nested value in words, one line each; nothing of it is hidden.
  static String _value(String field, Object? v) {
    String one(Object? x) {
      if (x is Map) return [for (final e in hubMap(x).entries) if (e.value != null && e.value != '') '${contentFieldName(e.key)}: ${one(e.value)}'].join(' · ');
      if (x is List) return x.map(one).join(' · ');
      return contentValueText(field, x);
    }

    if (v is List) return v.isEmpty ? '—' : v.map((x) => '• ${one(x)}').join('\n');
    return v is Map ? one(v) : contentValueText(field, v);
  }
}
