// lib/features/org/govorg/go_sa_pages.dart — gov-org Phase 4 screens (B4 Student Affairs; D-2560 – D-2569).
// Staff: the unit home (nine tiles), the admission board with its cycles, the nomination import wizard (file → map →
// preview → confirm), the verification queue (one paper at a time, accept / return with a reason chip, auto-advance),
// the desk, one student file (fields, papers with their stamps, readiness, manual flags), status decisions and the
// rollover, the military radar, transfers and their tasks, and the discipline register (`vault`: counts only for
// whoever is not on its list). Student: the admission journey (stations, one next step, three data steps, the
// folder with link uploads, the desk appointment) and the activation of a nominated applicant.
// The server decides who may do what; these screens only draw what it answers. Every page body is plain values.
library;

import 'dart:convert' show utf8;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, confirm, t;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_common.dart';
import 'go_models.dart';
import 'go_requests_pages.dart' show goDate;
import 'go_sa_api.dart';
import 'go_sa_models.dart';
import 'go_unit_page.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

Widget _card(BuildContext context, List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

IconData _tileIcon(String key) => switch (key) {
      'admission' => Icons.how_to_reg_rounded,
      'people' => Icons.groups_rounded,
      'queue' => Icons.fact_check_rounded,
      'status' => Icons.rule_folder_rounded,
      'military' => Icons.shield_rounded,
      'documents' => Icons.description_rounded,
      'transfers' => Icons.swap_horiz_rounded,
      'discipline' => Icons.gavel_rounded,
      _ => Icons.insights_rounded,
    };

// ═════ the unit home ═════

class GoSaHomePage extends StatelessWidget {
  const GoSaHomePage({super.key, required this.orgId});

  final int orgId;

  void _open(BuildContext context, GoSaHome h, String key) {
    final p = switch (key) {
      'admission' => GoSaAdmissionPage(orgId: orgId),
      'people' => GoSaFilesPage(orgId: orgId),
      'queue' => GoSaQueuePage(orgId: orgId),
      'status' => GoSaStatusPage(orgId: orgId),
      'military' => GoSaMilitaryPage(orgId: orgId),
      'documents' => GoUnitPage(orgId: orgId, unitId: h.unitId),
      'transfers' => GoSaTransfersPage(orgId: orgId),
      'discipline' => GoSaDisciplinePage(orgId: orgId),
      _ => null,
    };
    if (p != null) goPush(context, p);
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_title'),
      child: GoLoader<GoSaHome>(
        load: () => GoSaApi(orgId).home(),
        builder: (context, h, reload) => GoSaHomeBody(
          home: h,
          onTile: (k) async {
            _open(context, h, k);
          },
          onDesk: () => goPush(context, GoSaDeskPage(orgId: orgId)),
        ),
      ),
    );
  }
}

class GoSaHomeBody extends StatelessWidget {
  const GoSaHomeBody({super.key, required this.home, this.onTile, this.onDesk});

  final GoSaHome home;
  final void Function(String key)? onTile;
  final VoidCallback? onDesk;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      AppActionCard(icon: Icons.point_of_sale_rounded, title: gs('sa_desk'), subtitle: gs('sa_desk_sub'), onTap: onDesk),
      const SizedBox(height: AppSpace.md),
      GovTileGrid(compact: true, children: [
        for (final t in home.tiles)
          GovTile(
            compact: true,
            icon: _tileIcon(t.key),
            title: t.label.isEmpty ? gs('sa_tile_${t.key}') : t.label,
            number: t.count,
            description: t.key == 'reports' ? gs('sa_reports_later') : (t.key == 'discipline' && !home.disciplineAccess ? gs('sa_vault') : null),
            onTap: t.key == 'reports' || onTile == null ? null : () => onTile!(t.key),
          ),
      ]),
    ]);
  }
}

// ═════ the admission board + cycles (STU-AC1, AC2, AC9) ═════

class GoSaAdmissionPage extends StatefulWidget {
  const GoSaAdmissionPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaAdmissionPage> createState() => _GoSaAdmissionPageState();
}

class _GoSaAdmissionPageState extends State<GoSaAdmissionPage> {
  final _key = GlobalKey<GoLoaderState<GoSaBoard>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _reload() async => _key.currentState?.reload();

