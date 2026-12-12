// lib/features/admin/admin_datacenter_page.dart
//
//   DataCenterPage          every dataset in one place — KPIs, "by status", 30-day activity, search, dates, table,
//                           export (Excel / PDF / Word); parents: template + import. Platform admins: everything;
//                           organization staff: their organization (orgId) with their rights.
//   AdminRequirementsPage   (admin_requirements_page.dart, exported from here) the platform asks its users to
//                           acknowledge / read something (home "needs your action")
library;

export 'admin_requirements_page.dart' show AdminRequirementsPage;

import 'dart:typed_data';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/theme/app_theme.dart' show AppTheme;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../org/org_common.dart' show openFileUrl;
import '../org/org_providers.dart' show OrgApi;
import '../org/org_ui.dart';
import 'admin_common.dart';
import 'adm_frame.dart' show AdmCol, AdmGlyph, AdmLink, AdmSecHeading, AdmSplit, AdmTable;
import 'adm_kit.dart' show AdmPage, admRole;
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber, appPercent;
import 'data/admin_export_drawer.dart';
import 'sup/sup_kit.dart' show SupCard, SupPage;
import 'sup/sup_parts_d.dart' show SupBanner, SupBannerTone;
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
/// The glyph tone of a dataset.
KitTone _setTone(BuildContext context, String key) {
  final kit = context.colors.kit;
  return switch (key) {
    'users' => kit.accent(AppAccent.sky),
    'teachers' || 'questionnaires' => kit.accent(AppAccent.grape),
    'parents' => kit.accent(AppAccent.mint),
    'courses' || 'ads' => kit.warmTone,
    'app_complaints' || 'org_complaints' => kit.error,
    _ => kit.accent(AppAccent.sun),
  };
}

IconData _setIcon(String key) => switch (key) {
      'teachers' => Icons.school_outlined,
      'courses' => Icons.menu_book_outlined,
      'subscriptions' => Icons.workspace_premium_outlined,
      'users' => Icons.people_alt_outlined,
      'parents' => Icons.family_restroom_rounded,
      'app_complaints' => Icons.chat_bubble_outline_rounded,
      'org_complaints' => Icons.domain_rounded,
      'requests' => Icons.assignment_outlined,
      'questionnaires' => Icons.poll_outlined,
      'ads' => Icons.campaign_outlined,
      _ => Icons.dataset_outlined,
    };

/// One dataset of the picker: its glyph, its name and how many records it has.
class DataSetTile extends StatelessWidget {
  const DataSetTile({super.key, required this.icon, required this.tone, required this.title, this.count, this.selected = false, required this.onTap});

