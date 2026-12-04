// lib/features/admin/admin_datacenter_page.dart
//
//   DataCenterPage          every dataset in one place — KPIs, "by status", 30-day activity, search, dates, table,
//                           export (Excel / PDF / Word); parents: template + import. Platform admins: everything;
//                           organization staff: their organization (orgId) with their rights.
//   AdminRequirementsPage   the platform asks its users to acknowledge / read something (home "needs your action")
library;

import 'dart:typed_data';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../org/org_common.dart' show openFileUrl;
import '../org/org_providers.dart' show OrgApi;
import '../org/org_ui.dart';
import 'admin_common.dart';
import 'admin_labels.dart';
import 'admin_page.dart';
import 'adm_kit.dart' show AdmPage, admRole;
import 'sup/sup_kit.dart' show SupCard, SupPage;
import 'sup/sup_parts_f.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/design/app_kit.dart';

class DataCenterPage extends StatefulWidget {
  const DataCenterPage({super.key, this.orgId, this.embedded = false});
  final int? orgId;
  final bool embedded;     // inside an organization page (no own app bar)

  @override
  State<DataCenterPage> createState() => _DataCenterPageState();
}

/// The icon of a dataset's tile (the reference's `AdmData` picker).
IconData _setIcon(String key) => switch (key) {
      'users' => Icons.people_alt_outlined,
      'parents' => Icons.family_restroom_rounded,
      'app_complaints' => Icons.chat_bubble_outline_rounded,
      'org_complaints' => Icons.domain_rounded,
      'requests' => Icons.assignment_outlined,
      'questionnaires' => Icons.poll_outlined,
      'ads' => Icons.campaign_outlined,
      _ => Icons.dataset_outlined,
    };

class _DataCenterPageState extends State<DataCenterPage> {
  static const _base = '/api/v1/datacenter';
  final _api = ApiClient();
  List<Map<String, dynamic>> _sets = const [];
  bool _setsLoading = true;
  Object? _setsError;
  String? _key;
  Map<String, dynamic>? _data;
  final List<Map<String, dynamic>> _rows = [];
  int _page = 1;
  bool _loading = false;
  Object? _error;
  String _search = '';
  DateTimeRange? _range;
  DateTime? _loadedAt;
  // a slow answer of an earlier dataset / search must never land in the one on screen
  int _seq = 0;
  bool _designing = false, _importing = false;

  /// The breakdown filter (the server's `status` parameter filters by the summary's field).
  String? _status;

  /// The breakdown's values before a filter narrowed them: the filter sheet's choices.
  List<String> _byKeys = const [];

  /// Columns hidden on screen ("Columns"); the export's own columns live in its design.
  final Set<String> _hidden = {};

  /// Exports in this calendar month (GET /exports/log total); null = unknown (no right to read the log).
  int? _monthExports;

  Map<String, dynamic> get _q => {
        'org_id': ?widget.orgId,
        if (_search.isNotEmpty) 'search': _search,
        if (_status != null) 'status': _status,
        if (_range != null) 'date_from': _range!.start.toIso8601String().substring(0, 10),
        if (_range != null) 'date_to': _range!.end.toIso8601String().substring(0, 10),
      };

