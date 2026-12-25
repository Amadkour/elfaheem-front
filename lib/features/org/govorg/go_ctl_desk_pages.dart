// lib/features/org/govorg/go_ctl_desk_pages.dart — gov-org Phase 7 desk screens (B6; D-2600 – D-2609): the duties
// grid editor, the presence roster editor, envelopes and custody, grievances (re-tally), the exam committees, the
// paper desk and the exam day. Phones get cards and chips, never a wide table; every body takes plain values and
// the pages own the state. The server decides who may do what and checks every rule (a disabled duty answers 422).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, t;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall, orgParseUtc;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_ctl_api.dart';
import 'go_ctl_desk_models.dart';
import 'go_ctl_models.dart';
import 'go_models.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

/// A translated label with the raw key as the fallback.
String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

String _day(String iso) => DateTime.tryParse(iso) == null ? iso : AppTime.wall(DateTime.parse(iso));

/// Picks one value from a short list in a sheet (a member, a course, a shift).
Future<T?> _pick<T>(BuildContext context, String title, List<(String, T)> items) => showAppSheet<T>(
      context,
      (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: AppType.section(ctx)),
          _gap,
          for (final i in items) ListTile(title: Text(i.$1), onTap: () => Navigator.of(ctx).pop(i.$2)),
        ]),
      ),
    );

/// Picks several values from a short list (checkboxes in a sheet); null when dismissed.
Future<Set<T>?> _pickMany<T>(BuildContext context, String title, List<(String, T)> items, Set<T> current) => showAppSheet<Set<T>>(
      context,
      (ctx) => _ManyPicker<T>(title: title, items: items, current: current),
    );

class _ManyPicker<T> extends StatefulWidget {
  const _ManyPicker({required this.title, required this.items, required this.current});

  final String title;
  final List<(String, T)> items;
  final Set<T> current;

  @override
  State<_ManyPicker<T>> createState() => _ManyPickerState<T>();
}

class _ManyPickerState<T> extends State<_ManyPicker<T>> {
  late final Set<T> _sel = {...widget.current};

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: AppType.section(context)),
          _gap,
          if (widget.items.isEmpty) Text(gs('ex_pp_no_staff'), style: AppType.body(context)),
          for (final i in widget.items)
            CheckboxListTile(
              value: _sel.contains(i.$2),
              title: Text(i.$1),
              onChanged: (v) => setState(() => v == true ? _sel.add(i.$2) : _sel.remove(i.$2)),
            ),
          _gap,
          AppButton(label: gs('ex_pp_done'), onPressed: () => Navigator.of(context).pop(_sel)),
        ]),
      );
}

/// The specification table editor: one card per question with its outcome, topic and weight.
class GoBlueprintEditor extends StatefulWidget {
  const GoBlueprintEditor({super.key, required this.rows});

  final List<Map<String, dynamic>> rows;

  @override
  State<GoBlueprintEditor> createState() => _GoBlueprintEditorState();
}

class _BpRow {
  _BpRow(Map<String, dynamic> m)
      : question = TextEditingController(text: '${m['question'] ?? ''}'),
        outcome = TextEditingController(text: '${m['outcome'] ?? ''}'),
        topic = TextEditingController(text: '${m['topic'] ?? ''}'),
        weight = TextEditingController(text: m['weight'] == null ? '' : '${m['weight']}');

  final TextEditingController question;
  final TextEditingController outcome;
  final TextEditingController topic;
  final TextEditingController weight;

  void dispose() {
    question.dispose();
    outcome.dispose();
    topic.dispose();
    weight.dispose();
  }

  Map<String, dynamic> toJson() => {'question': question.text.trim(), 'outcome': outcome.text.trim(), 'topic': topic.text.trim(), 'weight': num.tryParse(weight.text.trim()) ?? 0};
}

class _GoBlueprintEditorState extends State<GoBlueprintEditor> {
  late final List<_BpRow> _rows = [for (final m in widget.rows) _BpRow(m)];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(gs('ex_pp_blueprint'), style: AppType.section(context)),
          _gap,
          for (var i = 0; i < _rows.length; i++)
            _card([
              AppField(controller: _rows[i].question, label: '${gs('ex_pp_bp_question')} ${i + 1}'),
              _gap,
              AppField(controller: _rows[i].outcome, label: gs('ex_pp_bp_outcome')),
              _gap,
              AppField(controller: _rows[i].topic, label: gs('ex_pp_bp_topic')),
              _gap,
              AppField(controller: _rows[i].weight, label: gs('ex_pp_bp_weight'), keyboard: TextInputType.number),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AppButton(label: gs('ct_pr_remove'), variant: AppButtonVariant.ghost, onPressed: () => setState(() => _rows.removeAt(i).dispose())),
              ),
            ]),
          _chips([
            AppButton(label: gs('ex_pp_bp_add'), icon: Icons.add_rounded, variant: AppButtonVariant.secondary, onPressed: () => setState(() => _rows.add(_BpRow(const {})))),
            AppButton(label: gs('ex_pp_done'), onPressed: () => Navigator.of(context).pop([for (final r in _rows) r.toJson()])),
          ]),
        ]),
      );
}