  Future<void> _newCycle() async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => const _CycleSheet());
    if (body == null) return;
    if ((await orgCall(() => _api.createCycle(body), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _open(GoSaCycle c) async {
    if ((await orgCall(() => _api.openCycle(c.id), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _selfApply(GoSaCycle c, bool on) async {
    if ((await orgCall(() => _api.setSelfApply(c.id, on), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _close(GoSaCycle c) async {
    if (!await confirm(context, message: gs('sa_close_confirm'), danger: true)) return;
    if ((await orgCall(() => _api.closeCycle(c.id), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _enrol(GoSaCycle c) async {
    if (!await confirm(context, message: gs('sa_enrol_confirm'))) return;
    try {
      final r = await _api.confirmEnrollment(c.id);
      showAppNotice('${gs('sa_enrolled_n')} ${r['enrolled'] ?? 0} · ${gs('sa_skipped_n')} ${(r['skipped'] is List ? (r['skipped'] as List).length : r['skipped']) ?? 0}');
      await _reload();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_admission'),
      child: GoLoader<GoSaBoard>(
        key: _key,
        load: () => _api.board(),
        builder: (context, b, _) => GoSaBoardBody(
          board: b,
          onNewCycle: _newCycle,
          onOpen: _open,
          onClose: _close,
          onSelfApply: _selfApply,
          onPending: () async {
            await goPush(context, GoSaFilesPage(orgId: widget.orgId, status: 'applied', title: gs('sa_applications')));
            await _reload();
          },
          onEnrol: _enrol,
          onImport: b.cycle == null
              ? null
              : () async {
                  await goPush(context, GoSaImportPage(orgId: widget.orgId, cycleId: b.cycle!.id, mapping: b.mapping));
                  await _reload();
                },
          onStation: (s) => goPush(context, GoSaFilesPage(orgId: widget.orgId, status: s.key, title: s.label)),
          onQueue: () async {
            await goPush(context, GoSaQueuePage(orgId: widget.orgId));
            await _reload();
          },
        ),
      ),
    );
  }
}

IconData _stationIcon(String key) => switch (key) {
      'nominated' => Icons.person_add_alt_1_rounded,
      'account_activated' => Icons.how_to_reg_rounded,
      'data_completed' => Icons.edit_note_rounded,
      'ready_for_desk' => Icons.point_of_sale_rounded,
      'enrolled' => Icons.school_rounded,
      'no_show' => Icons.person_off_rounded,
      _ => Icons.flag_circle_rounded,
    };

class GoSaBoardBody extends StatelessWidget {
  const GoSaBoardBody({super.key, required this.board, this.onNewCycle, this.onOpen, this.onClose, this.onEnrol, this.onImport, this.onStation, this.onQueue, this.onSelfApply, this.onPending});

  final void Function(GoSaCycle c, bool on)? onSelfApply;

  /// Opens the public applications waiting for the desk.
  final VoidCallback? onPending;

  final GoSaBoard board;
  final VoidCallback? onNewCycle;
  final void Function(GoSaCycle c)? onOpen;
  final void Function(GoSaCycle c)? onClose;
  final void Function(GoSaCycle c)? onEnrol;
  final VoidCallback? onImport;
  final void Function(GoSaStation s)? onStation;

  /// Opens the verification queue (the papers waiting for review).
  final VoidCallback? onQueue;

  @override
  Widget build(BuildContext context) {
    final c = board.cycle;
    final ready = board.stations.where((s) => s.key == 'ready_for_desk').fold(0, (a, s) => a + s.count);
    return ListView(padding: _pad, children: [
      if (c == null) ...[
        AppEmpty(icon: Icons.event_available_rounded, title: gs('sa_no_cycle'), message: gs('sa_no_cycle_body')),
        if (onNewCycle != null) AppButton(label: gs('sa_new_cycle'), icon: Icons.add_rounded, onPressed: onNewCycle),
      ] else ...[
        _card(context, [
          _chips([
            Text('${gs('sa_cycle')} ${c.year}', style: AppType.section(context)),
            GovStatusChip(label: gs('sa_cycle_${c.status}'), category: c.status == 'open' ? GovChipCategory.positive : GovChipCategory.inactive),
          ]),
          const SizedBox(height: AppSpace.xs),
          Text('${gs('sa_starts')} ${goDate(c.startsOn)} · ${countText(c.files, ar1: 'ملف واحد', ar2: 'ملفان', arFew: '{n} ملفات', arMany: '{n} ملفًا', en1: '1 file', en: '{n} files')}',
              style: AppType.body(context).copyWith(color: context.colors.textMedium)),
          const SizedBox(height: AppSpace.sm),
          _chips([
            if (c.status == 'draft' && onOpen != null) AppButton(label: gs('sa_open_cycle'), variant: AppButtonVariant.secondary, onPressed: () => onOpen!(c)),
            if (c.status != 'closed' && onImport != null)
              AppButton(label: gs(board.imported ? 'sa_import_more' : 'sa_import'), icon: Icons.upload_file_rounded, onPressed: onImport),
            if (c.status == 'open' && ready > 0 && onEnrol != null) AppButton(label: gs('sa_confirm_enrol'), variant: AppButtonVariant.secondary, onPressed: () => onEnrol!(c)),
          ]),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (c.status != 'closed' && onSelfApply != null) ...[
          _card(context, [
            AppSwitchTile(title: gs('sa_self_apply'), subtitle: gs('sa_self_apply_body'), value: c.selfApply, onChanged: (v) => onSelfApply!(c, v)),
            if (c.joinLink.isNotEmpty)
              Row(children: [
                Expanded(child: Text(c.joinLink, textDirection: TextDirection.ltr, style: AppType.meta(context))),
                IconButton(
                  tooltip: gs('sa_copy_link'),
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: c.joinLink));
                    showAppNotice(gs('sa_link_copied'));
                  },
                ),
              ]),
          ]),
          _gap,
        ],
        if (c.pending > 0 && onPending != null) ...[
          AppActionCard(icon: Icons.how_to_reg_rounded, title: gs('sa_applications'), subtitle: countText(c.pending, ar1: 'طلب واحد', ar2: 'طلبان', arFew: '{n} طلبات', arMany: '{n} طلبًا', en1: '1 application', en: '{n} applications'), onTap: () async => onPending!()),
          _gap,
        ],
        if (board.queue > 0 && onQueue != null) ...[
          AppActionCard(icon: Icons.fact_check_rounded, title: gs('sa_queue_waiting').replaceAll(':', ''), subtitle: countText(board.queue, ar1: 'ورقة واحدة', ar2: 'ورقتان', arFew: '{n} أوراق', arMany: '{n} ورقة', en1: '1 paper', en: '{n} papers'), onTap: () async => onQueue!()),
          _gap,
        ],
        GoSection(
          title: gs('sa_stations'),
          child: GovTileGrid(compact: true, children: [
            for (final s in board.stations.where((s) => s.count > 0 || const ['nominated', 'account_activated', 'data_completed', 'ready_for_desk', 'enrolled'].contains(s.key)))
              GovTile(compact: true, icon: _stationIcon(s.key), title: s.label.isEmpty ? s.key : s.label, number: s.count, onTap: onStation == null ? null : () => onStation!(s)),
          ]),
        ),
        if (board.queue > 0 && onQueue == null) GoQuiet('${gs('sa_queue_waiting')} ${board.queue}', icon: Icons.fact_check_outlined),
        // ending the cycle is final: it sits apart from the daily actions, at the end of the page
        if (c.status == 'open' && onClose != null) ...[
          _gap,
          Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('sa_close_cycle'), variant: AppButtonVariant.ghost, onPressed: () => onClose!(c))),
        ],
        if (c.status == 'closed' && onNewCycle != null) ...[
          _gap,
          AppButton(label: gs('sa_new_cycle'), icon: Icons.add_rounded, variant: AppButtonVariant.secondary, onPressed: onNewCycle),
        ],
      ],
    ]);
  }
}

class _CycleSheet extends StatefulWidget {
  const _CycleSheet();

  @override
  State<_CycleSheet> createState() => _CycleSheetState();
}

class _CycleSheetState extends State<_CycleSheet> {
  final _year = TextEditingController(text: '${DateTime.now().year}/${DateTime.now().year + 1}');
  final _cap = TextEditingController(text: '150');
  DateTime _start = DateTime.now();
  bool _selfApply = false;

  @override
  void dispose() {
    _year.dispose();
    _cap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: gs('sa_new_cycle'), children: [
      AppField(controller: _year, label: gs('sa_year')),
      _gap,
      AppButton(
        label: '${gs('sa_starts')} ${goDate(_iso(_start))}',
        variant: AppButtonVariant.secondary,
        icon: Icons.event_rounded,
        onPressed: () async {
          final now = DateTime.now();
          final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 2), initialDate: _start);
          if (d != null) setState(() => _start = d);
        },
      ),
      _gap,
      AppField(controller: _cap, label: gs('sa_capacity'), keyboard: TextInputType.number),
      _gap,
      AppSwitchTile(title: gs('sa_self_apply'), subtitle: gs('sa_self_apply_body'), value: _selfApply, onChanged: (v) => setState(() => _selfApply = v)),
      const SizedBox(height: AppSpace.md),
      AppButtonRow(
        primary: AppButton(
          label: gs('sa_save'),
          onPressed: () => Navigator.of(context).pop(<String, dynamic>{
            'year': _year.text.trim(),
            'starts_on': _iso(_start),
            'desk_capacity': int.tryParse(_cap.text.trim()),
            'self_apply': _selfApply,
          }),
        ),
        secondary: [AppButton(label: gs('sa_cancel'), variant: AppButtonVariant.ghost, onPressed: () => Navigator.of(context).pop())],
      ),
    ]);
  }
}

// ═════ the import wizard (STU-AC1, R3, R10) ═════

class GoSaImportPage extends StatefulWidget {
  const GoSaImportPage({super.key, required this.orgId, required this.cycleId, this.mapping = const {}});

  final int orgId;
  final int cycleId;
  final Map<String, String> mapping;

  @override
  State<GoSaImportPage> createState() => _GoSaImportPageState();
}

class _GoSaImportPageState extends State<GoSaImportPage> {
  String _fileName = '';
  List<String> _headers = const [];
  List<Map<String, String>> _rows = const [];
  late final Map<String, String?> _map = {for (final f in goSaImportFields) f: widget.mapping[f]};
  String _source = 'coordination_stage';
  String _scope = 'additions';
  GoSaBatch? _batch;
  bool _busy = false;

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['csv', 'tsv', 'txt']);
    if (f == null || !mounted) return;
    final bytes = await f.readAsBytes();
    final grid = goParseCsv(utf8.decode(bytes, allowMalformed: true));
    if (grid.length < 2) {
      showAppNotice(gs('sa_import_empty'), error: true);
      return;
    }
    setState(() {
      _fileName = f.name;
      _headers = grid.first;
      _rows = goCsvRecords(grid);
      _batch = null;
      for (final k in goSaImportFields) {
        _map[k] ??= _headers.contains(k) ? k : null;
      }
    });
  }

  Future<void> _preview() async {
    setState(() => _busy = true);
    try {
      final b = await _api.preview(
        cycleId: widget.cycleId,
        rows: _rows,
        mapping: {for (final e in _map.entries) if (e.value != null) e.key: e.value!},
        source: _source,
        scope: _scope,
        fileName: _fileName,
      );
      if (mounted) setState(() => _batch = b);
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final b = _batch;
    if (b == null) return;
    final r = await orgCall(() => _api.confirmBatch(b.id), ok: gs('sa_import_done'));
    if (r.ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _discard() async {
    final b = _batch;
    if (b == null) return;
    await orgCall(() => _api.discardBatch(b.id));
    if (mounted) setState(() => _batch = null);
  }

  @override
  Widget build(BuildContext context) {
    final b = _batch;
    return OrgPushedPage(
      title: gs('sa_import'),
      child: b != null
          ? GoSaPreviewBody(batch: b, onConfirm: _confirm, onDiscard: _discard)
          : ListView(padding: _pad, children: [
              GoSection(
                title: gs('sa_import_step1'),
                child: AppButton(
                  label: _fileName.isEmpty ? gs('sa_pick_file') : '$_fileName · ${_rows.length}',
                  icon: Icons.upload_file_rounded,
                  variant: AppButtonVariant.secondary,
                  onPressed: _pick,
                ),
              ),
              GoSection(
                title: gs('sa_import_source'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AppDropdown<String>(
                    value: _source,
                    decoration: InputDecoration(labelText: gs('sa_source')),
                    items: [for (final s in const ['coordination_stage', 'proximity_transfer', 'equivalent', 'international', 'transfer_in', 'manual']) DropdownMenuItem(value: s, child: Text(gs('sa_src_$s')))],
                    onChanged: (v) => setState(() => _source = v ?? _source),
                  ),
                  _gap,
                  AppDropdown<String>(
                    value: _scope,
                    decoration: InputDecoration(labelText: gs('sa_scope')),
                    items: [for (final s in const ['additions', 'full_list']) DropdownMenuItem(value: s, child: Text(gs('sa_scope_$s')))],
                    onChanged: (v) => setState(() => _scope = v ?? _scope),
                  ),
                ]),
              ),
              if (_headers.isNotEmpty)
                GoSection(
                  title: gs('sa_import_step2'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final f in goSaImportFields) ...[
                      AppDropdown<String?>(
                        value: _map[f],
                        decoration: InputDecoration(labelText: gs('sa_f_$f')),
                        items: [
                          DropdownMenuItem<String?>(value: null, child: Text(gs('sa_not_in_file'))),
                          for (final h in _headers) DropdownMenuItem<String?>(value: h, child: Text(h)),
                        ],
                        onChanged: (v) => setState(() => _map[f] = v),
                      ),
                      _gap,
                    ],
                  ]),
                ),
              AppButton(label: gs('sa_preview'), busy: _busy, onPressed: _rows.isEmpty || _busy ? null : _preview),
            ]),
    );
  }
}

AppTone _matchTone(String m) => switch (m) {
      'new' => AppTone.success,
      'updated' => AppTone.info,
      'duplicate' || 'moved_out' => AppTone.warning,
      'error' => AppTone.danger,
      _ => AppTone.neutral,
    };

class GoSaPreviewBody extends StatelessWidget {
  const GoSaPreviewBody({super.key, required this.batch, this.onConfirm, this.onDiscard});

  final GoSaBatch batch;
  final VoidCallback? onConfirm;
  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) {
    final b = batch;
    final shown = b.rows.where((r) => r.match != 'new' || r.messages.isNotEmpty).take(200).toList();
    return ListView(padding: _pad, children: [
      _chips([
        for (final m in const ['new', 'updated', 'duplicate', 'moved_out', 'error'])
          AppStatusBadge(label: '${gs('sa_m_$m')} ${b.count(m)}', tone: _matchTone(m), dense: true),
      ]),
      const SizedBox(height: AppSpace.md),
      if (b.count('error') > 0) GoQuiet(gs('sa_errors_skipped'), icon: Icons.error_outline_rounded),
      GoSection(
        title: gs('sa_preview_rows'),
        child: shown.isEmpty
            ? GoQuiet(gs('sa_preview_all_new'))
            : Column(children: [
                for (final r in shown)
                  _card(context, [
                    _chips([
                      Text(r.name.isEmpty ? '—' : r.name, style: AppType.bodyStrong(context)),
                      AppStatusBadge(label: gs('sa_m_${r.match}'), tone: _matchTone(r.match), dense: true),
                      if (r.last4.isNotEmpty) Text('…${r.last4}', style: AppType.meta(context)),
                    ]),
                    for (final m in r.messages) Text(m, style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
                  ]),
              ]),
      ),
      AppButtonRow(
        primary: AppButton(label: gs('sa_import_confirm'), onPressed: onConfirm),
        secondary: [AppButton(label: gs('sa_discard'), variant: AppButtonVariant.ghost, onPressed: onDiscard)],
      ),
    ]);
  }
}

// ═════ files list ═════

class GoSaFilesPage extends StatefulWidget {
  const GoSaFilesPage({super.key, required this.orgId, this.status, this.title});

  final int orgId;
  final String? status;
  final String? title;

  @override
  State<GoSaFilesPage> createState() => _GoSaFilesPageState();
}

class _GoSaFilesPageState extends State<GoSaFilesPage> {
  final _q = TextEditingController();
  final _key = GlobalKey<GoLoaderState<List<GoSaFile>>>();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: widget.title ?? gs('sa_tile_people'),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
          child: AppField(controller: _q, label: gs('sa_search'), onSubmitted: (_) => _key.currentState?.reload()),
        ),
        Expanded(
          child: GoLoader<List<GoSaFile>>(
            key: _key,
            load: () => GoSaApi(widget.orgId).files(status: widget.status, q: _q.text.trim()),
            builder: (context, files, reload) => GoSaFilesBody(
              files: files,
              onOpen: (f) async {
                await goPush(context, GoSaFilePage(orgId: widget.orgId, fileId: f.id));
                await reload();
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class GoSaFilesBody extends StatelessWidget {
  const GoSaFilesBody({super.key, required this.files, this.onOpen});

  final List<GoSaFile> files;
  final void Function(GoSaFile f)? onOpen;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return ListView(padding: _pad, children: [GoQuiet(gs('sa_files_empty'))]);
    return ListView(padding: _pad, children: [
      for (final f in files)
        _card(context, onTap: onOpen == null ? null : () => onOpen!(f), [
          _chips([
            Text(f.name.isEmpty ? '—' : f.name, style: AppType.bodyStrong(context)),
            GovStatusChip(label: f.statusAr.isEmpty ? f.status : f.statusAr, category: goSaChip(f.status)),
          ]),
          Text([if (f.fileNo != null) f.fileNo!, f.nidMasked.replaceAll(RegExp(r'^\*+'), '…')].join(' · '), style: AppType.meta(context)),
        ]),
    ]);
  }
}

// ═════ one file (STU-AC3, AC5, R2, R6) ═════

class GoSaFilePage extends StatefulWidget {
  const GoSaFilePage({super.key, required this.orgId, required this.fileId});

  final int orgId;
  final int fileId;

  @override
  State<GoSaFilePage> createState() => _GoSaFilePageState();
}

class _GoSaFilePageState extends State<GoSaFilePage> {
  final _key = GlobalKey<GoLoaderState<GoSaFile>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _flag(String flag) async {
    final proof = await askText(context, title: gs('sa_proof_title'), hint: gs('sa_proof_hint'));
    if (proof == null || proof.isEmpty) return;
    if ((await orgCall(() => _api.setFlags(widget.fileId, {flag: true, 'proof_url': proof}), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  Future<void> _waive(GoSaItem it) async {
    final why = await askText(context, title: gs('sa_waive'), hint: gs('sa_reason'));
    if (why == null || why.isEmpty) return;
    if ((await orgCall(() => _api.waive(it.id, why), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  Future<void> _release() async {
    final sig = await askText(context, title: gs('sa_release'), hint: gs('sa_signature'));
    if (sig == null || sig.isEmpty) return;
    if ((await orgCall(() => _api.releaseOriginals(widget.fileId, signature: sig), ok: gs('sa_released'))).ok) await _key.currentState?.reload();
  }

  Future<void> _verify(bool accept) async {
    String? why;
    if (!accept) {
      why = await askText(context, title: gs('sa_app_reject'), hint: gs('sa_reason'));
      if (why == null || why.isEmpty) return;
    }
    if ((await orgCall(() => _api.verifyApplication(widget.fileId, accept: accept, reason: why), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_file'),
      width: AppWidth.reading,
      child: GoLoader<GoSaFile>(
        key: _key,
        load: () => _api.file(widget.fileId),
        builder: (context, f, _) => f.status == 'applied'
            ? GoSaApplicationBody(file: f, onAccept: () => _verify(true), onReject: () => _verify(false))
            : GoSaFileBody(file: f, onFlag: _flag, onWaive: _waive, onRelease: f.pocket.isEmpty ? null : _release),
      ),
    );
  }
}

/// A public application waiting for the desk (F1-00): what was typed, one primary answer, the refusal in the menu.
class GoSaApplicationBody extends StatelessWidget {
  const GoSaApplicationBody({super.key, required this.file, this.onAccept, this.onReject});

  final GoSaFile file;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final f = file;
    return ListView(padding: _pad, children: [
      _card(context, [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _chips([
              Text(f.name, style: AppType.section(context)),
              GovStatusChip(label: f.statusAr.isEmpty ? f.status : f.statusAr, category: goSaChip(f.status)),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: t('المزيد', 'More'),
            icon: Icon(Icons.more_vert_rounded, color: context.colors.textMedium),
            onSelected: (_) => onReject?.call(),
            itemBuilder: (_) => [PopupMenuItem(value: 'reject', child: Text(gs('sa_app_reject')))],
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        for (final (label, value) in [
          (gs('sa_f_national_id'), f.nidMasked),
          (gs('sa_f_seat_no'), f.seatNo ?? ''),
          (gs('sa_f_total'), f.total ?? ''),
          (gs('sa_mobile'), f.mobile ?? ''),
        ])
          if (value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Row(children: [
                Expanded(flex: 2, child: Text(label, style: AppType.meta(context).copyWith(color: context.colors.textMedium))),
                Expanded(flex: 3, child: Text(value, style: AppType.body(context))),
              ]),
            ),
        const SizedBox(height: AppSpace.sm),
        AppButton(label: gs('sa_app_accept'), icon: Icons.check_rounded, onPressed: onAccept),
      ]),
    ]);
  }
}

/// The paper stamp of a sheet: its review state and, when the faculty keeps an original, where that original is.
class GoSaItemCard extends StatelessWidget {
  const GoSaItemCard({super.key, required this.item, this.onUpload, this.onWaive});

  final GoSaItem item;
  final VoidCallback? onUpload;
  final VoidCallback? onWaive;

  @override
  Widget build(BuildContext context) {
    final it = item;
    final head = _chips([
      Text(it.name.isEmpty ? it.key : it.name, style: AppType.bodyStrong(context)),
      GovStatusChip(label: it.reviewAr.isEmpty ? it.review : it.reviewAr, category: goSaChip(it.review)),
      if (it.original != 'not_required') GovStatusChip(label: it.originalAr.isEmpty ? it.original : it.originalAr, category: goSaChip(it.original)),
      if (!it.mandatory) AppStatusBadge(label: gs('sa_optional'), dense: true),
    ]);
    return _card(context, [
      if (onWaive == null)
        head
      else
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: head),
          // the exception sits in the paper's menu, not beside the daily actions
          PopupMenuButton<String>(
            key: ValueKey('sa_item_menu_${it.id}'),
            tooltip: t('المزيد', 'More'),
            icon: Icon(Icons.more_vert_rounded, color: context.colors.textMedium),
            onSelected: (_) => onWaive!(),
            itemBuilder: (_) => [PopupMenuItem(value: 'waive', child: Text(gs('sa_waive')))],
          ),
        ]),
      if (it.reason != null && it.reason!.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text('${gs('sa_returned_why')} ${it.reason}', style: AppType.meta(context).copyWith(color: context.colors.danger)),
      ],
      if (!it.byStudent) Text(gs('sa_by_${it.suppliedBy}'), style: AppType.meta(context)),
      if (onUpload != null) ...[
        _gap,
        _chips([AppButton(label: gs(it.review == 'missing' ? 'sa_upload' : 'sa_reupload'), icon: Icons.link_rounded, variant: AppButtonVariant.secondary, onPressed: onUpload)]),
      ],
    ]);
  }
}

class GoSaReadinessStrip extends StatelessWidget {
  const GoSaReadinessStrip({super.key, required this.readiness});

  final GoSaReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final r = readiness;
    return r.ready
        ? AppStatusBadge(label: gs('sa_ready'), tone: AppTone.success, icon: Icons.verified_rounded)
        : _chips([for (final ch in r.chips) AppStatusBadge(label: ch, tone: AppTone.warning, dense: true)]);
  }
}

class GoSaFileBody extends StatelessWidget {
  const GoSaFileBody({super.key, required this.file, this.onFlag, this.onWaive, this.onRelease});

  final GoSaFile file;
  final void Function(String flag)? onFlag;
  final void Function(GoSaItem item)? onWaive;
  final VoidCallback? onRelease;

  @override
  Widget build(BuildContext context) {
    final f = file;
    final c = context.colors;
    // ONE next step: the first record still missing; the others wait in the ⋮ menu beside it
    final todo = onFlag == null ? const <String>[] : [for (final k in const ['medical', 'fees', 'fees_relief']) if (f.readiness.flags[k] != true && !(k == 'fees_relief' && f.readiness.flags['fees'] == true)) k];
    return ListView(padding: _pad, children: [
      _chips([
        Text(f.name, style: AppType.pageTitle(context)),
        GovStatusChip(label: f.statusAr.isEmpty ? f.status : f.statusAr, category: goSaChip(f.status)),
        if (f.frozen) AppStatusBadge(label: gs('sa_frozen'), tone: AppTone.warning, icon: Icons.ac_unit_rounded, dense: true),
        if (f.assisted) AppStatusBadge(label: gs('sa_assisted'), tone: AppTone.info, dense: true),
      ]),
      const SizedBox(height: AppSpace.sm),
      GoSaReadinessStrip(readiness: f.readiness),
      if (todo.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Expanded(child: AppButton(label: gs('sa_flag_${todo.first}'), icon: Icons.check_circle_outline_rounded, onPressed: () => onFlag!(todo.first))),
          if (todo.length > 1)
            PopupMenuButton<String>(
              key: const ValueKey('sa_flag_menu'),
              tooltip: gs('sa_manual'),
              icon: Icon(Icons.more_vert_rounded, color: c.textMedium),
              onSelected: onFlag,
              itemBuilder: (_) => [for (final k in todo.skip(1)) PopupMenuItem(value: k, child: Text(gs('sa_flag_$k')))],
            ),
        ]),
      ],
      const SizedBox(height: AppSpace.md),
      GoSection(
        title: gs('sa_data'),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final x in f.fields.where((x) => x.value != null && x.value!.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 2, child: Text(x.label, style: AppType.meta(context).copyWith(color: c.textMedium))),
                  Expanded(flex: 3, child: Text(x.value!, style: AppType.body(context))),
                  if (x.locked) Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
                ]),
              ),
          ]),
        ),
      ),
      GoSection(
        title: gs('sa_papers'),
        child: Column(children: [
          for (final it in f.items) GoSaItemCard(item: it, onWaive: onWaive != null && it.review != 'accepted' && it.review != 'waived' ? () => onWaive!(it) : null),
        ]),
      ),
      if (f.pocket.isNotEmpty)
        GoSection(
          title: gs('sa_pocket'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final it in f.pocket) Text('• ${it.name}', style: AppType.body(context)),
            if (onRelease != null) ...[_gap, AppButton(label: gs('sa_release'), variant: AppButtonVariant.secondary, onPressed: onRelease)],
          ]),
        ),
    ]);
  }
}

// ═════ the verification queue (STU-AC4) ═════

class GoSaQueuePage extends StatefulWidget {
  const GoSaQueuePage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaQueuePage> createState() => _GoSaQueuePageState();
}

class _GoSaQueuePageState extends State<GoSaQueuePage> {
  final _key = GlobalKey<GoLoaderState<GoSaQueueNext?>>();
  final _skip = <int>[];

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _decide(GoSaQueueNext n, bool accept, String? reason) async {
    final r = await orgCall(() => _api.review(n.item.id, accept: accept, reasonCode: reason));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_queue'),
      child: GoLoader<GoSaQueueNext?>(
        key: _key,
        load: () => _api.nextInQueue(skip: _skip),
        builder: (context, n, reload) => GoSaQueueBody(
          next: n,
          onAccept: n == null ? null : () => _decide(n, true, null),
          onReturn: n == null ? null : (code) => _decide(n, false, code),
          onSkip: n == null
              ? null
              : () {
                  _skip.add(n.item.id);
                  reload();
                },
        ),
      ),
    );
  }
}

class GoSaQueueBody extends StatefulWidget {
  const GoSaQueueBody({super.key, required this.next, this.onAccept, this.onReturn, this.onSkip});

  final GoSaQueueNext? next;
  final VoidCallback? onAccept;
  final void Function(String reasonCode)? onReturn;
  final VoidCallback? onSkip;

  @override
  State<GoSaQueueBody> createState() => _GoSaQueueBodyState();
}

class _GoSaQueueBodyState extends State<GoSaQueueBody> {
  String? _reason;

  @override
  void didUpdateWidget(covariant GoSaQueueBody old) {
    super.didUpdateWidget(old);
    if (old.next?.item.id != widget.next?.item.id) _reason = null;
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.next;
    if (n == null) return ListView(padding: _pad, children: [AppEmpty(icon: Icons.task_alt_rounded, title: gs('sa_queue_done'), message: gs('sa_queue_done_body'))]);
    return ListView(padding: _pad, children: [
      Text('${gs('sa_queue_left')} ${n.left}', style: AppType.meta(context)),
      _gap,
      _card(context, [
        Text(n.file.name, style: AppType.section(context)),
        Text(n.file.nidMasked.replaceAll(RegExp(r'^\*+'), '…'), style: AppType.meta(context)),
        _gap,
        Text(n.item.name.isEmpty ? n.item.key : n.item.name, style: AppType.bodyStrong(context)),
        if (n.item.fileUrl != null) ...[
          const SizedBox(height: AppSpace.xs),
          SelectableText(n.item.fileUrl!, style: AppType.meta(context).copyWith(color: context.colors.primary)),
        ],
      ]),
      GoSection(
        title: gs('sa_return_reason'),
        child: _chips([
          for (final r in n.reasons) AppChip(label: r.label, selected: _reason == r.key, onTap: () => setState(() => _reason = _reason == r.key ? null : r.key)),
        ]),
      ),
      AppButtonRow(
        primary: _reason == null
            ? AppButton(label: gs('sa_accept'), icon: Icons.check_rounded, onPressed: widget.onAccept)
            : AppButton(label: gs('sa_return'), variant: AppButtonVariant.danger, icon: Icons.undo_rounded, onPressed: widget.onReturn == null ? null : () => widget.onReturn!(_reason!)),
        secondary: [AppButton(label: gs('sa_skip'), variant: AppButtonVariant.ghost, onPressed: widget.onSkip)],
      ),
    ]);
  }
}

// ═════ the desk (STU-AC5) ═════

class GoSaDeskPage extends StatefulWidget {
  const GoSaDeskPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaDeskPage> createState() => _GoSaDeskPageState();
}

class _GoSaDeskPageState extends State<GoSaDeskPage> {
  final _lookup = TextEditingController();
  GoSaFile? _file;
  bool _identity = false;
  bool _declaration = false;
  final _originals = <int>{};
  Map<String, dynamic>? _receipt;

  GoSaApi get _api => GoSaApi(widget.orgId);

  @override
  void dispose() {
    _lookup.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final v = _lookup.text.trim();
    if (v.isEmpty) return;
    try {
      final digits = RegExp(r'^\d{14}$').hasMatch(v);
      final f = await _api.deskLookup(ticket: digits ? null : v, nid: digits ? v : null);
      if (!mounted) return;
      setState(() {
        _file = f;
        _identity = f.readiness.flags['identity_sighted'] == true;
        _declaration = f.readiness.flags['declaration_signed'] == true;
        _originals
          ..clear()
          ..addAll(f.pocket.map((i) => i.id));
        _receipt = null;
      });
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    try {
      final r = await _api.desk(f.id, identitySighted: _identity, declarationSigned: _declaration, originals: _originals.toList());
      final nf = await _api.file(f.id);
      if (!mounted) return;
      setState(() {
        _receipt = r;
        _file = nf;
      });
      showAppNotice(gs('saved'));
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _file;
    return OrgPushedPage(
      title: gs('sa_desk'),
      child: GoSaDeskBody(
        lookup: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppField(controller: _lookup, label: gs('sa_desk_lookup'), onSubmitted: (_) => _find()),
          _gap,
          AppButton(label: gs('sa_find'), icon: Icons.search_rounded, variant: AppButtonVariant.secondary, onPressed: _find),
        ]),
        file: f,
        identity: _identity,
        declaration: _declaration,
        originals: _originals,
        receiptNo: _receipt == null ? null : '${(_receipt!['receipt'] is Map ? (_receipt!['receipt'] as Map)['no'] : '') ?? ''}',
        onIdentity: (v) => setState(() => _identity = v),
        onDeclaration: (v) => setState(() => _declaration = v),
        onOriginal: (id, v) => setState(() => v ? _originals.add(id) : _originals.remove(id)),
        onSave: _save,
      ),
    );
  }
}

class GoSaDeskBody extends StatelessWidget {
  const GoSaDeskBody({
    super.key,
    this.lookup,
    required this.file,
    this.identity = false,
    this.declaration = false,
    this.originals = const {},
    this.receiptNo,
    this.onIdentity,
    this.onDeclaration,
    this.onOriginal,
    this.onSave,
  });

  final Widget? lookup;
  final GoSaFile? file;
  final bool identity;
  final bool declaration;
  final Set<int> originals;
  final String? receiptNo;
  final ValueChanged<bool>? onIdentity;
  final ValueChanged<bool>? onDeclaration;
  final void Function(int itemId, bool on)? onOriginal;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final f = file;
    if (f == null) return ListView(padding: _pad, children: [?lookup]);
    final orig = f.items.where((i) => i.original != 'not_required' && i.original != 'released').toList();
    return ListView(padding: _pad, children: [
      if (lookup != null) ...[lookup!, const SizedBox(height: AppSpace.md)],
      _chips([
        Text(f.name, style: AppType.section(context)),
        GovStatusChip(label: f.statusAr.isEmpty ? f.status : f.statusAr, category: goSaChip(f.status)),
      ]),
      _gap,
      GoSaReadinessStrip(readiness: f.readiness),
      const SizedBox(height: AppSpace.md),
      AppSwitchTile(title: gs('sa_identity'), value: identity, onChanged: onIdentity),
      AppSwitchTile(title: gs('sa_declaration'), value: declaration, onChanged: onDeclaration),
      if (orig.isNotEmpty)
        GoSection(
          title: gs('sa_originals_received'),
          child: Column(children: [
            for (final it in orig)
              AppSwitchTile(title: it.name, value: originals.contains(it.id), onChanged: onOriginal == null ? null : (v) => onOriginal!(it.id, v)),
          ]),
        ),
      AppButton(label: gs('sa_desk_save'), onPressed: onSave),
      if (receiptNo != null && receiptNo!.isNotEmpty) ...[
        _gap,
        AppStatusBadge(label: '${gs('sa_receipt')} $receiptNo', tone: AppTone.success, icon: Icons.receipt_long_rounded),
      ],
    ]);
  }
}

// ═════ status decisions + rollover (STU-AC6 – AC8, R11, R24) ═════

class GoSaStatusPage extends StatefulWidget {
  const GoSaStatusPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaStatusPage> createState() => _GoSaStatusPageState();
}

class _GoSaStatusPageState extends State<GoSaStatusPage> {
  final _key = GlobalKey<GoLoaderState<List<GoSaDecision>>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _propose() async {
    final p = await pickGovPerson(context, widget.orgId, title: gs('sa_pick_student'), roles: const ['student']);
    if (p == null || !mounted) return;
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _DecisionSheet(name: p.name));
    if (body == null) return;
    if ((await orgCall(() => _api.proposeDecision({...body, 'user_id': p.id}), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  Future<void> _record(GoSaDecision d) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => const _RecordSheet());
    if (body == null) return;
    if ((await orgCall(() => _api.recordDecision(d.id, body), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  Future<void> _rollover() async {
    final y = await askText(context, title: gs('sa_rollover'), hint: gs('sa_from_year'));
    if (y == null || y.isEmpty || !mounted) return;
    try {
      final run = await _api.proposeRollover(y);
      if (!mounted) return;
      await goPush(context, GoSaRolloverPage(orgId: widget.orgId, run: run));
      await _key.currentState?.reload();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_status'),
      child: GoLoader<List<GoSaDecision>>(
        key: _key,
        load: () => _api.decisions(),
        builder: (context, ds, _) => GoSaDecisionsBody(decisions: ds, onPropose: _propose, onRecord: _record, onRollover: _rollover),
      ),
    );
  }
}

class GoSaDecisionsBody extends StatelessWidget {
  const GoSaDecisionsBody({super.key, required this.decisions, this.onPropose, this.onRecord, this.onRollover});

  final List<GoSaDecision> decisions;
  final VoidCallback? onPropose;
  final void Function(GoSaDecision d)? onRecord;
  final VoidCallback? onRollover;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      _chips([
        if (onPropose != null) AppButton(label: gs('sa_new_decision'), icon: Icons.add_rounded, onPressed: onPropose),
        if (onRollover != null) AppButton(label: gs('sa_rollover'), icon: Icons.upgrade_rounded, variant: AppButtonVariant.secondary, onPressed: onRollover),
      ]),
      const SizedBox(height: AppSpace.md),
      if (decisions.isEmpty) GoQuiet(gs('sa_decisions_empty')),
      for (final d in decisions)
        _card(context, [
          _chips([
            Text(d.name, style: AppType.bodyStrong(context)),
            AppStatusBadge(label: d.targetAr.isEmpty ? d.target : d.targetAr, tone: AppTone.brand, dense: true),
            GovStatusChip(label: gs('sa_dec_${d.status}'), category: goSaChip(d.status)),
            if (d.needsUc) AppStatusBadge(label: gs('sa_needs_uc'), tone: AppTone.warning, dense: true),
          ]),
          if (d.decisionNo != null) Text('${gs('sa_decision_no')} ${d.decisionNo}', style: AppType.meta(context)),
          if (d.open && onRecord != null) ...[
            _gap,
            AppButton(label: gs('sa_record_decision'), variant: AppButtonVariant.secondary, onPressed: () => onRecord!(d)),
          ],
        ]),
    ]);
  }
}

const _decisionTargets = ['re_enrollment', 'suspended', 'external', 'withdrawn', 'dismissed_academic', 'cancelled', 'deceased', 'graduated'];

class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({required this.name});

  final String name;

  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  String? _target;
  final _reason = TextEditingController();
  final _years = TextEditingController(text: '1');

  @override
  void dispose() {
    _reason.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: gs('sa_new_decision'), subtitle: widget.name, children: [
      AppDropdown<String>(
        value: _target,
        decoration: InputDecoration(labelText: gs('sa_target')),
        items: [for (final t in _decisionTargets) DropdownMenuItem(value: t, child: Text(gs('sa_t_$t')))],
        onChanged: (v) => setState(() => _target = v),
      ),
      if (_target == 'suspended') ...[_gap, AppField(controller: _years, label: gs('sa_years'), keyboard: TextInputType.number)],
      _gap,
      AppField(controller: _reason, label: gs('sa_reason'), maxLines: 2),
      const SizedBox(height: AppSpace.md),
      AppButtonRow(
        primary: AppButton(
          label: gs('sa_save'),
          onPressed: _target == null
              ? null
              : () => Navigator.of(context).pop(<String, dynamic>{
                    'target': _target,
                    'reason': _reason.text.trim(),
                    if (_target == 'suspended') 'years': int.tryParse(_years.text.trim()) ?? 1,
                  }),
        ),
        secondary: [AppButton(label: gs('sa_cancel'), variant: AppButtonVariant.ghost, onPressed: () => Navigator.of(context).pop())],
      ),
    ]);
  }
}

class _RecordSheet extends StatefulWidget {
  const _RecordSheet();

  @override
  State<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<_RecordSheet> {
  String _authority = 'faculty_council';
  final _no = TextEditingController();
  DateTime _on = DateTime.now();
  bool _approve = true;

  @override
  void dispose() {
    _no.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: gs('sa_record_decision'), children: [
      AppDropdown<String>(
        value: _authority,
        decoration: InputDecoration(labelText: gs('sa_authority')),
        items: [for (final a in const ['faculty_council', 'university_council']) DropdownMenuItem(value: a, child: Text(gs('sa_auth_$a')))],
        onChanged: (v) => setState(() => _authority = v ?? _authority),
      ),
      _gap,
      AppField(controller: _no, label: gs('sa_decision_no'), onChanged: (_) => setState(() {})),
      _gap,
      AppButton(
        label: '${gs('sa_decision_date')} ${goDate(_iso(_on))}',
        variant: AppButtonVariant.secondary,
        icon: Icons.event_rounded,
        onPressed: () async {
          final now = DateTime.now();
          final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 3), lastDate: now, initialDate: _on);
          if (d != null) setState(() => _on = d);
        },
      ),
      AppSwitchTile(title: gs('sa_approved'), value: _approve, onChanged: (v) => setState(() => _approve = v)),
      const SizedBox(height: AppSpace.md),
      AppButtonRow(
        primary: AppButton(
          label: gs('sa_save'),
          onPressed: _no.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(<String, dynamic>{
                    'authority': _authority,
                    'decision_no': _no.text.trim(),
                    'decision_date': _iso(_on),
                    'approve': _approve,
                  }),
        ),
        secondary: [AppButton(label: gs('sa_cancel'), variant: AppButtonVariant.ghost, onPressed: () => Navigator.of(context).pop())],
      ),
    ]);
  }
}

class GoSaRolloverPage extends StatelessWidget {
  const GoSaRolloverPage({super.key, required this.orgId, required this.run});

  final int orgId;
  final GoSaRollover run;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_rollover'),
      child: GoSaRolloverBody(
        run: run,
        onConfirm: run.status != 'proposed'
            ? null
            : () async {
                if (!await confirm(context, message: gs('sa_rollover_confirm'))) return;
                final r = await orgCall(() => GoSaApi(orgId).confirmRollover(run.id), ok: gs('saved'));
                if (r.ok && context.mounted) Navigator.of(context).pop();
              },
      ),
    );
  }
}