  final IconData icon;
  final KitTone tone;
  final String title;
  final num? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final n = count;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Color.alphaBlend(set.tint.withValues(alpha: .4), c.cardBg) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: selected ? set.mark : c.kit.line, width: selected ? AppBorder.focus : AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.hair, vertical: AppSpace.xs + AppSpace.hair),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AdmGlyph(icon, tone, size: AppIconSize.xl),
              const SizedBox(width: AppSpace.xs + AppSpace.hair),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, style: AppType.bodyStrong(context)),
                if (n != null) Text(appNumber(n), style: AppType.meta(context)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The parents' bulk add: get the template, fill it in, upload it.
class DataImportBanner extends StatelessWidget {
  const DataImportBanner({super.key, required this.onTemplate, required this.onImport, this.busy = false});

  final VoidCallback onTemplate, onImport;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final k = context.colors.kit.accent(AppAccent.sky);
    final text = Text('ad6_dc_import_line'.tr, style: AppType.label(context).copyWith(color: k.ink, fontWeight: FontWeight.w600));
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      AdmLink(key: const ValueKey('dc.template'), label: 'a2f_dc_template'.tr, onTap: onTemplate),
      AppSpace.gapXs,
      AppButton.primary(key: const ValueKey('dc.import'), label: 'ad6_dc_import'.tr, size: AppButtonSize.sm, busy: busy, onPressed: busy ? null : onImport),
    ]);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: k.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: k.color.withValues(alpha: .3), width: AppBorder.strong),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final head = Row(children: [Icon(Icons.upload_file_rounded, size: AppIconSize.md, color: k.ink), AppSpace.gapSm, Expanded(child: text)]);
        if (box.maxWidth < AppWidth.strip) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, AppSpace.gapXs, Align(alignment: AlignmentDirectional.centerEnd, child: actions)]);
        }
        return Row(children: [Expanded(child: head), AppSpace.gapSm, actions]);
      }),
    );
  }
}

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

    Future<void> saveOnly(BuildContext ctx) async {
      s.setSaving(true);
      final ok = await save();
      s.setSaving(false);
      if (ok && ctx.mounted) Navigator.of(ctx).maybePop();
    }

    Future<void> logo(BuildContext ctx, {bool draw = true}) async {
      final up = await orgPickAndUpload('/api/v1/org/logo', extensions: const ['png', 'jpg', 'jpeg', 'webp'], context: ctx);
      if (up == null) return;
      s.preview = null;
      s.setLogo('${up['url']}');
      if (draw) preview();
    }

    final rows = asInt(_data?['total']);
    if (!_super && !widget.embedded) {
      await showAppDrawer<void>(
        context,
        title: 'ad6_exp_title'.tr.replaceAll('{name}', _set == null ? '' : _setTitle(_set!)),
        width: AppWidth.strip + AppWidth.chip * 2,
        builder: (ctx) => AdmExportDesignBody(state: s, rows: List.of(_rows), cell: _cell, total: rows, onPreview: preview, onLogo: () => logo(ctx, draw: false)),
        actions: [
          ListenableBuilder(
            listenable: s,
            builder: (ctx, _) => AdmExportFoot(
              exporting: s.exporting,
              saving: s.saving,
              onExport: () => exportNow(ctx),
              onSave: () => saveOnly(ctx),
            ),
          ),
        ],
      );
      s.dispose();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => preview());
    await showAppDrawer<void>(
      context,
      title: 'a2f_design_title'.tr,
      width: AppWidth.form.max * .87,
      builder: (ctx) => DataExportDesignBody(
        state: s,
        onPreview: preview,
        onLogo: () => logo(ctx),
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
            onPressed: s.saving || s.exporting ? null : () => saveOnly(ctx),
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

  Widget _tilesPicker() => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AdmSecHeading(title: 'a2f_dc_pick'.tr, note: 'a2f_dc_pick_sub'.tr),
          AppSpace.gapSm,
          AppHScroll(
            child: Row(children: [
              for (final s in _sets)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                  child: DataSetTile(
                    key: ValueKey('dc.set.${s['key']}'),
                    icon: _setIcon('${s['key']}'),
                    tone: _setTone(context, '${s['key']}'),
                    title: _setTitle(s),
                    // the server's own count of each set, or the open set's total
                    count: s['count'] is num ? s['count'] as num : (_key == s['key'] && _data != null && _search.isEmpty && _range == null && _status == null ? asInt(_data!['total']) : null),
                    selected: _key == s['key'],
                    onTap: () => _open('${s['key']}'),
                  ),
                ),
            ]),
          ),
        ]),
      );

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
    final color = _super ? c.kit.warmTone.color : c.kit.accent(AppAccent.sky).color;
    // how the 30 days compare with the 30 before them, when the server says
    final delta = asMap(d['summary'])['delta_pct'];
    return SupCard(
      title: 'a2f_dc_activity'.tr,
      trailing: delta is num && !_super
          ? AppStatusBadge(label: '${delta > 0 ? '+' : ''}${appPercent(delta.round())}', tone: delta < 0 ? AppTone.danger : AppTone.success, dense: true)
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SupMiniBars(values: values, color: color, height: _super ? AppSpace.xxxl : AppSpace.xxxl * 2 - AppSpace.sm, label: 'a2f_dc_activity'.tr),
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

  bool get _canImport => _key == 'parents' && _sets.any((s) => s['key'] == 'parents' && s['can_import'] == true);

  Widget _tools(List<Map<String, dynamic>> cols) {
    final field = _data == null ? 'status' : _summaryField(_data!);
    final canImport = _canImport;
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
      if (canImport && (_super || widget.embedded)) ...[
        AppChoiceChip(label: 'a2f_dc_template'.tr, icon: Icons.description_outlined, selected: false, onTap: _parentsTemplate),
        AppChoiceChip(
          label: 'a2f_dc_import'.tr,
          icon: Icons.upload_file_rounded,
          selected: false,
          onTap: _importing ? null : _importParents,
        ),
      ],
      if (widget.embedded || !_super)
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
    // the row's number is in the export, not on the super admin's screen (the reference)
    final cols = all.where((c) => !_hidden.contains('${c['key']}') && !(_super && !widget.embedded && c['key'] == 'id')).toList();
    final shown = _rows.length;
    final total = asInt(d['total']);
    final firstText = cols.indexWhere((c) => c['key'] != 'id');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tools(all),
        if (_canImport && !_super && !widget.embedded) ...[
          AppSpace.gapSm,
          DataImportBanner(busy: _importing, onTemplate: _parentsTemplate, onImport: _importParents),
        ],
        AppSpace.gapSm,
        if (_error != null)
          AppErrorState(compact: true, message: appErrorMessage(_error), onRetry: () => _open(_key!))
        else if (_loading && _rows.isEmpty)
          const AppLoadingState(shape: AppLoadingShape.table, items: 4)
        else if (_rows.isEmpty)
          AppEmpty(icon: Icons.inbox_rounded, title: 'a2f_dc_empty'.tr)
        else if (!_super && !widget.embedded)
          AdmTable<Map<String, dynamic>>(
            rows: _rows,
            columns: [
              // the name leads the row; the row's number is in the export
              for (final (i, col) in [
                if (firstText >= 0) cols[firstText],
                for (final (i, x) in cols.indexed) if (i != firstText && x['key'] != 'id') x,
              ].indexed)
                AdmCol(
                  label: t('${col['ar']}', '${col['en']}'),
                  id: '${col['key']}',
                  flex: switch ('${col['key']}') { 'email' || 'parent_email' || 'student_email' || 'title' || 'subject' => 3, _ => 2 },
                  phone: i == 0 || const {'status', 'phone', 'created_at'}.contains('${col['key']}'),
                  cell: (context, row) {
                    final k = '${col['key']}';
                    final v = row[k];
                    if (k == 'status') return Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: _cell(k, v), tone: _toneOf('$v'), dense: true));
                    return Text(
                      _cell(k, v).isEmpty ? '—' : (k.endsWith('phone') ? appDigits(_cell(k, v)) : _cell(k, v)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: const {'email', 'phone', 'parent_email', 'parent_phone', 'student_email'}.contains(k) ? TextDirection.ltr : null,
                      style: i == 0 ? AppType.bodyStrong(context) : AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w400),
                    );
                  },
                ),
            ],
          )
        else
          SupTable(
            boxed: true,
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
    final delta = asMap(d['summary'])['delta_pct'];
    final top = by.entries.isEmpty ? null : by.entries.reduce((a, b) => asInt(a.value) >= asInt(b.value) ? a : b);
    return [
      AppHeroStat(value: supNumber(total), label: _super && _set != null ? _setTitle(_set!) : 'a2f_dc_total'.tr),
      AppHeroStat(
        value: supNumber(last30),
        label: 'a2f_dc_30d'.tr,
        delta: _super && delta is num ? '${delta > 0 ? '+' : ''}${appPercent(delta.round())}' : null,
      ),
      if (_super)
        AppHeroStat(value: supNumber(_sets.length), label: 'a2f_dc_sets'.tr)
      else if (top != null && total > 0)
        AppHeroStat(value: appPercent((asInt(top.value) * 100 / total).round()), label: _cell(field, top.key)),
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
          physics: const AlwaysScrollableScrollPhysics(),
          padding: widget.embedded ? const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xxl) : SupPage.bodyPadding(context),
          children: [
            _super || widget.embedded ? _chipsPicker() : _tilesPicker(),
            if (failedFirst)
              Padding(padding: const EdgeInsets.only(top: AppSpace.lg), child: AppErrorState(message: appErrorMessage(_error), onRetry: () => _open(_key!)))
            else if (d == null)
              const Padding(padding: EdgeInsets.only(top: AppSpace.md), child: AppLoadingState(shape: AppLoadingShape.table, items: 4))
            else ...[
              const SizedBox(height: AdmSplit.gap),
              supPair(box.maxWidth, _breakdown(d), _activity(d)),
              const SizedBox(height: AdmSplit.gap),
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
      width: AppWidth.full,
      ride: true,
      title: t('مركز البيانات', 'Data Center'),
      headline: _super || set == null || d == null
          ? 'a2f_dc_head'.tr
          : 'a2f_dc_head_set'.tr.replaceAll('{set}', _setTitle(set)).replaceAll('{n}', supNumber(total)),
      subtitle: _super ? 'a2f_dc_line'.tr : 'a2f_dc_line_adm'.tr,
      onRefresh: _loading || _setsLoading ? null : _refresh,
      updatedAt: _super ? null : _loadedAt,
      stats: _stats(),
      primaryAction: _sets.isEmpty
          ? null
          : (_super ? AppButton.primary : AppButton.hot)(
              label: 'a2f_export'.tr,
              icon: Icons.file_download_outlined,
              busy: _designing,
              expand: MediaQuery.sizeOf(context).width < AppWidth.strip + AppWidth.chip,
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
    var accent = '${cfg['accent'] ?? '#${AppTheme.primaryHex}'}';
    if (accent.toUpperCase() == '#0F7B5F') accent = '#${AppTheme.primaryHex}';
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
        final colors = {'#${AppTheme.primaryHex}': c.primary, '#7C3AED': c.purple, '#C98A3E': c.accent2, '#2563EB': hexColor('#2563EB', c.charcoal),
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
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.chip),
              border: Border.all(color: c.kit.line, width: AppBorder.hairline),
              boxShadow: AppElevation.of(context, 1),
            ),
            child: Stack(children: [
              if (s.preview != null)
                Positioned.fill(child: Padding(padding: const EdgeInsets.all(AppSpace.xs), child: Image.memory(s.preview!, fit: BoxFit.contain)))
              else
                Positioned.fill(child: _PageSketch(state: s, accent: colors[s.accent] ?? c.primary)),
              PositionedDirectional(
                bottom: 0,
                end: 0,
                child: s.busy
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpace.sm),
                        child: SizedBox(width: AppIconSize.sm, height: AppIconSize.sm, child: CircularProgressIndicator(strokeWidth: AppBorder.focus)),
                      )
                    : AppIconButton(icon: Icons.refresh_rounded, tooltip: t('تحديث المعاينة', 'Refresh the preview'), onPressed: onPreview),
              ),
            ]),
          ),
          AppSpace.gapMd,
          LayoutBuilder(builder: (context, box) {
            final a = field(s.title, 'a2f_design_t'.tr), b = field(s.footer, 'a2f_design_footer'.tr);
            if (box.maxWidth < AppWidth.control) return Column(children: [a, b]);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), AppSpace.gapSm, Expanded(child: b)]);
          }),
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
          Wrap(children: [
            AppTabs(
              hug: true,
              items: [AppTabItem(t('عرضي', 'Landscape')), AppTabItem(t('طولي', 'Portrait'))],
              index: s.orientation == 'portrait' ? 1 : 0,
              onChanged: (i) {
                s.change(() => s.orientation = i == 1 ? 'portrait' : 'landscape');
                onPreview();
              },
            ),
          ]),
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
          // more of the report's look: below the reference's fields
          AppSpace.gapSm,
          field(s.subtitle, t('العنوان الفرعي', 'Subtitle')),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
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
          ),
          AppSwitchTile(
            title: t('إظهار تاريخ الإصدار', 'Show the date'),
            value: s.showDate,
            onChanged: (v) {
              s.change(() => s.showDate = v);
              onPreview();
            },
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
                flex: i == 0 ? 2 : 1,
                child: Container(
                  height: AppSpace.xs - AppSpace.xxs / 2,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.xxs)),
                ),
              ),
            ],
          ]),
        );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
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
              alignment: AlignmentDirectional.centerStart,
              child: Text('${t('صدر', 'Issued')} ${AppTime.date(DateTime.now().toUtc())}', style: AppType.overline(context).copyWith(color: c.textLight)),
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
        DataImportFoot(
          onCopy: () async {
            await Clipboard.setData(ClipboardData(text: creds.map((c) => '${c['email']}\t${c['password']}').join('\n')));
            showAppNotice(t('تم النسخ', 'Copied'));
          },
          onExcel: () => exportAppTable(
            AppTableExport(id: 'admin.parents.passwords', title: 'a2f_imp_passwords'.tr, columns: [
              AppExportColumn('name', t('الاسم', 'Name')),
              AppExportColumn('email', t('البريد', 'Email')),
              AppExportColumn('password', t('كلمة المرور', 'Password')),
            ], rows: creds),
            AppExportFormat.xlsx,
          ),
        ),
      Builder(builder: (ctx) => AppButton.ghost(label: 'close'.tr, onPressed: () => Navigator.pop(ctx))),
    ],
  );
}