  bool get _super => admRole(context) == AppRoleAccent.superAdmin;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init();
      if (!widget.embedded) _loadMonthExports();
    });
  }

  Future<void> _loadMonthExports() async {
    final now = DateTime.now().toUtc();
    try {
      final r = await _api.get('/api/v1/exports/log', queryParams: {
        'org_id': ?widget.orgId,
        'date_from': DateTime.utc(now.year, now.month).toIso8601String(),
        'page': 1,
        'size': 1,
      });
      if (mounted && r is Map) setState(() => _monthExports = asInt(r['total']));
    } catch (_) {
      // the log is for admins only: the figure just stays away
    }
  }

  Future<void> _init() async {
    setState(() {
      _setsLoading = true;
      _setsError = null;
    });
    try {
      final r = await _api.get('$_base/datasets', queryParams: {'org_id': ?widget.orgId});
      if (!mounted) return;
      _sets = asMapList(r is Map ? r['items'] : null);
      _setsLoading = false;
      setState(() {});
      if (_sets.isNotEmpty) {
        await _open(_key != null && _sets.any((s) => s['key'] == _key) ? _key! : '${_sets.first['key']}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _setsLoading = false;
        _setsError = e;
      });
    }
  }

  Future<void> _open(String key, {bool more = false}) async {
    final my = ++_seq;
    setState(() {
      final switched = key != _key;
      _key = key;
      _loading = true;
      _error = null;
      if (switched) {
        _status = null;
        _byKeys = const [];
        _hidden.clear();
      }
      if (!more) {
        _page = 1;
        _rows.clear();
        // another dataset: no old header over the new (empty) body
        if (switched) _data = null;
      }
    });
    try {
      final r = await _api.get('$_base/$key', queryParams: {..._q, 'page': _page, 'size': 30});
      if (!mounted || my != _seq) return;
      setState(() {
        _loading = false;
        if (r is Map) {
          _data = Map<String, dynamic>.from(r);
          _rows.addAll(asMapList(r['items']));
          _loadedAt = DateTime.now();
          if (_status == null) _byKeys = asMap(asMap(r['summary'])['by']).keys.map((k) => '$k').toList();
        }
      });
    } catch (e) {
      if (!mounted || my != _seq) return;
      setState(() {
        _loading = false;
        if (more) {
          _page--;
          showAppNotice(appErrorMessage(e), error: true);
        } else {
          _error = e;
        }
      });
    }
  }

  Future<void> _refresh() async {
    if (_sets.isEmpty) return _init();
    if (_key != null) await _open(_key!);
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDateRange: _range);
    if (r == null || !mounted) return; // cancelled: the active range stays
    setState(() => _range = r);
    _open(_key!);
  }

  /// "Export": the design drawer (the reference's 098) — format, look, columns, then export or save the design.
  Future<void> _designExport() async {
    if (_designing || _key == null) return;
    setState(() => _designing = true);
    try {
      await _designExportSheet();
    } finally {
      if (mounted) setState(() => _designing = false);
    }
  }

  /// The look of this dataset's exports — like the certificate designer: format, text, logo, colour, page, columns
  /// & order, with a live preview of the real first page; the footer exports the rows (saving a changed design first)
  /// or only saves the design.
  Future<void> _designExportSheet() async {
    final key = _key!;
    final r = await OrgApi.i.getMap('$_base/$key/template', {'org_id': ?widget.orgId});
    if (r == null || !mounted) return;
    final s = DataExportDesign.fromServer(r, total: asInt(_data?['total']));
    String query() => widget.orgId == null ? '' : '?org_id=${widget.orgId}';
    Future<bool> save({bool quiet = false}) async {
      if (s.chosen.isEmpty) {
        toast(t('اختر عموداً واحداً على الأقل', 'Keep at least one column'), error: true);
        return false;
      }
      final res = await OrgApi.i.put('$_base/$key/template${query()}', s.body(), quiet ? null : t('حُفظ — كل تصدير سيستخدمه', 'Saved — every export uses it'));
      if (res != null) s.saved();
      return res != null;
    }

    Future<void> preview() async {
      s.setBusy(true);
      try {
        final res = await ApiClient().post('$_base/$key/template/preview',
            body: s.body(), queryParams: {'org_id': ?widget.orgId, 'lang': t('ar', 'en')});
        if (res is Map && res['image_base64'] is String) s.preview = base64Decode(res['image_base64'] as String);
      } catch (_) {}
      s.setBusy(false);
    }

    Future<void> exportNow(BuildContext ctx) async {
      s.setExporting(true);
      try {
        if (s.dirty && !await save(quiet: true)) return;
        final res = await _api.get('$_base/$key/export', queryParams: {..._q, 'format': s.format, 'lang': t('ar', 'en')});
        if (res is Map && res['url'] != null && mounted) await openFileUrl('${res['url']}');
        if (ctx.mounted) Navigator.of(ctx).maybePop();
      } catch (e) {
        showAppNotice(appErrorMessage(e), error: true);
      } finally {
        s.setExporting(false);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => preview());
    final rows = asInt(_data?['total']);
    await showAppDrawer<void>(
      context,
      title: 'a2f_design_title'.tr,
      width: AppWidth.form.max * .87,
      builder: (ctx) => DataExportDesignBody(
        state: s,
        onPreview: preview,
        onLogo: () async {
          final up = await orgPickAndUpload('/api/v1/org/logo', extensions: const ['png', 'jpg', 'jpeg', 'webp'], context: ctx);
          if (up != null) {
            s.setLogo('${up['url']}');
            preview();
          }
        },
      ),
      actions: [
        ListenableBuilder(
          listenable: s,
          builder: (ctx, _) => AppButton.primary(
            label: 'a2f_export_rows'.tr.replaceAll('{n}', supNumber(rows)),
            icon: Icons.file_download_outlined,
            busy: s.exporting,
            onPressed: s.saving || s.exporting ? null : () => exportNow(ctx),
          ),
        ),
        ListenableBuilder(
          listenable: s,
          builder: (ctx, _) => AppButton.secondary(
            label: 'a2f_design_save'.tr,
            busy: s.saving,
            onPressed: s.saving || s.exporting
                ? null
                : () async {
                    s.setSaving(true);
                    final ok = await save();
                    s.setSaving(false);
                    if (ok && ctx.mounted) Navigator.of(ctx).maybePop();
                  },
          ),
        ),
      ],
    );
    s.dispose();
  }

  Future<void> _importParents() async {
    if (_importing) return;
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['xlsx']);
    if (f == null || !mounted) return;
    setState(() => _importing = true);
    try {
      final r = await _api.postMultipart('$_base/parents/import', fields: const {}, fileField: 'file', fileName: f.name,
          filePath: kIsWeb ? null : f.path, fileBytes: kIsWeb ? await f.readAsBytes() : null);
      if (!mounted || r is! Map) return;
      await showDataImportResult(context, Map<String, dynamic>.from(r));
      if (mounted) _open('parents');
    } on ApiException catch (e) {
      showAppNotice(e.message, error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _parentsTemplate() async {
    try {
      final r = await _api.get('$_base/parents/template');
      if (r is Map && r['url'] != null && mounted) await openFileUrl('${r['url']}');
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
  }

  /// A raw server value (an enum) in the language of the app, for the columns whose set is known.
  String _cell(String colKey, dynamic v) {
    final s = '${v ?? ''}';
    if (s.isEmpty) return '';
    switch (colKey) {
      case 'created_at':
        final d = DateTime.tryParse(s.endsWith('Z') || s.contains('+') ? s : '${s}Z');
        return d == null ? shortDateTime(s) : AppTime.date(d.toUtc(), pattern: 'd MMM y');
      case 'status':
        return switch (s) {
          'linked' => t('مرتبط', 'Linked'),
          'disabled' => t('معطّل', 'Disabled'),
          _ => statusLabel(s),
        };
      case 'priority':
        return priorityLabel(s);
      case 'role':
        return switch (s) {
          'student' => t('طالب', 'Student'),
          'teacher' => t('معلم', 'Teacher'),
          'parent' => t('ولي أمر', 'Parent'),
          'admin' => t('مشرف', 'Admin'),
          'super-admin' => t('مشرف عام', 'Super admin'),
          'developer' => t('مطوّر', 'Developer'),
          'org-admin' => t('مدير مؤسسة', 'Org admin'),
          'org-staff' => t('موظف مؤسسة', 'Org staff'),
          _ => s,
        };
      case 'owner':
        return switch (s) {
          'platform' => t('المنصة', 'Platform'),
          'teacher' => t('معلم', 'Teacher'),
          'org' || 'organization' => t('مؤسسة', 'Organization'),
          _ => s,
        };
      case 'category':
        return switch (s) {
          'technical' => t('تقني', 'Technical'),
          'payment' => t('الدفع', 'Payment'),
          'course_content' => t('محتوى الدورة', 'Course content'),
          'teacher' => t('المعلم', 'Teacher'),
          'student' => t('الطالب', 'Student'),
          'general' => t('عام', 'General'),
          _ => s,
        };
    }
    return s;
  }

  AppTone _toneOf(String s) => switch (s) {
        'approved' || 'active' || 'resolved' || 'published' || 'linked' || 'completed' => AppTone.success,
        'rejected' || 'suspended' || 'disabled' || 'closed' => AppTone.danger,
        'pending' || 'open' || 'submitted' || 'in_review' || 'in_progress' || 'waiting' => AppTone.warning,
        _ => AppTone.neutral,
      };

  /// The colour of a breakdown part: the status tones where the value is a status, the chart palette otherwise.
  Color _partColor(BuildContext context, String field, String value, int i) {
    final c = context.colors;
    if (field == 'status') {
      return switch (_toneOf(value)) {
        AppTone.success => c.kit.ok.color,
        AppTone.warning => c.kit.warn.color,
        AppTone.danger => c.kit.error.color,
        _ => c.kit.track,
      };
    }
    final palette = appChartPalette(context);
    return palette[i % palette.length];
  }

  /// The column the "by" breakdown counts (status, role, form …) — decides how its keys are worded.
  String _summaryField(Map<String, dynamic> d) {
    final f = asMap(d['summary'])['field'];
    return f is String && f.isNotEmpty ? f : 'status';
  }

  String _byTitle(String field) => switch (field) {
        'role' => 'a2f_dc_by_role'.tr,
        'form' => 'a2f_dc_by_form'.tr,
        _ => 'a2f_dc_by_status'.tr,
      };

  String _setTitle(Map<String, dynamic> s) => t('${s['title_ar']}', '${s['title_en']}');

  Map<String, dynamic>? get _set => _sets.cast<Map<String, dynamic>?>().firstWhere((s) => s?['key'] == _key, orElse: () => null);

  // ── the picker ────────────────────────────────────────────────────────────

  Widget _chipsPicker() => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: SizedBox(
          height: AppTouch.min,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in _sets)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                child: Center(
                  child: AppChoiceChip(label: _setTitle(s), selected: _key == s['key'], onTap: () => _open('${s['key']}')),
                ),
              ),
          ]),
        ),
      );

  Widget _tilesPicker() {
    final c = context.colors;
    final role = c.kit.role(AppRoleAccent.admin).tone;
    return SupCard(
      title: 'a2f_dc_pick'.tr,
      trailing: Text('a2f_dc_pick_sub'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        for (final s in _sets)
          Builder(builder: (context) {
            final on = _key == s['key'];
            return Semantics(
              button: true,
              selected: on,
              child: Material(
                color: on ? role.tint.withValues(alpha: .4) : c.cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  side: BorderSide(color: on ? role.ink : c.divider, width: on ? AppBorder.strong : AppBorder.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _open('${s['key']}'),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SupGlyph(_setIcon('${s['key']}'), role, size: AppTouch.min - AppSpace.xxs),
                      const SizedBox(width: AppSpace.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppWidth.chip),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(_setTitle(s),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                          if (on && _data != null)
                            Text(supNumber(asInt(_data!['total'])), style: AppType.meta(context)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ]),
    );
  }

  // ── the two cards ─────────────────────────────────────────────────────────

  Widget _breakdown(Map<String, dynamic> d) {
    final field = _summaryField(d);
    final by = asMap(asMap(d['summary'])['by']);
    final parts = [
      for (final (i, e) in by.entries.indexed) SupPart(_cell(field, e.key), asInt(e.value), _partColor(context, field, '${e.key}', i)),
    ];
    return SupCard(
      title: _byTitle(field),
      trailing: _super ? null : AppStatusBadge(label: _set == null ? '' : _setTitle(_set!), tone: AppTone.brand),
      child: parts.isEmpty
          ? Text('a2f_dc_empty'.tr, style: AppType.meta(context))
          : (_super ? SupShareBar(parts: parts) : SupBarRows(parts: parts)),
    );
  }

  Widget _activity(Map<String, dynamic> d) {
    final c = context.colors;
    final perDay = asMapList(asMap(d['summary'])['per_day']);
    final values = [for (final x in perDay) asInt(x['count']).toDouble()];
    final first = perDay.isEmpty ? null : DateTime.tryParse('${perDay.first['date']}');
    final color = _super ? c.kit.warmTone.color : c.kit.role(AppRoleAccent.admin).tone.color;
    return SupCard(
      title: 'a2f_dc_activity'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupMiniBars(values: values, color: color, label: 'a2f_dc_activity'.tr),
        if (!_super && first != null) ...[
          AppSpace.gapXs,
          Row(children: [
            Expanded(child: Text(AppTime.wall(first, pattern: 'd MMMM'), style: AppType.meta(context))),
            Text('a2f_today'.tr, style: AppType.meta(context)),
          ]),
        ],
      ]),
    );
  }

  // ── the table ─────────────────────────────────────────────────────────────

  Future<void> _pickFilter() async {
    final field = _summaryField(_data ?? const {});
    final pick = await showAppSheet<String>(
      context,
      (ctx) => AppSheetContent(
        icon: Icons.filter_alt_outlined,
        title: _byTitle(field),
        children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(label: 'a2f_all'.tr, selected: _status == null, onTap: () => Navigator.pop(ctx, '')),
            for (final k in _byKeys)
              AppChoiceChip(label: _cell(field, k), selected: _status == k, onTap: () => Navigator.pop(ctx, k)),
          ]),
        ],
      ),
    );
    if (pick == null || !mounted) return;
    setState(() => _status = pick.isEmpty ? null : pick);
    _open(_key!);
  }

  Future<void> _pickColumns(List<Map<String, dynamic>> cols) async {
    await showAppSheet<void>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => AppSheetContent(
          icon: Icons.view_column_outlined,
          title: 'a2f_dc_columns'.tr,
          children: [
            for (final col in cols)
              AppSwitchTile(
                title: t('${col['ar']}', '${col['en']}'),
                value: !_hidden.contains('${col['key']}'),
                onChanged: (v) {
                  // at least one column stays on screen
                  if (!v && cols.length - _hidden.length <= 1) return;
                  set(() => v ? _hidden.remove('${col['key']}') : _hidden.add('${col['key']}'));
                  setState(() {});
                },
              ),
          ],
        ),
      ),
    );
  }

  String get _rangeLabel {
    final r = _range!;
    return '${AppTime.wall(r.start, pattern: 'd MMM')} – ${AppTime.wall(r.end, pattern: 'd MMM')}';
  }

  Widget _tools(List<Map<String, dynamic>> cols) {
    final field = _data == null ? 'status' : _summaryField(_data!);
    final canImport = _key == 'parents' && _sets.any((s) => s['key'] == 'parents' && s['can_import'] == true);
    final search = AppSearchField(
      hint: 'a2f_dc_search'.tr,
      dense: true,
      onChanged: (q) {
        _search = q;
        _open(_key!);
      },
    );
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (_range != null)
        AppChoiceChip(
          label: '$_rangeLabel  ×',
          selected: true,
          onTap: () {
            setState(() => _range = null);
            _open(_key!);
          },
        )
      else
        AppChoiceChip(label: 'a2f_dc_dates'.tr, icon: Icons.date_range_rounded, selected: false, onTap: _pickRange),
      if (_byKeys.isNotEmpty)
        AppChoiceChip(
          label: _status == null ? 'a2f_dc_filters'.tr : '${_cell(field, _status)}  ×',
          icon: _status == null ? Icons.filter_alt_outlined : null,
          selected: _status != null,
          onTap: () {
            if (_status == null) return _pickFilter();
            setState(() => _status = null);
            _open(_key!);
          },
        ),
      AppChoiceChip(label: 'a2f_dc_columns'.tr, icon: Icons.view_column_outlined, selected: _hidden.isNotEmpty, onTap: () => _pickColumns(cols)),
      if (canImport) ...[
        AppChoiceChip(label: 'a2f_dc_template'.tr, icon: Icons.description_outlined, selected: false, onTap: _parentsTemplate),
        AppChoiceChip(
          label: 'a2f_dc_import'.tr,
          icon: Icons.upload_file_rounded,
          selected: false,
          onTap: _importing ? null : _importParents,
        ),
      ],
      if (widget.embedded)
        AppChoiceChip(label: 'a2f_export'.tr, icon: Icons.file_download_outlined, selected: false, onTap: _designing ? null : _designExport),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < AppWidth.strip * 1.6) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [search, AppSpace.gapSm, chips]);
      }
      return Row(children: [Expanded(child: search), AppSpace.gapSm, Flexible(child: chips)]);
    });
  }

  Widget _table(Map<String, dynamic> d) {
    final all = asMapList(d['columns']).where((c) => t('${c['ar']}', '${c['en']}').trim().isNotEmpty).toList();
    final cols = all.where((c) => !_hidden.contains('${c['key']}')).toList();
    final shown = _rows.length;
    final total = asInt(d['total']);
    final firstText = cols.indexWhere((c) => c['key'] != 'id');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tools(all),
        AppSpace.gapSm,
        if (_error != null)
          AppErrorState(compact: true, message: appErrorMessage(_error), onRetry: () => _open(_key!))
        else if (_loading && _rows.isEmpty)
          const AppLoadingState(shape: AppLoadingShape.table, items: 4)
        else if (_rows.isEmpty)
          AppEmpty(icon: Icons.inbox_rounded, title: 'a2f_dc_empty'.tr)
        else
          SupTable(
            columns: [
              for (final (i, col) in cols.indexed)
                SupCol(
                  t('${col['ar']}', '${col['en']}'),
                  primary: i == firstText,
                  flex: switch ('${col['key']}') { 'id' => 5, 'email' || 'parent_email' || 'student_email' || 'title' || 'subject' => 16, _ => 10 },
                  ltr: const {'email', 'phone', 'parent_email', 'parent_phone', 'student_email'}.contains('${col['key']}'),
                ),
            ],
            rows: _rows.length,
            cell: (context, r, i) {
              final k = '${cols[i]['key']}';
              final v = _rows[r][k];
              if (k == 'status') return AppStatusBadge(label: _cell(k, v), tone: _toneOf('$v'));
              return Text(_cell(k, v));
            },
          ),
        AppSpace.gapSm,
        Row(children: [
          Expanded(
            child: Text('a2f_dc_showing'.tr.replaceAll('{n}', supNumber(shown)).replaceAll('{total}', supNumber(total)),
                style: AppType.meta(context)),
          ),
          if (shown < total)
            AppButton.secondary(
              label: 'a2f_load_more'.tr,
              size: AppButtonSize.sm,
              busy: _loading,
              onPressed: _loading
                  ? null
                  : () {
                      _page++;
                      _open(_key!, more: true);
                    },
            ),
        ]),
      ]),
    );
  }

  List<AppHeroStat> _stats() {
    final d = _data;
    if (d == null) return const [];
    final total = asInt(d['total']);
    final perDay = asMapList(asMap(d['summary'])['per_day']);
    final last30 = perDay.fold<int>(0, (s, x) => s + asInt(x['count']));
    final field = _summaryField(d);
    final by = asMap(asMap(d['summary'])['by']);
    final top = by.entries.isEmpty ? null : by.entries.reduce((a, b) => asInt(a.value) >= asInt(b.value) ? a : b);
    return [
      AppHeroStat(value: supNumber(total), label: 'a2f_dc_total'.tr),
      AppHeroStat(value: supNumber(last30), label: 'a2f_dc_30d'.tr),
      if (_super)
        AppHeroStat(value: supNumber(_sets.length), label: 'a2f_dc_sets'.tr)
      else if (top != null && total > 0)
        AppHeroStat(value: '${(asInt(top.value) * 100 / total).round()}%', label: _cell(field, top.key)),
      if (_monthExports != null) AppHeroStat(value: supNumber(_monthExports!), label: 'a2f_dc_month_exports'.tr),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final failedFirst = _error != null && d == null;
    final Widget content;
    if (_setsLoading) {
      content = const AppListSkeleton(items: 3);
    } else if (_setsError != null) {
      content = Center(child: AppErrorState(message: appErrorMessage(_setsError), onRetry: _init));
    } else if (_sets.isEmpty) {
      content = AppEmpty(icon: Icons.insights_rounded, title: t('لا بيانات متاحة لك', 'No data available to you'));
    } else {
      content = LayoutBuilder(
        builder: (context, box) => ListView(
          padding: widget.embedded ? const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xxl) : SupPage.bodyPadding(context),
          children: [
            _super || widget.embedded ? _chipsPicker() : _tilesPicker(),
            if (failedFirst)
              Padding(padding: const EdgeInsets.only(top: AppSpace.lg), child: AppErrorState(message: appErrorMessage(_error), onRetry: () => _open(_key!)))
            else if (d == null)
              const Padding(padding: EdgeInsets.only(top: AppSpace.md), child: AppLoadingState(shape: AppLoadingShape.table, items: 4))
            else ...[
              AppSpace.gapSm,
              supPair(box.maxWidth, _breakdown(d), _activity(d)),
              AppSpace.gapSm,
              _table(d),
            ],
          ],
        ),
      );
    }
    if (widget.embedded) return content;
    final set = _set;
    final total = asInt(d?['total']);
    return AdmPage(
      kicker: 'a2f_dc_kicker'.tr,
      width: AppWidth.wide,
      title: t('مركز البيانات', 'Data Center'),
      headline: _super || set == null || d == null
          ? 'a2f_dc_head'.tr
          : 'a2f_dc_head_set'.tr.replaceAll('{set}', _setTitle(set)).replaceAll('{n}', supNumber(total)),
      subtitle: _super ? 'a2f_dc_line'.tr : 'a2f_dc_line_adm'.tr,
      onRefresh: _loading || _setsLoading ? null : _refresh,
      updatedAt: _loadedAt,
      stats: _stats(),
      primaryAction: _sets.isEmpty
          ? null
          : AppButton.primary(
              label: 'a2f_export'.tr,
              icon: Icons.file_download_outlined,
              busy: _designing,
              onPressed: _key == null || _designing ? null : _designExport,
            ),
      body: content,
    );
  }
}