class GoSaRolloverBody extends StatelessWidget {
  const GoSaRolloverBody({super.key, required this.run, this.onConfirm});

  final GoSaRollover run;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      Text('${run.fromYear} ← ${run.toYear}', style: AppType.section(context)),
      _gap,
      _chips([for (final e in run.groups.entries) AppStatusBadge(label: '${gs('sa_out_${e.key}')} ${e.value}', tone: AppTone.info, dense: true)]),
      if (run.exceptions.isNotEmpty)
        GoSection(
          title: gs('sa_exceptions'),
          child: Column(children: [
            for (final p in run.exceptions)
              _card(context, [
                Text(p.name, style: AppType.bodyStrong(context)),
                Text(p.exception ?? '', style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
              ]),
          ]),
        ),
      const SizedBox(height: AppSpace.md),
      if (onConfirm != null) AppButton(label: gs('sa_rollover_apply'), onPressed: onConfirm),
    ]);
  }
}

// ═════ the military radar (STU-AC10, R25) ═════

class GoSaMilitaryPage extends StatelessWidget {
  const GoSaMilitaryPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_military'),
      child: GoLoader<List<GoSaRadarRow>>(load: () => GoSaApi(orgId).radar(), builder: (context, rows, _) => GoSaRadarBody(rows: rows)),
    );
  }
}