// ═════ the duties grid (CTL-R14, AC3, AC4) ═════

class GoCtlGridBody extends StatelessWidget {
  const GoCtlGridBody({super.key, required this.grid, required this.selected, this.dirty = false, this.onToggle, this.onSave, this.onApprove, this.onPush});

  final GoGrid grid;
  final Set<String> selected;
  final bool dirty;
  final void Function(GoGridSheet s, GoGridCell c, GoGridOption o)? onToggle;
  final VoidCallback? onSave;
  final VoidCallback? onApprove;
  final VoidCallback? onPush;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _chips([
          GovStatusChip(
            label: _l('ct_grid_${grid.status}', grid.status),
            category: grid.status == 'approved' || grid.status == 'pushed' ? GovChipCategory.positive : GovChipCategory.waitingApplicant,
          ),
          if (dirty) AppStatusBadge(label: gs('ct_unsaved'), tone: AppTone.warning, dense: true),
        ]),
        _gap,
        if (grid.sheets.isEmpty) AppEmpty(icon: Icons.grid_view_rounded, title: gs('ct_grid_none'), message: gs('ct_grid_none_sub')),
        for (final s in grid.sheets)
          GoSection(
            title: '${s.course} · ${_l('ct_comp_${s.component}', s.component)}',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final g in s.gaps) GoNoticeLine(message: g, tone: AppTone.warning, icon: Icons.warning_amber_rounded),
              for (final c in s.cells)
                _card([
                  Text(c.name, style: AppType.bodyStrong(context)),
                  _gap,
                  _chips([
                    for (final o in c.options)
                      if (o.enabled || selected.contains(s.key(c.userId, o.duty)))
                        AppChip(label: o.label, selected: selected.contains(s.key(c.userId, o.duty)), onTap: onToggle == null ? null : () => onToggle!(s, c, o)),
                  ]),
                  for (final o in c.options)
                    if (!o.enabled && o.reason != null && !selected.contains(s.key(c.userId, o.duty)))
                      Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Text('${o.label}: ${o.reason}', style: AppType.meta(context))),
                ]),
            ]),
          ),
        _chips([
          if (onSave != null) AppButton(label: gs('ct_grid_save'), icon: Icons.save_rounded, onPressed: dirty ? onSave : null),
          if (onApprove != null && grid.status == 'draft') AppButton(label: gs('ct_grid_approve'), icon: Icons.verified_rounded, variant: AppButtonVariant.secondary, onPressed: dirty ? null : onApprove),
          if (onPush != null && grid.status == 'approved') AppButton(label: gs('ct_grid_push'), icon: Icons.outbox_rounded, variant: AppButtonVariant.ghost, onPressed: dirty ? null : onPush),
        ]),
      ]);
}

class GoCtlGridPage extends StatefulWidget {
  const GoCtlGridPage({super.key, required this.orgId, required this.scopeId});

  final int orgId;
  final int scopeId;

  @override
  State<GoCtlGridPage> createState() => _GoCtlGridPageState();
}

class _GoCtlGridPageState extends State<GoCtlGridPage> {
  late final GoCtlApi api = GoCtlApi(widget.orgId);
  GoGrid? _grid;
  Set<String> _sel = {};

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ct_grid_title'),
        child: GoLoader<GoGrid>(
          load: () async {
            final g = await api.gridModel(widget.scopeId);
            _grid = g;
            _sel = g.held;
            return g;
          },
          builder: (context, g, reload) {
            final grid = _grid ?? g;
            return GoCtlGridBody(
              grid: grid,
              selected: _sel,
              dirty: !(_sel.length == grid.held.length && _sel.containsAll(grid.held)),
              onToggle: (s, c, o) => setState(() {
                final k = s.key(c.userId, o.duty);
                _sel = {..._sel};
                _sel.contains(k) ? _sel.remove(k) : _sel.add(k);
              }),
              onSave: () async {
                final r = await orgCall(() => api.putGrid(widget.scopeId, grid.cellsFor(_sel)), ok: gs('saved'));
                if (r.ok && r.data is GoGrid) {
                  final fresh = r.data as GoGrid;
                  setState(() {
                    _grid = fresh;
                    _sel = fresh.held;
                  });
                }
              },
              onApprove: () async {
                if ((await orgCall(() => api.gridAction(widget.scopeId, 'approve'), ok: gs('saved'))).ok) await reload();
              },
              onPush: () async {
                if ((await orgCall(() => api.gridAction(widget.scopeId, 'push'), ok: gs('saved'))).ok) await reload();
              },
            );
          },
        ),
      );
}