/// The export design's state, shared by the drawer's body and its footer buttons (public for the review renders).
class DataExportDesign extends ChangeNotifier {
  DataExportDesign({
    required this.all,
    required this.order,
    required this.chosen,
    required this.title,
    required this.subtitle,
    required this.footer,
    required this.logo,
    required this.accent,
    required this.orientation,
    required this.showDate,
  });

  factory DataExportDesign.fromServer(Map<String, dynamic> r, {int total = 0}) {
    final cfg = Map<String, dynamic>.from(asMap(r['config']));
    final all = asMapList(r['columns']);
    // the brand swatch: petrol since D-1910; a config saved with the old emerald brand key opens on it too
    var accent = '${cfg['accent'] ?? '#0E5E6B'}';
    if (accent.toUpperCase() == '#0F7B5F') accent = '#0E5E6B';
    final chosen = <String>[...((cfg['columns'] as List?) ?? const []).map((e) => '$e')];
    final order = <String>[...chosen, ...all.map((c) => '${c['key']}').where((k) => !chosen.contains(k))];
    if (chosen.isEmpty) chosen.addAll(order);
    return DataExportDesign(
      all: all,
      order: order,
      chosen: chosen,
      title: TextEditingController(text: '${cfg['title'] ?? ''}'),
      subtitle: TextEditingController(text: '${cfg['subtitle'] ?? ''}'),
      footer: TextEditingController(text: '${cfg['footer'] ?? ''}'),
      logo: cfg['logo_url'] as String?,
      accent: accent,
      orientation: '${cfg['orientation'] ?? 'landscape'}',
      showDate: cfg['show_date'] != false,
    );
  }