/// The import dialog's foot: copy every password (wide), or keep them as an Excel file.
class DataImportFoot extends StatelessWidget {
  const DataImportFoot({super.key, required this.onCopy, required this.onExcel});

  final VoidCallback onCopy, onExcel;

  @override
  Widget build(BuildContext context) => AdmFootRow(
        main: AppButton.primary(label: 'a2f_imp_copy'.tr, icon: Icons.copy_rounded, expand: true, onPressed: onCopy),
        other: (wide) => AppButton.secondary(label: 'ad6_imp_excel'.tr, icon: Icons.file_download_outlined, expand: !wide, onPressed: onExcel),
      );
}

/// The body of [showDataImportResult] from plain values (the layout test pumps it).
class DataImportResultView extends StatelessWidget {
  const DataImportResultView({super.key, required this.created, required this.linked, this.errors = const [], this.credentials = const []});

  final int created, linked;
  final List<Map<String, dynamic>> errors, credentials;

  /// "Rows 14, 22 and 37: the phone number is missing."
  static String _rowsLine(List<String> rows, String error) => appDigits(rows.length == 1
      ? '${'a2f_imp_row'.tr} ${rows.single}: $error'
      : 'ad6_imp_rows'.tr.replaceAll('{rows}', rows.join(t('، ', ', '))).replaceAll('{e}', error));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final groups = <String, List<String>>{};
    for (final e in errors) {
      (groups['${e['error']}'] ??= []).add('${e['row']}');
    }
    Widget figure(int n, String label, {bool bad = false}) => Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: bad ? c.kit.error.tint.withValues(alpha: .35) : c.inputBg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: bad ? c.kit.error.color.withValues(alpha: .4) : c.divider, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(supNumber(n), style: AppType.headline(context).copyWith(color: bad ? c.kit.error.ink : c.textDark)),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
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
        SupBanner(
          tone: SupBannerTone.bad,
          text: [for (final g in groups.entries.take(6)) _rowsLine(g.value, g.key)].join('\n') +
              (groups.length > 6 ? '\n${'a2f_imp_more_errors'.tr.replaceAll('{n}', appNumber(groups.entries.skip(6).fold<int>(0, (n, g) => n + g.value.length)))}' : ''),
          action: AdmLink(
            label: 'ad6_imp_err_file'.tr,
            onTap: () => exportAppTable(
              AppTableExport(id: 'admin.parents.import_errors', title: 'a2f_imp_errors'.tr, columns: [
                AppExportColumn('row', 'a2f_imp_row'.tr),
                AppExportColumn('error', t('الخطأ', 'Error')),
              ], rows: errors),
              AppExportFormat.xlsx,
            ),
          ),
        ),
      ],
      if (credentials.isNotEmpty) ...[
        AppSpace.gapMd,
        Row(children: [
          Expanded(child: Text('a2f_imp_passwords'.tr, style: AppType.section(context))),
          Text('a2f_imp_once'.tr, style: AppType.meta(context)),
        ]),
        AppSpace.gapXs,
        for (final cr in credentials.take(4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Row(children: [
              Expanded(
                child: Text('${cr['name'] ?? cr['email']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: cr['name'] == null ? TextDirection.ltr : null,
                    style: AppType.row(context).copyWith(color: c.textDark)),
              ),
              const SizedBox(width: AppSpace.sm),
              AdmCodeBox(
                child: SelectableText('${cr['password']}',
                    textDirection: TextDirection.ltr, style: AppType.meta(context).copyWith(color: c.textDark)),
              ),
            ]),
          ),
        if (credentials.length > 4)
          Text('a2f_imp_more'.tr.replaceAll('{n}', appNumber(credentials.length - 4)), style: AppType.meta(context)),
      ],
    ]);
  }
}