class GoSaRadarBody extends StatelessWidget {
  const GoSaRadarBody({super.key, required this.rows});

  final List<GoSaRadarRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return ListView(padding: _pad, children: [GoQuiet(gs('sa_radar_empty'), icon: Icons.shield_outlined)]);
    return ListView(padding: _pad, children: [
      for (final r in rows)
        _card(context, [
          _chips([
            Text(r.name, style: AppType.bodyStrong(context)),
            if (r.band != null) GovStatusChip(label: '${gs('sa_within')} ${r.band} ${gs('sa_months')}', category: r.category),
            if (r.extended) AppStatusBadge(label: gs('sa_extended'), tone: AppTone.info, dense: true),
          ]),
          if (r.nextOn != null) Text('${r.nextLabel} · ${goDate(r.nextOn)}', style: AppType.body(context)),
          if (r.deferralUntil != null) Text('${gs('sa_deferral_until')} ${goDate(r.deferralUntil)}', style: AppType.meta(context)),
        ]),
    ]);
  }
}

// ═════ transfers + tasks (STU-AC11, R17, R18) ═════

class GoSaTransfersPage extends StatefulWidget {
  const GoSaTransfersPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaTransfersPage> createState() => _GoSaTransfersPageState();
}

class _GoSaTransfersPageState extends State<GoSaTransfersPage> {
  final _key = GlobalKey<GoLoaderState<(List<GoSaTransfer>, List<GoSaTask>)>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _decide(GoSaTransfer t) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => const _RecordSheet());
    if (body == null) return;
    final r = await orgCall(
      () => _api.decideTransfer(t.id, approve: body['approve'] == true, decisionNo: '${body['decision_no']}', decisionDate: '${body['decision_date']}'),
      ok: gs('saved'),
    );
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _done(GoSaTask t) async {
    if ((await orgCall(() => _api.doneTask(t.id), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_transfers'),
      child: GoLoader<(List<GoSaTransfer>, List<GoSaTask>)>(
        key: _key,
        load: () async => (await _api.transfers(), await _api.tasks()),
        builder: (context, d, _) => GoSaTransfersBody(transfers: d.$1, tasks: d.$2, onDecide: _decide, onDone: _done),
      ),
    );
  }
}

class GoSaTransfersBody extends StatelessWidget {
  const GoSaTransfersBody({super.key, required this.transfers, required this.tasks, this.onDecide, this.onDone});

  final List<GoSaTransfer> transfers;
  final List<GoSaTask> tasks;
  final void Function(GoSaTransfer t)? onDecide;
  final void Function(GoSaTask t)? onDone;

  @override
  Widget build(BuildContext context) {
    final open = tasks.where((t) => !t.done).toList();
    return ListView(padding: _pad, children: [
      GoSection(
        title: gs('sa_tasks'),
        child: open.isEmpty
            ? GoQuiet(gs('sa_tasks_empty'))
            : Column(children: [
                for (final t in open)
                  _card(context, [
                    _chips([
                      Text(t.title, style: AppType.bodyStrong(context)),
                      if (t.overdue) AppStatusBadge(label: gs('sa_overdue'), tone: AppTone.danger, dense: true),
                    ]),
                    Text('${gs('sa_due')} ${goDate(t.dueOn)}', style: AppType.meta(context)),
                    if (onDone != null) ...[_gap, AppButton(label: gs('sa_task_done'), variant: AppButtonVariant.secondary, onPressed: () => onDone!(t))],
                  ]),
              ]),
      ),
      GoSection(
        title: gs('sa_transfers'),
        child: transfers.isEmpty
            ? GoQuiet(gs('sa_transfers_empty'))
            : Column(children: [
                for (final t in transfers)
                  _card(context, [
                    _chips([
                      Text(t.name, style: AppType.bodyStrong(context)),
                      AppStatusBadge(label: gs('sa_dir_${t.direction}'), dense: true),
                      GovStatusChip(label: gs('sa_tr_${t.status}'), category: goSaChip(t.status)),
                    ]),
                    if (t.counterpart != null) Text(t.counterpart!, style: AppType.meta(context)),
                    if (t.status == 'requested' && onDecide != null) ...[_gap, AppButton(label: gs('sa_record_decision'), variant: AppButtonVariant.secondary, onPressed: () => onDecide!(t))],
                  ]),
              ]),
      ),
    ]);
  }
}

// ═════ discipline (STU-AC12, D-2567) ═════

class GoSaDisciplinePage extends StatefulWidget {
  const GoSaDisciplinePage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaDisciplinePage> createState() => _GoSaDisciplinePageState();
}

class _GoSaDisciplinePageState extends State<GoSaDisciplinePage> {
  final _key = GlobalKey<GoLoaderState<GoSaDiscipline>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _report() async {
    final p = await pickGovPerson(context, widget.orgId, title: gs('sa_pick_student'), roles: const ['student']);
    if (p == null || !mounted) return;
    final v = await askText(context, title: gs('sa_violation'), multiline: true);
    if (v == null || v.isEmpty) return;
    if ((await orgCall(() => _api.reportCase({'user_id': p.id, 'violation': v}), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  Future<void> _act(GoSaCase c, String action) async {
    var body = <String, dynamic>{};
    if (action == 'decide') {
      final no = await askText(context, title: gs('sa_penalty_no'), hint: '1 – 13');
      if (no == null || no.isEmpty || !mounted) return;
      body = {'penalty_no': int.tryParse(no) ?? 0, 'authority': 'dean'};
    }
    if ((await orgCall(() => _api.caseAction(c.id, action, body), ok: gs('saved'))).ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_tile_discipline'),
      child: GoLoader<GoSaDiscipline>(
        key: _key,
        load: () => _api.discipline(),
        builder: (context, d, _) => GoSaDisciplineBody(data: d, onReport: _report, onAction: _act),
      ),
    );
  }
}

class GoSaDisciplineBody extends StatelessWidget {
  const GoSaDisciplineBody({super.key, required this.data, this.onReport, this.onAction});

  final GoSaDiscipline data;
  final VoidCallback? onReport;
  final void Function(GoSaCase c, String action)? onAction;

  @override
  Widget build(BuildContext context) {
    final cases = data.cases;
    return ListView(padding: _pad, children: [
      if (onReport != null) ...[AppButton(label: gs('sa_report_case'), icon: Icons.add_rounded, onPressed: onReport), const SizedBox(height: AppSpace.md)],
      if (data.vault || cases == null) ...[
        AppCard(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            Icon(Icons.lock_rounded, color: context.colors.textMedium),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(gs('sa_vault_body'), style: AppType.body(context))),
          ]),
        ),
        _gap,
        _chips([for (final e in data.counts.entries) AppStatusBadge(label: '${gs('sa_case_${e.key}')} ${e.value}', dense: true)]),
      ] else if (cases.isEmpty)
        GoQuiet(gs('sa_cases_empty'))
      else
        for (final c in cases)
          _card(context, [
            _chips([
              Text(c.name, style: AppType.bodyStrong(context)),
              GovStatusChip(label: gs('sa_case_${c.status}'), category: c.status == 'final' ? GovChipCategory.positive : GovChipCategory.withUnit),
            ]),
            Text(c.violation, style: AppType.body(context)),
            if (c.penalty != null) Text('${gs('sa_penalty')} ${c.penalty}', style: AppType.meta(context)),
            for (final w in c.windows.entries) Text('${gs('sa_w_${w.key}')} ${goDate(w.value)}', style: AppType.meta(context)),
            if (c.nextAction != null && onAction != null) ...[
              _gap,
              _chips([
                AppButton(label: gs('sa_act_${c.nextAction}'), variant: AppButtonVariant.secondary, onPressed: () => onAction!(c, c.nextAction!)),
                if (c.status == 'reported') AppButton(label: gs('sa_act_shelve'), variant: AppButtonVariant.ghost, onPressed: () => onAction!(c, 'shelve')),
              ]),
            ],
          ]),
    ]);
  }
}

// ═════ the student: journey (STU-AC2, AC3, R6, R8) ═════

/// The «رحلة القبول» card on the gov-org home: draws nothing when the person has no admission file.
class GoSaJourneyCard extends StatelessWidget {
  const GoSaJourneyCard({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GoSaMe?>(
      future: GoSaApi(orgId).me().then<GoSaMe?>((m) => m).catchError((Object _) => null),
      builder: (context, s) {
        final m = s.data;
        if (m == null || m.file == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppActionCard(
            icon: Icons.how_to_reg_rounded,
            title: gs('sa_journey'),
            subtitle: m.journey?.nextLabel ?? m.file!.statusAr,
            onTap: () => goPush(context, GoSaJourneyPage(orgId: orgId)),
          ),
        );
      },
    );
  }
}

class GoSaJourneyPage extends StatefulWidget {
  const GoSaJourneyPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSaJourneyPage> createState() => _GoSaJourneyPageState();
}

class _GoSaJourneyPageState extends State<GoSaJourneyPage> {
  final _key = GlobalKey<GoLoaderState<GoSaMe>>();

  GoSaApi get _api => GoSaApi(widget.orgId);

  Future<void> _reload() async => _key.currentState?.reload();

  Future<void> _step(GoSaMe me, String step) async {
    final fields = me.file!.fieldsOfStep(step);
    final data = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _DataStepSheet(title: me.steps.firstWhere((s) => s.key == step, orElse: () => (key: step, label: step)).label, fields: fields));
    if (data == null) return;
    if ((await orgCall(() => _api.saveMyData(data), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _upload(GoSaItem it) async {
    final url = await askText(context, title: it.name, hint: gs('sa_link_hint'));
    if (url == null || url.isEmpty) return;
    if ((await orgCall(() => _api.uploadMine(it.key, url), ok: gs('saved'))).ok) await _reload();
  }

  Future<void> _book() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 60)), initialDate: now.add(const Duration(days: 1)));
    if (d == null) return;
    try {
      final r = await _api.book(_iso(d));
      showAppNotice('${gs('sa_ticket')} ${r['ticket'] ?? ''} · ${goDate('${r['on'] ?? ''}')}');
      await _reload();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_journey'),
      child: GoLoader<GoSaMe>(
        key: _key,
        load: () => _api.me(),
        builder: (context, me, _) => GoSaJourneyBody(me: me, onStep: (s) => _step(me, s), onUpload: _upload, onBook: _book),
      ),
    );
  }
}

class GoSaJourneyBody extends StatelessWidget {
  const GoSaJourneyBody({super.key, required this.me, this.onStep, this.onUpload, this.onBook});

  final GoSaMe me;
  final void Function(String step)? onStep;
  final void Function(GoSaItem item)? onUpload;
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    final f = me.file;
    final j = me.journey;
    final c = context.colors;
    if (f == null) return ListView(padding: _pad, children: [AppEmpty(icon: Icons.how_to_reg_rounded, title: gs('sa_no_file'), message: gs('sa_no_file_body'))]);
    return ListView(padding: _pad, children: [
      for (final h in me.holds) ...[
        AppStatusBadge(label: h, tone: AppTone.danger, icon: Icons.block_rounded),
        _gap,
      ],
      if (j != null) ...[
        AppCard(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final s in j.stations)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(children: [
                  Icon(
                    s.state == 'done' ? Icons.check_circle_rounded : (s.state == 'current' ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
                    size: AppIconSize.md,
                    color: s.state == 'todo' ? c.textMedium : c.primary,
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(s.label, style: s.state == 'current' ? AppType.bodyStrong(context) : AppType.body(context))),
                ]),
              ),
            const SizedBox(height: AppSpace.xs),
            _chips([
              for (final s in j.side) AppStatusBadge(label: s.label, tone: s.done ? AppTone.success : AppTone.neutral, icon: s.done ? Icons.check_rounded : null, dense: true),
            ]),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        if (j.nextLabel != null)
          AppActionCard(
            icon: Icons.arrow_forward_rounded,
            title: gs('sa_next_step'),
            subtitle: j.nextLabel,
            onTap: switch (j.nextKey) {
              'data' => onStep == null || me.steps.isEmpty ? null : () => onStep!(me.steps.first.key),
              'desk' => onBook,
              _ => null,
            },
          ),
      ],
      const SizedBox(height: AppSpace.md),
      if (!f.frozen)
        GoSection(
          title: gs('sa_my_data'),
          child: Column(children: [
            for (final s in me.steps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppActionCard(
                  icon: f.fieldsOfStep(s.key).where((x) => x.required).every((x) => (x.value ?? '').isNotEmpty) ? Icons.check_circle_rounded : Icons.edit_note_rounded,
                  title: s.label,
                  onTap: onStep == null ? null : () => onStep!(s.key),
                ),
              ),
          ]),
        ),
      GoSection(
        title: gs('sa_folder'),
        child: Column(children: [
          for (final it in f.items.where((i) => i.byStudent || i.original != 'not_required'))
            GoSaItemCard(item: it, onUpload: it.canUpload && onUpload != null ? () => onUpload!(it) : null),
        ]),
      ),
      if (f.status == 'ready_for_desk' && onBook != null) AppButton(label: gs('sa_book'), icon: Icons.event_available_rounded, onPressed: onBook),
    ]);
  }
}

class _DataStepSheet extends StatefulWidget {
  const _DataStepSheet({required this.title, required this.fields});

  final String title;
  final List<GoSaField> fields;

  @override
  State<_DataStepSheet> createState() => _DataStepSheetState();
}

class _DataStepSheetState extends State<_DataStepSheet> {
  late final Map<String, TextEditingController> _c = {for (final f in widget.fields) f.key: TextEditingController(text: f.value ?? '')};

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: widget.title, children: [
      for (final f in widget.fields) ...[
        AppField(
          controller: _c[f.key]!,
          label: f.required ? '${f.label} *' : f.label,
          keyboard: f.key.contains('mobile') ? TextInputType.phone : (f.key == 'email' ? TextInputType.emailAddress : null),
        ),
        _gap,
      ],
      const SizedBox(height: AppSpace.sm),
      AppButtonRow(
        primary: AppButton(label: gs('sa_save'), onPressed: () => Navigator.of(context).pop(<String, dynamic>{for (final e in _c.entries) e.key: e.value.text.trim()})),
        secondary: [AppButton(label: gs('sa_cancel'), variant: AppButtonVariant.ghost, onPressed: () => Navigator.of(context).pop())],
      ),
    ]);
  }
}