  final List<Map<String, dynamic>> all;
  final List<String> order;
  final List<String> chosen;
  final TextEditingController title, subtitle, footer;
  String? logo;
  String accent, orientation;
  bool showDate;
  String format = 'xlsx';
  Uint8List? preview;
  bool busy = false, saving = false, exporting = false, dirty = false;

  Map<String, dynamic> body() => {
        'title': title.text.trim(), 'subtitle': subtitle.text.trim(), 'footer': footer.text.trim(), 'logo_url': logo,
        'accent': accent, 'orientation': orientation, 'show_date': showDate,
        'columns': [for (final k in order) if (chosen.contains(k)) k],
      };

  String label(String k) {
    final c = all.firstWhere((x) => x['key'] == k, orElse: () => {'ar': k, 'en': k});
    return t('${c['ar']}', '${c['en']}');
  }

  void change(void Function() f) {
    f();
    dirty = true;
    notifyListeners();
  }

  void setLogo(String? v) => change(() => logo = v);
  void setBusy(bool v) {
    busy = v;
    notifyListeners();
  }

  void setSaving(bool v) {
    saving = v;
    notifyListeners();
  }

  void setExporting(bool v) {
    exporting = v;
    notifyListeners();
  }

  void saved() {
    dirty = false;
    notifyListeners();
  }