// ═════ the presence roster (CTL-AC5) ═════

class GoCtlPresenceBody extends StatelessWidget {
  const GoCtlPresenceBody({super.key, required this.presence, required this.planned, this.dirty = false, this.onAdd, this.onRemove, this.onSave});

  final GoPresence presence;
  final List<GoPresenceRow> planned;
  final bool dirty;
  final VoidCallback? onAdd;
  final void Function(int index)? onRemove;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final kept = [for (final r in presence.rows) if (r.status != 'planned') r];
    return ListView(padding: _pad, children: [
      for (final w in presence.warnings) GoNoticeLine(message: w, tone: AppTone.warning, icon: Icons.warning_amber_rounded),
      if (presence.warnings.isNotEmpty) _gap,
      _chips([
        if (onAdd != null) AppButton(label: gs('ct_pr_add'), icon: Icons.person_add_alt_1_rounded, variant: AppButtonVariant.secondary, onPressed: onAdd),
        if (onSave != null) AppButton(label: gs('ct_pr_save'), icon: Icons.save_rounded, onPressed: dirty ? onSave : null),
      ]),
      _gap,
      if (planned.isEmpty && kept.isEmpty) AppEmpty(icon: Icons.event_available_rounded, title: gs('ct_pr_none'), message: gs('ct_pr_none_sub')),
      for (var i = 0; i < planned.length; i++)
        _card([
          Text(planned[i].name, style: AppType.bodyStrong(context)),
          Text('${_day(planned[i].day)} · ${_l('ct_shift_${planned[i].shift}', planned[i].shift)}', style: AppType.meta(context)),
          if (onRemove != null) Align(alignment: AlignmentDirectional.centerEnd, child: AppButton(label: gs('ct_pr_remove'), variant: AppButtonVariant.ghost, onPressed: () => onRemove!(i))),
        ]),
      if (kept.isNotEmpty)
        GoSection(
          title: gs('ct_pr_attended'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final r in kept)
              _card([
                Text(r.name, style: AppType.bodyStrong(context)),
                Text('${_day(r.day)} · ${_l('ct_shift_${r.shift}', r.shift)}', style: AppType.meta(context)),
                _gap,
                _chips([GovStatusChip(label: _l('ct_pr_${r.status}', r.status), category: r.status == 'attended' ? GovChipCategory.positive : GovChipCategory.withUnit)]),
              ]),
          ]),
        ),
    ]);
  }
}

class GoCtlPresencePage extends StatefulWidget {
  const GoCtlPresencePage({super.key, required this.orgId, required this.scopeId});

  final int orgId;
  final int scopeId;

  @override
  State<GoCtlPresencePage> createState() => _GoCtlPresencePageState();
}

class _GoCtlPresencePageState extends State<GoCtlPresencePage> {
  late final GoCtlApi api = GoCtlApi(widget.orgId);
  List<GoPresenceRow>? _planned;
  bool _dirty = false;
  Map<int, String> _members = const {};

  Future<GoPresence> _load() async {
    final p = await api.presenceModel(widget.scopeId);
    try {
      _members = (await api.gridModel(widget.scopeId)).members;
    } catch (_) {}
    if (!_dirty) _planned = [for (final r in p.rows) if (r.status == 'planned') r];
    return p;
  }

  Future<void> _add() async {
    final names = {..._members, for (final r in _planned ?? const <GoPresenceRow>[]) r.userId: r.name};
    if (names.isEmpty) return;
    final uid = await _pick<int>(context, gs('ct_pr_member'), [for (final e in names.entries) (e.value, e.key)]);
    if (uid == null || !mounted) return;
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now, firstDate: now.subtract(const Duration(days: 30)), lastDate: now.add(const Duration(days: 365)));
    if (d == null || !mounted) return;
    final shift = await _pick<String>(context, gs('ct_pr_shift'), [for (final s in const ['morning', 'evening']) (gs('ct_shift_$s'), s)]);
    if (shift == null) return;
    final iso = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    setState(() {
      _planned = [...?_planned, GoPresenceRow(userId: uid, name: names[uid] ?? '', day: iso, shift: shift)];
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ct_presence'),
        child: GoLoader<GoPresence>(
          load: _load,
          builder: (context, p, reload) => GoCtlPresenceBody(
            presence: p,
            planned: _planned ?? const [],
            dirty: _dirty,
            onAdd: _add,
            onRemove: (i) => setState(() {
              _planned = [...?_planned]..removeAt(i);
              _dirty = true;
            }),
            onSave: () async {
              final r = await orgCall(() => api.putPresence(widget.scopeId, [for (final x in _planned ?? const <GoPresenceRow>[]) x.toBody()]), ok: gs('saved'));
              if (r.ok) {
                _dirty = false;
                await reload();
              }
            },
          ),
        ),
      );
}

// ═════ envelopes and custody (CTL-AC6) ═════

class GoCtlEnvelopeBody extends StatelessWidget {
  const GoCtlEnvelopeBody({super.key, required this.envelope, this.onLookup, this.onCreate, this.onAction});