// ═════ activation (STU-AC2, STU-R1) ═════

class GoSaActivatePage extends StatelessWidget {
  const GoSaActivatePage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('sa_activate'),
      child: GoSaActivateBody(
        onSendCode: (nid, seat, total, mobile) async {
          final r = await orgCall(() => GoSaApi(orgId).activationCode(nationalId: nid, seatNo: seat, total: total, mobile: mobile));
          return r.ok ? r.map : null;
        },
        onSubmit: (nid, seat, total, mobile, otp) async {
          final r = await orgCall(() => GoSaApi(orgId).activate(nationalId: nid, seatNo: seat, total: total, mobile: mobile, otp: otp), ok: gs('sa_activated'));
          if (r.ok && context.mounted) Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GoSaJourneyPage(orgId: orgId)));
        },
      ),
    );
  }
}

/// The nomination details, then the one-time code (Q-28): one primary action at a time.
class GoSaActivateBody extends StatefulWidget {
  const GoSaActivateBody({super.key, this.onSendCode, this.onSubmit});

  /// Returns the server's `{channel, target}`, or null when the code was not sent.
  final Future<Map<String, dynamic>?> Function(String nid, String seat, String total, String mobile)? onSendCode;
  final Future<void> Function(String nid, String seat, String total, String mobile, String otp)? onSubmit;