  @override
  void dispose() {
    title.dispose();
    subtitle.dispose();
    footer.dispose();
    super.dispose();
  }
}

/// The drawer's body (the reference's 098): the format, a live preview of the first page, title / subtitle /
/// footer, the logo, the colour, the page, the date, then the columns (drag to order, a switch each).
class DataExportDesignBody extends StatelessWidget {
  const DataExportDesignBody({super.key, required this.state, required this.onPreview, required this.onLogo});

  final DataExportDesign state;
  final VoidCallback onPreview;
  final VoidCallback onLogo;

  static const _formats = ['xlsx', 'pdf', 'docx'];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final c = context.colors;
        final s = state;
        final colors = {'#0E5E6B': c.primary, '#7C3AED': c.purple, '#C98A3E': c.accent2, '#2563EB': hexColor('#2563EB', c.charcoal),
          '#DC2626': c.danger, '#1F2430': hexColor('#1F2430', c.textDark)};
        final label = AppType.label(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w700);
        Widget field(TextEditingController ctl, String l) => AppField(controller: ctl, label: l, onChanged: (_) => s.change(() {}));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('a2f_design_sub'.tr, style: AppType.meta(context)),
          AppSpace.gapMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppTabs(
              hug: true,
              items: [for (final f in _formats) AppTabItem(switch (f) { 'xlsx' => 'Excel', 'pdf' => 'PDF', _ => 'Word' })],
              index: _formats.indexOf(s.format).clamp(0, 2),
              onChanged: (i) => s.change(() => s.format = _formats[i]),
            ),
          ),
          AppSpace.gapMd,
          // ── live preview ──
          Container(
            height: AppWidth.control * .9,
            decoration: BoxDecoration(
              color: c.inputBg,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.divider, width: AppBorder.hairline),
            ),
            child: Stack(children: [
              if (s.preview != null)
                Positioned.fill(child: Padding(padding: const EdgeInsets.all(AppSpace.xs), child: Image.memory(s.preview!, fit: BoxFit.contain)))
              else if (!s.busy)
                Positioned.fill(child: _PageSketch(state: s, accent: colors[s.accent] ?? c.primary)),
              if (s.busy) const AppListSkeleton(),
              PositionedDirectional(
                bottom: AppSpace.xs,
                start: AppSpace.xs,
                child: AppIconButton(icon: Icons.refresh_rounded, tooltip: t('تحديث', 'Refresh'), onPressed: onPreview),
              ),
            ]),
          ),
          AppSpace.gapMd,
          LayoutBuilder(builder: (context, box) {
            final a = field(s.title, 'a2f_design_t'.tr), b = field(s.footer, 'a2f_design_footer'.tr);
            if (box.maxWidth < AppWidth.control) return Column(children: [a, b]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)]);
          }),
          field(s.subtitle, t('العنوان الفرعي', 'Subtitle')),
          Row(children: [
            Expanded(child: Text(t('اللون', 'Colour'), style: label)),
            Wrap(spacing: AppSpace.xs, children: [
              for (final e in colors.entries)
                Semantics(
                  button: true,
                  selected: s.accent == e.key,
                  label: e.key,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      s.change(() => s.accent = e.key);
                      onPreview();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.xxs),
                      child: Container(
                        width: AppIconSize.xl - AppSpace.xxs,
                        height: AppIconSize.xl - AppSpace.xxs,
                        decoration: BoxDecoration(
                          color: e.value,
                          shape: BoxShape.circle,
                          border: Border.all(color: s.accent == e.key ? c.textDark : Colors.transparent, width: AppBorder.line),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
          AppSpace.gapSm,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
            AppTabs(
              hug: true,
              items: [AppTabItem(t('عرضي', 'Landscape')), AppTabItem(t('طولي', 'Portrait'))],
              index: s.orientation == 'portrait' ? 1 : 0,
              onChanged: (i) {
                s.change(() => s.orientation = i == 1 ? 'portrait' : 'landscape');
                onPreview();
              },
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              AppButton.secondary(
                label: s.logo == null ? t('شعار التقرير', 'Report logo') : t('تغيير الشعار', 'Change logo'),
                icon: s.logo == null ? Icons.add_photo_alternate_outlined : Icons.check_circle_rounded,
                size: AppButtonSize.sm,
                onPressed: onLogo,
              ),
              if (s.logo != null)
                AppIconButton(
                  icon: Icons.close_rounded,
                  tooltip: t('إزالة', 'Remove'),
                  onPressed: () {
                    s.setLogo(null);
                    onPreview();
                  },
                ),
            ]),
          ]),
          AppSwitchTile(
            title: t('إظهار تاريخ الإصدار', 'Show the date'),
            value: s.showDate,
            onChanged: (v) {
              s.change(() => s.showDate = v);
              onPreview();
            },
          ),
          AppSpace.gapSm,
          Text('a2f_design_cols'.tr, style: label),
          AppSpace.gapXs,
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (a, b) {
              s.change(() {
                final k = s.order.removeAt(a);
                s.order.insert(b, k);
              });
              onPreview();
            },
            children: [
              for (final (i, k) in s.order.indexed)
                Padding(
                  key: ValueKey(k),
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: Container(
                    padding: const EdgeInsetsDirectional.only(start: AppSpace.xs, end: AppSpace.sm),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(AppRadius.tile),
                      border: Border.all(color: c.divider, width: AppBorder.hairline),
                    ),
                    child: Row(children: [
                      ReorderableDragStartListener(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.xs),
                          child: Icon(Icons.drag_indicator_rounded, size: AppIconSize.md, color: c.textLight),
                        ),
                      ),
                      Expanded(child: Text(s.label(k), style: AppType.row(context).copyWith(color: c.textDark))),
                      AppSwitch(
                        value: s.chosen.contains(k),
                        onChanged: (v) {
                          s.change(() => v ? s.chosen.add(k) : s.chosen.remove(k));
                          onPreview();
                        },
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ]);
      },
    );
  }
}