  final GoEnvelope? envelope;
  final VoidCallback? onLookup;
  final VoidCallback? onCreate;
  final void Function(String action)? onAction;

  @override
  Widget build(BuildContext context) {
    final e = envelope;
    return ListView(padding: _pad, children: [
      _chips([
        if (onLookup != null) AppButton(label: gs('ct_env_lookup'), icon: Icons.search_rounded, variant: AppButtonVariant.secondary, onPressed: onLookup),
        if (onCreate != null) AppButton(label: gs('ct_env_new'), icon: Icons.add_rounded, onPressed: onCreate),
      ]),
      _gap,
      if (e == null) AppEmpty(icon: Icons.inventory_2_rounded, title: gs('ct_env_none'), message: gs('ct_env_none_sub')),
      if (e != null) ...[
        _card([
          Text(e.code, style: AppType.bodyStrong(context)),
          Text(e.course, style: AppType.body(context)),
          _gap,
          _chips([
            GovStatusChip(label: e.statusAr.isEmpty ? _l('ct_env_${e.status}', e.status) : e.statusAr, category: e.status == 'archived' || e.status == 'disposed' ? GovChipCategory.positive : GovChipCategory.withUnit),
            AppStatusBadge(label: gs('ct_env_expected').replaceAll('{n}', '${e.expected}'), dense: true),
            if (e.holder != null) AppStatusBadge(label: '${gs('ct_env_holder')}: ${e.holder}', dense: true),
            if (e.committee != null) AppStatusBadge(label: e.committee!, dense: true),
            if (e.mismatch) AppStatusBadge(label: gs('ct_env_mismatch'), tone: AppTone.danger, dense: true),
          ]),
          if (onAction != null && e.nextActions.isNotEmpty) ...[
            _gap,
            _chips([for (final a in e.nextActions) AppButton(label: _l('ct_env_do_$a', a), onPressed: () => onAction!(a))]),
          ],
        ]),
        GoSection(
          title: gs('ct_env_chain'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final x in e.chain)
              _card([
                Text(_l('ct_cu_${x.action}', x.action), style: AppType.bodyStrong(context)),
                Text([
                  if (x.from != null) x.from!,
                  if (x.to != null) '← ${x.to}',
                  if (x.given != null) gs('ct_env_given').replaceAll('{n}', '${x.given}'),
                  if (x.confirmed != null) gs('ct_env_confirmed').replaceAll('{n}', '${x.confirmed}'),
                ].join(' · '), style: AppType.meta(context)),
                if (x.note != null) Text(x.note!, style: AppType.meta(context)),
                if (orgParseUtc(x.at) != null) Text(AppTime.dateTime(orgParseUtc(x.at)!), style: AppType.meta(context)),
              ]),
          ]),
        ),
      ],
    ]);
  }
}

class GoCtlEnvelopePage extends StatefulWidget {
  const GoCtlEnvelopePage({super.key, required this.orgId, required this.scopeId});

  final int orgId;
  final int scopeId;

  @override
  State<GoCtlEnvelopePage> createState() => _GoCtlEnvelopePageState();
}

class _GoCtlEnvelopePageState extends State<GoCtlEnvelopePage> {
  late final GoCtlApi api = GoCtlApi(widget.orgId);
  GoEnvelope? _env;
  GoGrid? _grid;