  @override
  State<GoSaActivateBody> createState() => _GoSaActivateBodyState();
}

class _GoSaActivateBodyState extends State<GoSaActivateBody> {
  final _nid = TextEditingController();
  final _seat = TextEditingController();
  final _total = TextEditingController();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  Map<String, dynamic>? _sent;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_nid, _seat, _total, _mobile, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ok => _nid.text.trim().length >= 6 && _seat.text.trim().isNotEmpty && _total.text.trim().isNotEmpty && _mobile.text.trim().isNotEmpty;

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
        final r = await widget.onSendCode!(_nid.text.trim(), _seat.text.trim(), _total.text.trim(), _mobile.text.trim());
        if (r != null && mounted) setState(() => _sent = r);
      });

  @override
  Widget build(BuildContext context) {
    void touch(String _) => setState(() {});
    // a changed detail belongs to another request: the code is asked again
    void edit(String _) => setState(() => _sent = null);
    final sent = _sent;
    return ListView(padding: _pad, children: [
      Text(gs('sa_activate_body'), style: AppType.body(context)),
      const SizedBox(height: AppSpace.md),
      AppField(controller: _nid, label: gs('sa_f_national_id'), keyboard: TextInputType.number, onChanged: edit),
      _gap,
      AppField(controller: _seat, label: gs('sa_f_seat_no'), onChanged: edit),
      _gap,
      AppField(controller: _total, label: gs('sa_f_total'), keyboard: const TextInputType.numberWithOptions(decimal: true), onChanged: edit),
      _gap,
      AppField(controller: _mobile, label: gs('sa_mobile'), keyboard: TextInputType.phone, onChanged: edit),
      if (sent != null) ...[
        _gap,
        Text(gs(sent['channel'] == 'email' ? 'sa_otp_sent_email' : 'sa_otp_sent').replaceAll('{to}', '${sent['target'] ?? ''}'), style: AppType.meta(context)),
        _gap,
        AppField(controller: _otp, label: gs('sa_otp'), keyboard: TextInputType.number, onChanged: touch),
      ],
      const SizedBox(height: AppSpace.md),
      if (sent == null)
        AppButton(label: gs('sa_otp_send'), busy: _busy, onPressed: !_ok || _busy || widget.onSendCode == null ? null : _send)
      else ...[
        AppButton(
          label: gs('sa_activate'),
          busy: _busy,
          onPressed: _otp.text.trim().isEmpty || _busy || widget.onSubmit == null
              ? null
              : () => _run(() => widget.onSubmit!(_nid.text.trim(), _seat.text.trim(), _total.text.trim(), _mobile.text.trim(), _otp.text.trim())),
        ),
        AppButton(label: gs('sa_otp_again'), variant: AppButtonVariant.ghost, onPressed: _busy || widget.onSendCode == null ? null : _send),
      ],
    ]);
  }
}