/// A sketch of the first page while the server's preview is not there (the reference's `.da-page`): the title and
/// the footer as typed, a rule in the chosen colour, the columns as grey bars, the date at the foot.
class _PageSketch extends StatelessWidget {
  const _PageSketch({required this.state, required this.accent});

  final DataExportDesign state;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cols = state.chosen.length.clamp(1, 6);
    final title = state.title.text.trim();
    Widget bars(Color color) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(children: [
            for (var i = 0; i < cols; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: Container(
                  height: AppSpace.xs - AppSpace.xxs / 2,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.xxs)),
                ),
              ),
            ],
          ]),
        );
    return ExcludeSemantics(
      child: Container(
        margin: const EdgeInsets.all(AppSpace.sm),
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          boxShadow: AppElevation.of(context, 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(title.isEmpty ? '—' : title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            ),
            Flexible(
              child: Text(state.footer.text.trim(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.danger)),
            ),
          ]),
          const SizedBox(height: AppSpace.xxs),
          Container(height: AppBorder.focus, color: accent),
          bars(accent.withValues(alpha: .45)),
          for (var i = 0; i < 4; i++) bars(c.kit.track),
          const Spacer(),
          if (state.showDate)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(AppTime.date(DateTime.now().toUtc()), style: AppType.overline(context).copyWith(color: c.textLight)),
            ),
        ]),
      ),
    );
  }
}