  Future<GoGrid?> _ctx() async {
    try {
      return _grid ??= await api.gridModel(widget.scopeId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _lookup() async {
    final code = await askText(context, title: gs('ct_env_code'));
    if (code == null || code.trim().isEmpty) return;
    final r = await orgCall(() => api.envelopeModel(code.trim()));
    if (r.ok && r.data is GoEnvelope) setState(() => _env = r.data as GoEnvelope);
  }

  Future<void> _create() async {
    final g = await _ctx();
    if (g == null || g.courses.isEmpty || !mounted) return;
    final course = await _pick<int>(context, gs('ct_env_course'), [for (final e in g.courses.entries) (e.value, e.key)]);
    if (course == null || !mounted) return;
    final n = await askText(context, title: gs('ct_env_count'));
    final expected = int.tryParse((n ?? '').trim());
    if (expected == null) return;
    final r = await orgCall(() => api.addEnvelope(widget.scopeId, courseId: course, kind: 'booklets', expected: expected), ok: gs('saved'));
    if (r.ok && r.data is GoEnvelope) setState(() => _env = r.data as GoEnvelope);
  }

  Future<void> _act(String action) async {
    final e = _env!;
    final body = <String, dynamic>{};
    switch (action) {
      case 'give':
        final g = await _ctx();
        if (g == null || !mounted) return;
        final to = await _pick<int>(context, gs('ct_env_receiver'), [for (final m in g.members.entries) (m.value, m.key)]);
        if (to == null) return;
        body.addAll({'to_user_id': to, 'count': e.expected});
      case 'receive':
        final n = await askText(context, title: gs('ct_env_count'));
        final c = int.tryParse((n ?? '').trim());
        if (c == null || !mounted) return;
        body['count'] = c;
        if (c != e.expected) {
          final note = await askText(context, title: gs('ct_env_note'), multiline: true);
          if (note == null || note.trim().isEmpty) return;
          body['note'] = note.trim();
        }
      case 'dispose':
        final ref = await askText(context, title: gs('ct_minutes_ref'));
        if (ref == null || ref.trim().isEmpty) return;
        body['minutes_ref'] = ref.trim();
    }
    final r = await orgCall(() => api.custody(e.code, action, body), ok: gs('saved'));
    if (!r.ok || !mounted) return;
    final fresh = await orgCall(() => api.envelopeModel(e.code), quiet: true);
    if (fresh.ok && fresh.data is GoEnvelope) setState(() => _env = fresh.data as GoEnvelope);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(title: gs('ct_envelopes'), child: GoCtlEnvelopeBody(envelope: _env, onLookup: _lookup, onCreate: _create, onAction: _act));
}

// ═════ grievances: the re-tally (CTL-R22, AC14) ═════

class GoCtlGrievanceBody extends StatelessWidget {
  const GoCtlGrievanceBody({super.key, required this.sheet, this.onAssign, this.onRetally, this.onAmendments});

  final GoCtlSheet sheet;
  final void Function(GoSheetRow r)? onAssign;
  final void Function(GoSheetRow r)? onRetally;
  final VoidCallback? onAmendments;

  @override
  Widget build(BuildContext context) {
    final rows = sheet.rows ?? const <GoSheetRow>[];
    return ListView(padding: _pad, children: [
      GoNoticeLine(message: gs('ct_gr_hint')),
      _gap,
      if (onAmendments != null) Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('ct_gr_amendments'), icon: Icons.history_rounded, variant: AppButtonVariant.ghost, onPressed: onAmendments)),
      _gap,
      if (rows.isEmpty) AppEmpty(icon: Icons.rule_rounded, title: gs('ct_gr_none'), message: gs('ct_gr_none_sub')),
      for (final r in rows)
        _card([
          Text(r.label, style: AppType.bodyStrong(context)),
          if (r.value != null) Text('${r.value}', style: AppType.meta(context)),
          _gap,
          Row(children: [
            if (onAssign != null) Flexible(child: AppButton(label: gs('ct_gr_assign'), variant: AppButtonVariant.secondary, onPressed: () => onAssign!(r))),
            if (onAssign != null && onRetally != null)
              PopupMenuButton<String>(
                tooltip: t('المزيد', 'More'),
                icon: Icon(Icons.more_vert_rounded, color: context.colors.textMedium),
                onSelected: (_) => onRetally!(r),
                itemBuilder: (_) => [PopupMenuItem(value: 'enter', child: Text(gs('ct_gr_enter')))],
              )
            else if (onRetally != null)
              Flexible(child: AppButton(label: gs('ct_gr_enter'), variant: AppButtonVariant.secondary, onPressed: () => onRetally!(r))),
          ]),
        ]),
    ]);
  }
}

class GoCtlGrievancePage extends StatelessWidget {
  const GoCtlGrievancePage({super.key, required this.orgId, required this.sheetId, this.scopeId});

  final int orgId;
  final int sheetId;

  /// The scope whose members may be assigned (the grid knows them); without it the assign button is hidden.
  final int? scopeId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ct_grievances'),
      child: GoLoader<GoCtlSheet>(
        load: () => api.sheet(sheetId),
        builder: (context, sh, reload) => GoCtlGrievanceBody(
          sheet: sh,
          onAssign: scopeId == null
              ? null
              : (r) async {
                  final people = (await api.gridModel(scopeId!)).members;
                  if (!context.mounted) return;
                  final a = await _pick<int>(context, gs('ct_gr_first'), [for (final m in people.entries) (m.value, m.key)]);
                  if (a == null || !context.mounted) return;
                  final b = await _pick<int>(context, gs('ct_gr_second'), [for (final m in people.entries) if (m.key != a) (m.value, m.key)]);
                  if (b == null) return;
                  await orgCall(() => api.retallyAssign(sheetId, r.rowId, [a, b]), ok: gs('saved'));
                },
          onRetally: (r) async {
            final t = await askText(context, title: '${gs('ct_gr_enter')} · ${r.label}');
            final v = num.tryParse((t ?? '').trim());
            if (v == null) return;
            if ((await orgCall(() => api.retally(sheetId, r.rowId, v), ok: gs('saved'))).ok) await reload();
          },
          onAmendments: () async {
            final t = await askText(context, title: gs('ct_gr_user_id'));
            final id = int.tryParse((t ?? '').trim());
            if (id == null) return;
            final r = await orgCall(() => api.amendments(id));
            if (!r.ok || !context.mounted) return;
            final list = r.data as List<Map<String, dynamic>>;
            await showAppSheet<void>(
              context,
              (ctx) => SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(gs('ct_gr_amendments'), style: AppType.section(ctx)),
                  _gap,
                  if (list.isEmpty) Text(gs('ct_gr_no_amendments'), style: AppType.body(ctx)),
                  for (final a in list) _card([Text('${a['course']}', style: AppType.bodyStrong(ctx)), Text('${a['previous']} ← ${a['percent']} (${a['letter']})', style: AppType.meta(ctx))]),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ═════ committees ═════

class GoExCommitteesBody extends StatelessWidget {
  const GoExCommitteesBody({super.key, required this.committees, this.onOpen});

  final List<GoCommittee> committees;
  final void Function(GoCommittee c)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (committees.isEmpty) AppEmpty(icon: Icons.meeting_room_rounded, title: gs('ex_cm_none'), message: gs('ex_cm_none_sub')),
        for (final c in committees)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppCard(
              onTap: onOpen == null ? null : () => onOpen!(c),
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(c.name, style: AppType.bodyStrong(context)),
                _gap,
                _chips([
                  AppStatusBadge(label: gs('ex_students_n').replaceAll('{n}', '${c.students.length}'), dense: true),
                  if (c.seatFrom != null && c.seatTo != null) AppStatusBadge(label: gs('ex_cm_seats').replaceAll('{a}', '${c.seatFrom}').replaceAll('{b}', '${c.seatTo}'), dense: true),
                ]),
              ]),
            ),
          ),
      ]);
}

class GoExCommitteesPage extends StatelessWidget {
  const GoExCommitteesPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ex_cm_title'),
      child: GoLoader<List<GoCommittee>>(
        load: () => api.committees(sessionId),
        builder: (context, list, reload) => GoExCommitteesBody(
          committees: list,
          onOpen: (c) async {
            await goPush(context, GoExDayPage(orgId: orgId, committee: c));
            await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the paper desk (CTL-R2, R33) ═════

class GoExPapersBody extends StatelessWidget {
  const GoExPapersBody({super.key, required this.papers, this.onAdd, this.onScore, this.onModel, this.onBlueprint, this.onCommittee, this.onSeal, this.onStep});

  final List<GoPaper> papers;
  final VoidCallback? onAdd;
  final void Function(GoPaper p)? onScore;
  final void Function(GoPaper p)? onModel;
  final void Function(GoPaper p)? onBlueprint;
  final void Function(GoPaper p)? onCommittee;
  final void Function(GoPaper p)? onSeal;
  final void Function(GoPaper p, String step)? onStep;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[
          Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('ex_pp_add'), icon: Icons.add_rounded, onPressed: onAdd)),
          _gap,
        ],
        if (papers.isEmpty) AppEmpty(icon: Icons.description_rounded, title: gs('ex_pp_none'), message: gs('ex_pp_none_sub')),
        for (final p in papers) _paper(context, p),
      ]);

  /// One paper: the thing it waits for is the card's one button; everything else sits in its ⋮ menu.
  Widget _paper(BuildContext context, GoPaper p) {
    final actions = <({String label, VoidCallback? run})>[
      if (p.nextStep != null && onStep != null) (label: _l('ex_pp_step_${p.nextStep}', p.nextStep!), run: () => onStep!(p, p.nextStep!)),
      if (!p.sealed) ...[
        if (onCommittee != null) (label: gs('ex_pp_committee'), run: () => onCommittee!(p)),
        if (onBlueprint != null) (label: gs('ex_pp_blueprint'), run: () => onBlueprint!(p)),
        if (onScore != null) (label: gs('ex_pp_score'), run: () => onScore!(p)),
        if (onModel != null) (label: gs(p.modelAnswer ? 'ex_pp_model_off' : 'ex_pp_model_on'), run: () => onModel!(p)),
        if (onSeal != null) (label: gs('ex_pp_seal'), run: p.gaps.isEmpty ? () => onSeal!(p) : null),
      ],
    ];
    // the next step, else sealing once nothing is missing, else the first thing to fill in
    final seal = gs('ex_pp_seal');
    final main = p.nextStep != null && onStep != null
        ? actions.first
        : actions.where((x) => x.label == seal && x.run != null).firstOrNull ?? actions.firstOrNull;
    final rest = [for (final x in actions) if (x != main) x];
    return _card([
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(p.course, style: AppType.bodyStrong(context))),
        if (rest.isNotEmpty)
          PopupMenuButton<int>(
            key: ValueKey('ex_pp_menu_${p.course}'),
            tooltip: t('المزيد', 'More'),
            icon: Icon(Icons.more_vert_rounded, color: context.colors.textMedium),
            onSelected: (i) => rest[i].run?.call(),
            itemBuilder: (_) => [for (final (i, x) in rest.indexed) PopupMenuItem(value: i, enabled: x.run != null, child: Text(x.label))],
          ),
      ]),
      _gap,
      _chips([
        GovStatusChip(label: p.statusAr.isEmpty ? _l('ex_pp_${p.status}', p.status) : p.statusAr, category: p.sealed ? GovChipCategory.positive : GovChipCategory.waitingApplicant),
        if (p.score != null) AppStatusBadge(label: gs('ex_pp_score_n').replaceAll('{n}', '${p.score}'), dense: true),
        if (p.committee.isNotEmpty) AppStatusBadge(label: p.committee.join('، '), dense: true),
      ]),
      if (p.gaps.isNotEmpty) ...[
        _gap,
        for (final g in p.gaps) GoNoticeLine(message: g, tone: AppTone.warning, icon: Icons.checklist_rounded),
      ],
      if (main != null) ...[_gap, AppButton(label: main.label, onPressed: main.run)],
    ]);
  }
}

class GoExPapersPage extends StatelessWidget {
  const GoExPapersPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ex_pp_title'),
      child: GoLoader<GoPaperDesk>(
        load: () => api.papers(sessionId),
        builder: (context, desk, reload) {
          final list = desk.papers;
          Future<void> put(GoPaper p, Map<String, dynamic> body) async {
            if ((await orgCall(() => api.putPaper(sessionId, p.courseId, body), ok: gs('saved'))).ok) await reload();
          }

          return GoExPapersBody(
            papers: list,
            onAdd: () async {
              final tt = await api.timetable(sessionId);
              if (tt == null || !context.mounted) return;
              final have = {for (final p in list) p.courseId};
              final left = {for (final s in tt.slots) if (!have.contains(s.courseId)) s.courseId: s.course};
              if (left.isEmpty) return;
              final id = await _pick<int>(context, gs('ex_pp_add'), [for (final e in left.entries) (e.value, e.key)]);
              if (id != null) await put(GoPaper(courseId: id), {});
            },
            onScore: (p) async {
              final v = num.tryParse(((await askText(context, title: gs('ex_pp_score'))) ?? '').trim());
              if (v != null) await put(p, {'score': v});
            },
            onModel: (p) => put(p, {'model_answer': !p.modelAnswer}),
            onCommittee: (p) async {
              final picked = await _pickMany<int>(context, gs('ex_pp_committee'), [for (final e in desk.staff.entries) (e.value, e.key)], {...p.committeeIds});
              if (picked != null) await put(p, {'committee': picked.toList()});
            },
            onBlueprint: (p) async {
              final rows = await showAppSheet<List<Map<String, dynamic>>>(context, (ctx) => GoBlueprintEditor(rows: p.blueprint));
              if (rows != null) await put(p, {'blueprint': rows});
            },
            onSeal: (p) async {
              if (await appConfirm(context, message: gs('ex_pp_seal_ask'))) {
                if ((await orgCall(() => api.paperAction(sessionId, p.courseId, 'seal'), ok: gs('saved'))).ok) await reload();
              }
            },
            onStep: (p, step) async {
              if ((await orgCall(() => api.paperAction(sessionId, p.courseId, step), ok: gs('saved'))).ok) await reload();
            },
          );
        },
      ),
    );
  }
}