/// The parents import's result (the reference's admin 051): what was created and linked, the rows with errors, and
/// the new accounts' passwords, shown once, with "Copy all".
Future<void> showDataImportResult(BuildContext context, Map<String, dynamic> r) {
  final errors = asMapList(r['errors']);
  final creds = asMapList(r['credentials']);
  final created = asInt(r['created']);
  return showAppDialog<void>(
    context,
    icon: Icons.check_rounded,
    title: 'a2f_imp_title'.tr.replaceAll('{n}', supNumber(created)),
    body: DataImportResultView(created: created, linked: asInt(r['linked']), errors: errors, credentials: creds),
    actions: [
      if (creds.isNotEmpty)
        AppButton.primary(
          label: 'a2f_imp_copy'.tr,
          icon: Icons.copy_rounded,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: creds.map((c) => '${c['email']}\t${c['password']}').join('\n')));
            showAppNotice(t('تم النسخ', 'Copied'));
          },
        ),
      Builder(builder: (ctx) => AppButton.secondary(label: 'close'.tr, onPressed: () => Navigator.pop(ctx))),
    ],
  );
}

/// The body of [showDataImportResult] from plain values (the layout test pumps it).
class DataImportResultView extends StatelessWidget {
  const DataImportResultView({super.key, required this.created, required this.linked, this.errors = const [], this.credentials = const []});

  final int created, linked;
  final List<Map<String, dynamic>> errors, credentials;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget figure(int n, String label, {bool bad = false}) => Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: bad ? c.kit.error.tint.withValues(alpha: .35) : c.inputBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: bad ? c.kit.error.color.withValues(alpha: .4) : c.divider, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(supNumber(n), style: AppType.figure(context).copyWith(color: bad ? c.kit.error.ink : c.textDark)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: figure(created, 'a2f_imp_new'.tr)),
          AppSpace.gapXs,
          Expanded(child: figure(linked, 'a2f_imp_linked'.tr)),
          AppSpace.gapXs,
          Expanded(child: figure(errors.length, 'a2f_imp_errors'.tr, bad: errors.isNotEmpty)),
        ]),
      ),
      if (errors.isNotEmpty) ...[
        AppSpace.gapSm,
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: c.kit.error.tint.withValues(alpha: .35),
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.error.color.withValues(alpha: .4), width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            for (final e in errors.take(6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: c.kit.error.ink),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text('${'a2f_imp_row'.tr} ${e['row']}: ${e['error']}',
                        style: AppType.meta(context).copyWith(color: c.kit.error.ink)),
                  ),
                ]),
              ),
            if (errors.length > 6)
              Text('a2f_imp_more_errors'.tr.replaceAll('{n}', '${errors.length - 6}'), style: AppType.meta(context)),
          ]),
        ),
      ],
      if (credentials.isNotEmpty) ...[
        AppSpace.gapMd,
        Row(children: [
          Expanded(child: Text('a2f_imp_passwords'.tr, style: AppType.section(context))),
          Text('a2f_imp_once'.tr, style: AppType.meta(context)),
        ]),
        AppSpace.gapXs,
        for (final cr in credentials.take(8))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(children: [
              Expanded(
                child: Text('${cr['name'] ?? cr['email']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: cr['name'] == null ? TextDirection.ltr : null,
                    style: AppType.row(context).copyWith(color: c.textDark)),
              ),
              const SizedBox(width: AppSpace.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                decoration: BoxDecoration(
                  color: c.inputBg,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: Border.all(color: c.divider, width: AppBorder.hairline),
                ),
                child: SelectableText('${cr['password']}',
                    textDirection: TextDirection.ltr, style: AppType.meta(context).copyWith(color: c.textDark)),
              ),
            ]),
          ),
        if (credentials.length > 8)
          Text('a2f_imp_more'.tr.replaceAll('{n}', '${credentials.length - 8}'), style: AppType.meta(context)),
      ],
    ]);
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Platform requirements
// ═════════════════════════════════════════════════════════════════════════════

class AdminRequirementsPage extends StatefulWidget {
  const AdminRequirementsPage({super.key});

  @override
  State<AdminRequirementsPage> createState() => _AdminRequirementsPageState();
}