// ═════ the exam day (CTL-R9, AC12) ═════

class GoExDayBody extends StatelessWidget {
  const GoExDayBody({super.key, required this.committee, required this.marks, this.onMark, this.onSave, this.onIncident, this.onCheat});

  final GoCommittee committee;

  /// The marks being edited, by student id: `present` / `absent`.
  final Map<int, String> marks;
  final void Function(GoCommStudent s, String mark)? onMark;
  final VoidCallback? onSave;
  final VoidCallback? onIncident;
  final void Function(GoCommStudent s)? onCheat;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        Text(committee.name, style: AppType.section(context)),
        _gap,
        _chips([
          if (onSave != null) AppButton(label: gs('ex_day_save'), icon: Icons.save_rounded, onPressed: onSave),
          if (onIncident != null) AppButton(label: gs('ex_day_incident'), icon: Icons.report_gmailerrorred_rounded, variant: AppButtonVariant.secondary, onPressed: onIncident),
        ]),
        _gap,
        if (committee.students.isEmpty) AppEmpty(icon: Icons.groups_rounded, title: gs('ex_day_none'), message: gs('ex_day_none_sub')),
        for (final s in committee.students)
          _card([
            Text(s.name, style: AppType.bodyStrong(context)),
            if (s.seat != null) Text(gs('ex_seat_n').replaceAll('{n}', '${s.seat}'), style: AppType.meta(context)),
            if (s.flag != null) ...[_gap, AppStatusBadge(label: s.flag!, tone: AppTone.danger, dense: true)],
            _gap,
            _chips([
              for (final m in const ['present', 'absent'])
                AppChip(label: gs('ex_day_$m'), selected: (marks[s.userId] ?? s.attendance) == m, onTap: onMark == null ? null : () => onMark!(s, m)),
              if (onCheat != null) AppButton(label: gs('ex_day_cheat'), variant: AppButtonVariant.ghost, onPressed: () => onCheat!(s)),
            ]),
          ]),
      ]);
}