class _AdminRequirementsPageState extends State<AdminRequirementsPage> {
  static const _url = '/api/v1/admin/requirements';
  final _api = ApiClient();
  List<Map<String, dynamic>>? _items;
  Object? _error;
  bool _loading = true;
  DateTime? _loadedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get(_url);
      if (!mounted) return;
      setState(() {
        _items = asMapList(r is Map ? r['items'] : null);
        _loadedAt = DateTime.now();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // a failed refresh keeps the rows that are on screen
      setState(() {
        _loading = false;
        if (_items == null) {
          _error = e;
        } else {
          showAppNotice(appErrorMessage(e), error: true);
        }
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> it) async {
    if (!await appConfirm(context, message: t('حذف المطلب «${it['title']}»؟ لن يُطلب من أحد التعامل معه بعد الآن.', 'Delete the requirement "${it['title']}"? Nobody will be asked to handle it any more.'), danger: true)) return;
    try {
      await _api.delete('$_url/${it['id']}');
      showAppNotice(t('تم الحذف', 'Deleted'));
    } catch (e) {
      showAppNotice(appErrorMessage(e), error: true);
    }
    if (mounted) _load();
  }

  Future<void> _edit([Map<String, dynamic>? it]) async {
    final title = TextEditingController(text: '${it?['title'] ?? ''}');
    final body = TextEditingController(text: '${it?['body'] ?? ''}');
    final link = TextEditingController(text: '${it?['link_url'] ?? ''}');
    String kind = '${it?['kind'] ?? 'ack'}';
    final roles = {...((it?['roles'] as List?) ?? const []).map((e) => '$e')};
    bool active = it?['is_active'] != false;
    bool busy = false, tried = false;
    await showAppSheet<void>(context, (ctx) => StatefulBuilder(builder: (ctx, set) {
          Future<void> save() async {
            if (busy) return;
            set(() => tried = true);
            if (title.text.trim().isEmpty || body.text.trim().isEmpty) return;
            final b = {'kind': kind, 'title': title.text.trim(), 'body': body.text.trim(), 'roles': roles.toList(), 'is_active': active,
              'link_url': link.text.trim().isEmpty ? null : link.text.trim()};
            set(() => busy = true);
            try {
              if (it == null) {
                await _api.post(_url, body: b);
              } else {
                await _api.put('$_url/${it['id']}', body: b);
              }
              showAppNotice(it == null ? t('نُشر', 'Published') : t('تم', 'Saved'));
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              showAppNotice(appErrorMessage(e), error: true);
              if (ctx.mounted) set(() => busy = false);
            }
          }

          final c = ctx.colors;
          Widget req(String text) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text(text, style: AppType.meta(ctx).copyWith(color: c.danger)),
              );
          return AppSheetContent(title: it == null ? t('مطلب جديد', 'New requirement') : t('تعديل', 'Edit'), children: [
            ChoiceRow<String>(label: t('النوع', 'Type'), options: {'ack': t('يجب الموافقة', 'Must agree'), 'info': t('للاطلاع', 'To read')},
                value: kind, onChanged: (v) => set(() => kind = v)),
            AppField(controller: title, label: t('العنوان', 'Title'), onChanged: (_) => set(() {})),
            if (tried && title.text.trim().isEmpty) req(t('العنوان مطلوب', 'A title is required')),
            AppField(controller: body, label: t('النص', 'Text'), maxLines: 6, onChanged: (_) => set(() {})),
            if (tried && body.text.trim().isEmpty) req(t('النص مطلوب', 'The text is required')),
            AppField(controller: link, label: t('رابط (اختياري)', 'Link (optional)'), ltr: true),
            Text(t('يظهر لـ (لا شيء = الجميع)', 'Shown to (none = everyone)'), style: AppType.meta(ctx)),
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final e in {'student': t('الطلاب', 'Students'), 'teacher': t('المعلمين', 'Teachers'), 'parent': t('أولياء الأمور', 'Parents'),
                'org_admin': t('مديرو المؤسسات', 'Org admins'), 'org_staff': t('موظفو المؤسسات', 'Org staff')}.entries)
                AppChoiceChip(label: e.value, selected: roles.contains(e.key), onTap: () => set(() => roles.contains(e.key) ? roles.remove(e.key) : roles.add(e.key))),
            ]),
            AppSwitchTile(title: t('مفعّل', 'Active'), value: active, onChanged: (v) => set(() => active = v)),
            Text(t('تعديل النص يطلب الموافقة من الجميع مجدداً.', 'Changing the wording asks everyone again.'), style: AppType.meta(ctx)),
            AppSpace.gapSm,
            AppButton.primary(label: t('حفظ', 'Save'), busy: busy, expand: true, onPressed: busy ? null : save),
          ]);
        }));
    disposeAfterRoute([title, body, link]);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = _items ?? const <Map<String, dynamic>>[];
    final addButton = AppButton.primary(label: t('مطلب جديد', 'New requirement'), icon: Icons.add_rounded, onPressed: _items == null ? null : () => _edit());
    return AdmPage(
      kicker: 'admin_group_people'.tr,
      width: AppWidth.wide,
      title: t('مطالب المنصة', 'Platform requirements'),
      subtitle: t('اطلب من مستخدميك الموافقة أو الاطلاع', 'Ask your users to agree or read'),
      icon: Icons.fact_check_rounded,
      onRefresh: _loading ? null : _load,
      updatedAt: _loadedAt,
      // ONE "new" button: the header's. The empty state below only explains.
      primaryAction: addButton,
      body: Padding(
        padding: AdminPage.bodyPadding(context),
        child: AppDataTable<Map<String, dynamic>>(
          state: _loading && _items == null ? AppTableState.loading : _error != null ? AppTableState.error : AppTableState.ready,
          errorText: appErrorMessage(_error),
          onRetry: _load,
          rows: items,
          empty: AppEmpty(
            icon: Icons.fact_check_rounded,
            title: t('اطلب من مستخدميك الموافقة أو الاطلاع', 'Ask your users to agree or read'),
            message: t('مثل شروط استخدام جديدة — تظهر لهم في "مطلوب منك" حتى يتعاملوا معها.', 'e.g. new terms — they appear in "Needs your action" until handled.'),
          ),
          onRowTap: _edit,
          columns: [
            AppTableColumn<Map<String, dynamic>>(
              key: 'title',
              label: t('العنوان', 'Title'),
              primary: true,
              flex: 3,
              cell: (context, it) => Row(children: [
                Icon(it['kind'] == 'ack' ? Icons.fact_check_rounded : Icons.info_rounded, size: AppIconSize.md, color: c.primary),
                AppSpace.gapXs,
                Expanded(child: Text('${it['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context))),
              ]),
            ),
            AppTableColumn<Map<String, dynamic>>(
              key: 'kind',
              label: t('النوع', 'Type'),
              cell: (context, it) => AppStatusBadge(
                label: it['kind'] == 'ack' ? t('يجب الموافقة', 'Must agree') : t('للاطلاع', 'To read'),
                tone: it['kind'] == 'ack' ? AppTone.warning : AppTone.info,
              ),
            ),
            AppTableColumn<Map<String, dynamic>>(
              key: 'acks',
              label: t('تعاملوا', 'Handled'),
              numeric: true,
              cell: (context, it) => Text('${it['acks'] ?? 0}'),
            ),
            AppTableColumn<Map<String, dynamic>>(
              key: 'version',
              label: t('الإصدار', 'Version'),
              numeric: true,
              showOnPhone: false,
              cell: (context, it) => Text('v${it['version'] ?? 1}'),
            ),
            AppTableColumn<Map<String, dynamic>>(
              key: 'state',
              label: t('الحالة', 'Status'),
              cell: (context, it) => AppStatusBadge(
                label: it['is_active'] == false ? t('متوقف', 'Off') : t('مفعّل', 'Active'),
                tone: it['is_active'] == false ? AppTone.neutral : AppTone.success,
              ),
            ),
          ],
          rowActions: (it) => [
            AppRowAction(icon: Icons.edit_rounded, label: t('تعديل', 'Edit'), onTap: () => _edit(it)),
            AppRowAction(icon: Icons.delete_outline_rounded, label: t('حذف', 'Delete'), danger: true, onTap: () => _delete(it)),
          ],
        ),
      ),
    );
  }
}