class GoExDayPage extends StatefulWidget {
  const GoExDayPage({super.key, required this.orgId, required this.committee});

  final int orgId;
  final GoCommittee committee;

  @override
  State<GoExDayPage> createState() => _GoExDayPageState();
}

class _GoExDayPageState extends State<GoExDayPage> {
  late final GoCtlApi api = GoCtlApi(widget.orgId);
  final Map<int, String> _marks = {};

  Future<void> _cheat(GoCommStudent s) async {
    final what = await askText(context, title: gs('ex_day_cheat_what'), multiline: true);
    if (what == null || what.trim().isEmpty || !mounted) return;
    final seized = await askText(context, title: gs('ex_day_cheat_seized'));
    if (!mounted) return;
    final statement = await askText(context, title: gs('ex_day_cheat_statement'), multiline: true);
    final r = await orgCall(
      () => api.cheating(widget.committee.id, userId: s.userId, description: what.trim(), seized: (seized ?? '').trim().isEmpty ? null : seized!.trim(), statement: (statement ?? '').trim().isEmpty ? null : statement!.trim()),
      ok: gs('saved'),
    );
    if (!r.ok || r.data is! GoCheat || !mounted) return;
    final report = r.data as GoCheat;
    if (await appConfirm(context, message: gs('ex_day_cheat_sign_ask'))) await orgCall(() => api.cheatAction(report.id, 'sign'), ok: gs('saved'));
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ex_day_title'),
        child: GoExDayBody(
          committee: widget.committee,
          marks: _marks,
          onMark: (s, m) => setState(() => _marks[s.userId] = m),
          onSave: () => orgCall(() => api.attendance(widget.committee.id, {for (final e in _marks.entries) '${e.key}': e.value}), ok: gs('saved')),
          onIncident: () async {
            final t = await askText(context, title: gs('ex_day_incident'), multiline: true);
            if (t == null || t.trim().isEmpty) return;
            await orgCall(() => api.incident(widget.committee.id, t.trim()), ok: gs('saved'));
          },
          onCheat: _cheat,
        ),
      );
}

// ═════ cheating reports ═════

class GoExCheatBody extends StatelessWidget {
  const GoExCheatBody({super.key, required this.reports, this.onAction});

  final List<GoCheat> reports;
  final void Function(GoCheat r, String action)? onAction;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (reports.isEmpty) AppEmpty(icon: Icons.fact_check_rounded, title: gs('ex_ch_none'), message: gs('ex_ch_none_sub')),
        for (final r in reports)
          _card([
            Text(r.name, style: AppType.bodyStrong(context)),
            Text(r.course, style: AppType.meta(context)),
            _gap,
            _chips([
              GovStatusChip(label: r.statusAr.isEmpty ? r.status : r.statusAr, category: r.status == 'decision_recorded' || r.status == 'closed_without_referral' ? GovChipCategory.positive : GovChipCategory.withUnit),
              AppStatusBadge(label: gs('ex_ch_signatures_n').replaceAll('{n}', '${r.signatures}'), dense: true),
            ]),
            if (r.description != null) ...[_gap, Text(r.description!, style: AppType.body(context))],
            if (r.seized != null) Text('${gs('ex_ch_seized')}: ${r.seized}', style: AppType.meta(context)),
            if (r.statement != null) Text('${gs('ex_ch_statement')}: ${r.statement}', style: AppType.meta(context)),
            if (onAction != null && r.actions.isNotEmpty) ...[
              _gap,
              _chips([for (final a in r.actions) AppButton(label: gs('ex_ch_do_$a'), variant: a == 'close' ? AppButtonVariant.ghost : AppButtonVariant.secondary, onPressed: () => onAction!(r, a))]),
            ],
          ]),
      ]);
}

class GoExCheatPage extends StatelessWidget {
  const GoExCheatPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ex_ch_title'),
      child: GoLoader<List<GoCheat>>(
        load: () => api.cheatReports(sessionId),
        builder: (context, list, reload) => GoExCheatBody(
          reports: list,
          onAction: (r, a) async {
            String? reason;
            if (a == 'close' || a == 'decision') {
              reason = await askText(context, title: gs(a == 'close' ? 'ex_ch_reason' : 'ex_ch_decision_ref'));
              if (reason == null || reason.trim().isEmpty) return;
            }
            if ((await orgCall(() => api.cheatAction(r.id, a, reason: reason?.trim()), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}
