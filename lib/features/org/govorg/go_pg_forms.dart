// lib/features/org/govorg/go_pg_forms.dart — gov-org Phase 10 editors (B7): the defense committee wizard
// «لجنة الحكم» (PGR-R9: three votes, a supervisor, an outside member, the kinship declaration), the bylaw profile
// editor «لائحة الدراسات العليا» (a new version per save, PGR-R30) and the publication reward scheme editor
// «قواعد مكافأة النشر». Bodies take plain values; the pages call the server, which decides who may do what.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_pg_api.dart';
import 'go_pg_models.dart';
import 'go_pg_pages.dart' show pgDegree;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _wide(Widget child) => Align(alignment: AlignmentDirectional.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.form), child: child));

Widget _card(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(padding: const EdgeInsets.all(AppSpace.md), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

// ═════ the committee wizard ═════

const pgRanks = ['professor', 'associate_professor', 'assistant_professor', 'lecturer'];
const pgOutsideLevels = ['none', 'faculty', 'university'];

/// One proposed member: a platform person ([userId]) or an outsider typed once.
class GoPgDraftMember {
  const GoPgDraftMember({this.userId, required this.name, this.rank, this.external = 'none', this.supervisor = false});

  final int? userId;
  final String name;
  final String? rank;
  final String external;
  final bool supervisor;

  GoPgDraftMember copyWith({bool? supervisor}) => GoPgDraftMember(userId: userId, name: name, rank: rank, external: external, supervisor: supervisor ?? this.supervisor);

  Map<String, dynamic> toJson() => {
        if (userId != null) 'user_id': userId else ...{'name': name, 'rank': rank},
        'external': external,
        'supervisor': supervisor,
      };
}

/// The PGR-R9 check the wizard shows while the list is built (the server repeats it): the string keys of what is missing.
List<String> pgCommitteeGaps(String degree, List<GoPgDraftMember> m) {
  final sup = m.where((x) => x.supervisor).toList();
  final votes = m.where((x) => !x.supervisor).length + (sup.isEmpty ? 0 : 1);
  final outside = degree == 'phd' ? const {'university'} : const {'faculty', 'university'};
  return [
    if (sup.isEmpty) 'pg_cw_gap_supervisor',
    if (votes != 3) 'pg_cw_gap_votes',
    if (!m.any((x) => !x.supervisor && outside.contains(x.external))) degree == 'phd' ? 'pg_cw_gap_outside_u' : 'pg_cw_gap_outside_f',
  ];
}

class GoPgCommitteeBody extends StatelessWidget {
  const GoPgCommitteeBody({
    super.key,
    required this.degree,
    required this.members,
    required this.kinship,
    this.onAddPerson,
    this.onAddOutsider,
    this.onRemove,
    this.onSupervisor,
    this.onKinship,
    this.onSubmit,
  });

  final String degree;
  final List<GoPgDraftMember> members;
  final bool kinship;
  final VoidCallback? onAddPerson, onAddOutsider, onSubmit;
  final ValueChanged<int>? onRemove, onSupervisor;
  final ValueChanged<bool>? onKinship;

  @override
  Widget build(BuildContext context) {
    final gaps = pgCommitteeGaps(degree, members);
    return ListView(padding: _pad, children: [
      _wide(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GoNoticeLine(message: gs(degree == 'phd' ? 'pg_cw_rule_phd' : 'pg_cw_rule_master'), icon: Icons.gavel_rounded),
        _gap,
        Text(gs('pg_cw_members'), style: AppType.section(context)),
        _gap,
        if (members.isEmpty) AppEmpty(icon: Icons.groups_rounded, title: gs('pg_cw_none')),
        for (var i = 0; i < members.length; i++)
          _card([
            Row(children: [
              Expanded(child: Text(members[i].name, style: AppType.bodyStrong(context))),
              IconButton(tooltip: gs('pg_cw_remove'), onPressed: onRemove == null ? null : () => onRemove!(i), icon: const Icon(Icons.close_rounded)),
            ]),
            _chips([
              if ((members[i].rank ?? '').isNotEmpty) AppStatusBadge(label: gs('pg_rank_${members[i].rank}'), dense: true),
              if (members[i].external != 'none') AppStatusBadge(label: gs('pg_cw_out_${members[i].external}'), tone: AppTone.info, dense: true),
              if (members[i].userId == null) AppStatusBadge(label: gs('pg_cw_outsider'), dense: true),
            ]),
            AppSwitchTile(title: gs('pg_cw_is_supervisor'), value: members[i].supervisor, onChanged: onSupervisor == null ? null : (_) => onSupervisor!(i)),
          ]),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          AppButton(label: gs('pg_cw_add_person'), variant: AppButtonVariant.secondary, onPressed: onAddPerson),
          AppButton(label: gs('pg_cw_add_outsider'), variant: AppButtonVariant.secondary, onPressed: onAddOutsider),
        ]),
        _gap,
        for (final g in gaps) GoNoticeLine(message: gs(g), tone: AppTone.warning, icon: Icons.info_outline_rounded),
        _gap,
        AppSwitchTile(title: gs('pg_cw_kinship'), value: kinship, onChanged: onKinship),
        _gap,
        AppButton(label: gs('pg_cw_submit'), onPressed: gaps.isEmpty && kinship ? onSubmit : null),
      ])),
    ]);
  }
}

class GoPgCommitteePage extends StatefulWidget {
  const GoPgCommitteePage({super.key, required this.orgId, required this.enrollmentId, required this.degree});

  final int orgId, enrollmentId;
  final String degree;

  @override
  State<GoPgCommitteePage> createState() => _GoPgCommitteePageState();
}

class _GoPgCommitteePageState extends State<GoPgCommitteePage> {
  final _members = <GoPgDraftMember>[];
  bool _kinship = false;

  Future<void> _person() async {
    final p = await pickGovPerson(context, widget.orgId, title: gs('pg_cw_add_person'), excludeIds: {for (final m in _members) ?m.userId});
    if (p == null || !mounted) return;
    final level = await showAppSheet<String>(
      context,
      (ctx) => ListView(shrinkWrap: true, padding: _pad, children: [
        Text(gs('pg_cw_where_from'), style: AppType.section(ctx)),
        for (final l in pgOutsideLevels) ListTile(title: Text(gs('pg_cw_out_$l')), onTap: () => Navigator.pop(ctx, l)),
      ]),
    );
    if (level == null) return;
    setState(() => _members.add(GoPgDraftMember(userId: p.id, name: p.name, external: level)));
  }

  Future<void> _outsider() async {
    final m = await showAppSheet<GoPgDraftMember>(context, (ctx) => const _OutsiderSheet());
    if (m != null) setState(() => _members.add(m));
  }

  Future<void> _submit() async {
    final api = GoPgApi(widget.orgId);
    final r = await orgCall(() => api.act(widget.enrollmentId, 'committee', {'members': [for (final m in _members) m.toJson()], 'kinship_declared': _kinship}), ok: gs('pg_cw_sent'));
    if (r.ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pg_cw_title'),
        child: GoPgCommitteeBody(
          degree: widget.degree,
          members: _members,
          kinship: _kinship,
          onAddPerson: _person,
          onAddOutsider: _outsider,
          onRemove: (i) => setState(() => _members.removeAt(i)),
          onSupervisor: (i) => setState(() => _members[i] = _members[i].copyWith(supervisor: !_members[i].supervisor)),
          onKinship: (v) => setState(() => _kinship = v),
          onSubmit: _submit,
        ),
      );
}

class _OutsiderSheet extends StatefulWidget {
  const _OutsiderSheet();

  @override
  State<_OutsiderSheet> createState() => _OutsiderSheetState();
}

class _OutsiderSheetState extends State<_OutsiderSheet> {
  final _name = TextEditingController();
  String _rank = pgRanks.first;
  String _level = 'university';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(shrinkWrap: true, padding: _pad, children: [
        Text(gs('pg_cw_add_outsider'), style: AppType.section(context)),
        _gap,
        AppField(controller: _name, label: gs('pg_cw_name'), required: true, onChanged: (_) => setState(() {})),
        _gap,
        AppDropdown<String>(
          value: _rank,
          items: [for (final r in pgRanks) DropdownMenuItem(value: r, child: Text(gs('pg_rank_$r')))],
          onChanged: (v) => setState(() => _rank = v ?? _rank),
        ),
        _gap,
        AppDropdown<String>(
          value: _level,
          items: [for (final l in pgOutsideLevels) DropdownMenuItem(value: l, child: Text(gs('pg_cw_out_$l')))],
          onChanged: (v) => setState(() => _level = v ?? _level),
        ),
        _gap,
        AppButton(
          label: gs('pg_cw_add'),
          onPressed: _name.text.trim().isEmpty ? null : () => Navigator.pop(context, GoPgDraftMember(name: _name.text.trim(), rank: _rank, external: _level)),
        ),
      ]);
}

// ═════ the bylaw profiles ═════

class GoPgProfile {
  const GoPgProfile({required this.degree, this.version = 1, this.numbers = const {}});

  final String degree;
  final int version;
  final Map<String, int> numbers;

  factory GoPgProfile.fromJson(Map<String, dynamic> j) {
    final n = j['numbers'];
    return GoPgProfile(
      degree: '${j['degree'] ?? ''}',
      version: (j['version'] is num) ? (j['version'] as num).toInt() : 1,
      numbers: {if (n is Map) for (final e in n.entries) if (e.value is num) '${e.key}': (e.value as num).toInt()},
    );
  }
}

class GoPgProfilesBody extends StatelessWidget {
  const GoPgProfilesBody({super.key, required this.profiles, this.canEdit = false, this.onEdit});

  final List<GoPgProfile> profiles;
  final bool canEdit;
  final ValueChanged<GoPgProfile>? onEdit;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _wide(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GoNoticeLine(message: gs('pg_pf_note'), icon: Icons.history_rounded),
          _gap,
          if (profiles.isEmpty) AppEmpty(icon: Icons.menu_book_rounded, title: gs('pg_pf_none')),
          for (final p in profiles)
            _card([
              Row(children: [
                Expanded(child: Text(pgDegree(p.degree), style: AppType.bodyStrong(context))),
                AppStatusBadge(label: gs('pg_pf_version').replaceAll('{n}', '${p.version}'), dense: true),
              ]),
              _gap,
              for (final e in p.numbers.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                  child: Row(children: [
                    Expanded(child: Text(gs('pg_pf_k_${e.key}'), style: AppType.body(context))),
                    Text('${e.value}', style: AppType.bodyStrong(context)),
                  ]),
                ),
              if (canEdit) ...[_gap, AppButton(label: gs('pg_pf_edit'), variant: AppButtonVariant.secondary, onPressed: onEdit == null ? null : () => onEdit!(p))],
            ]),
        ])),
      ]);
}

class GoPgProfilesPage extends StatelessWidget {
  const GoPgProfilesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);
    return OrgPushedPage(
      title: gs('pg_pf_title'),
      child: GoLoader<({List<GoPgProfile> rows, bool canEdit})>(
        load: () async {
          final j = await api.profiles();
          return (rows: [for (final p in j['profiles'] is List ? j['profiles'] as List : const []) if (p is Map<String, dynamic>) GoPgProfile.fromJson(p)], canEdit: j['can_edit'] == true);
        },
        builder: (context, d, reload) => GoPgProfilesBody(
          profiles: d.rows,
          canEdit: d.canEdit,
          onEdit: (p) async {
            final nums = await showAppSheet<Map<String, int>>(context, (ctx) => GoPgProfileForm(profile: p));
            if (nums == null) return;
            final r = await orgCall(() => api.saveProfile(p.degree, nums));
            if (!r.ok) return;
            final n = r.data is Map ? (r.data as Map)['students_on_older_versions'] ?? 0 : 0;
            showAppNotice(gs('pg_pf_saved').replaceAll('{n}', '$n'));
            await reload();
          },
        ),
      ),
    );
  }
}

/// Whole-number fields, one per rule; pops the numbers that changed.
class GoPgProfileForm extends StatefulWidget {
  const GoPgProfileForm({super.key, required this.profile});

  final GoPgProfile profile;

  @override
  State<GoPgProfileForm> createState() => _GoPgProfileFormState();
}

class _GoPgProfileFormState extends State<GoPgProfileForm> {
  late final Map<String, TextEditingController> _c = {for (final e in widget.profile.numbers.entries) e.key: TextEditingController(text: '${e.value}')};

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, int>? get _changed {
    final out = <String, int>{};
    for (final e in _c.entries) {
      final v = int.tryParse(e.value.text.trim());
      if (v == null || v < 0) return null;
      if (v != widget.profile.numbers[e.key]) out[e.key] = v;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ch = _changed;
    return ListView(shrinkWrap: true, padding: _pad, children: [
      Text('${gs('pg_pf_edit')} · ${pgDegree(widget.profile.degree)}', style: AppType.section(context)),
      _gap,
      for (final e in _c.entries) ...[
        AppField(controller: e.value, label: gs('pg_pf_k_${e.key}'), keyboard: TextInputType.number, ltr: true, onChanged: (_) => setState(() {})),
        _gap,
      ],
      if (ch == null) GoNoticeLine(message: gs('pg_pf_bad'), tone: AppTone.danger, icon: Icons.error_outline_rounded),
      AppButton(label: gs('pg_pf_save'), onPressed: ch == null || ch.isEmpty ? null : () => Navigator.pop(context, ch)),
    ]);
  }
}

// ═════ the reward schemes ═════

class GoPgScheme {
  const GoPgScheme({required this.id, this.name = '', this.version = 1, this.status = 'draft', this.decisionRef, this.rules = const {}});

  final int id, version;
  final String name, status;
  final String? decisionRef;
  final Map<String, dynamic> rules;

  factory GoPgScheme.fromJson(Map<String, dynamic> j) => GoPgScheme(
        id: (j['id'] is num) ? (j['id'] as num).toInt() : 0,
        name: '${j['name'] ?? ''}',
        version: (j['version'] is num) ? (j['version'] as num).toInt() : 1,
        status: '${j['status'] ?? 'draft'}',
        decisionRef: j['decision_ref'] as String?,
        rules: j['rules'] is Map ? Map<String, dynamic>.from(j['rules'] as Map) : const {},
      );
}

const pgQuartiles = ['Q1', 'Q2', 'Q3', 'Q4'];
const pgTierBasis = ['quartile', 'percentile', 'flat'];
const pgShareRules = ['equal_internal', 'by_agreement', 'by_position'];

class GoPgSchemesBody extends StatelessWidget {
  const GoPgSchemesBody({super.key, required this.schemes, this.canEdit = false, this.onNew, this.onEdit, this.onStatus, this.onTry});

  final List<GoPgScheme> schemes;
  final bool canEdit;
  final VoidCallback? onNew;
  final ValueChanged<GoPgScheme>? onEdit, onTry;
  final void Function(GoPgScheme, String)? onStatus;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _wide(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (canEdit) ...[AppButton(label: gs('pg_sc_new'), onPressed: onNew), _gap],
          if (schemes.isEmpty) AppEmpty(icon: Icons.workspace_premium_rounded, title: gs('pg_sc_none')),
          for (final s in schemes)
            _card([
              Text(s.name, style: AppType.bodyStrong(context)),
              _gap,
              _chips([
                AppStatusBadge(label: gs('pg_sc_st_${s.status}'), tone: s.status == 'active' ? AppTone.success : AppTone.neutral, dense: true),
                AppStatusBadge(label: gs('pg_pf_version').replaceAll('{n}', '${s.version}'), dense: true),
                AppStatusBadge(label: gs('pg_sc_basis_${s.rules['tier_basis'] ?? 'quartile'}'), dense: true),
              ]),
              if ((s.decisionRef ?? '').isNotEmpty) Text(gs('pg_sc_decision').replaceAll('{n}', s.decisionRef!), style: AppType.meta(context)),
              _gap,
              Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                AppButton(label: gs('pg_sc_try'), variant: AppButtonVariant.secondary, onPressed: onTry == null ? null : () => onTry!(s)),
                if (canEdit) AppButton(label: gs('pg_pf_edit'), variant: AppButtonVariant.secondary, onPressed: onEdit == null ? null : () => onEdit!(s)),
                if (canEdit && s.status != 'active') AppButton(label: gs('pg_sc_activate'), onPressed: onStatus == null ? null : () => onStatus!(s, 'activate')),
                if (canEdit && s.status == 'active') AppButton(label: gs('pg_sc_retire'), variant: AppButtonVariant.secondary, onPressed: onStatus == null ? null : () => onStatus!(s, 'retire')),
              ]),
            ]),
        ])),
      ]);
}

class GoPgSchemesPage extends StatelessWidget {
  const GoPgSchemesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPgApi(orgId);

    Future<void> edit(GoPgScheme? s, Future<void> Function() reload) async {
      final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => GoPgSchemeForm(scheme: s));
      if (body == null) return;
      final r = await orgCall(() => s == null ? api.createScheme(body) : api.saveScheme(s.id, body), ok: gs('pg_sc_saved'));
      if (r.ok) await reload();
    }

    Future<void> tryIt(GoPgScheme s) async {
      final pubs = await api.publications(mine: false);
      if (!context.mounted) return;
      final p = await showAppSheet<GoPgPublication>(
        context,
        (ctx) => ListView(shrinkWrap: true, padding: _pad, children: [
          Text(gs('pg_pick_pub'), style: AppType.section(ctx)),
          if (pubs.isEmpty) AppEmpty(icon: Icons.article_rounded, title: gs('pg_pubs_none')),
          for (final x in pubs) ListTile(title: Text(x.title), subtitle: Text([x.venue ?? '', x.quartile ?? ''].join(' ')), onTap: () => Navigator.pop(ctx, x)),
        ]),
      );
      if (p == null || !context.mounted) return;
      final r = await orgCall(() => api.tryScheme(s.id, p.raw));
      if (!r.ok || !context.mounted) return;
      final c = GoPgCalc.fromJson(Map<String, dynamic>.from(r.data as Map));
      final amount = c.amount == c.amount.roundToDouble() ? '${c.amount.toInt()}' : c.amount.toStringAsFixed(2);
      await showAppSheet<void>(
        context,
        (ctx) => ListView(shrinkWrap: true, padding: _pad, children: [
          Text(gs('pg_sc_try'), style: AppType.section(ctx)),
          _gap,
          _chips([
            AppStatusBadge(label: c.band ?? gs('pg_no_band'), dense: true),
            AppStatusBadge(label: gs('pg_amount').replaceAll('{n}', amount), tone: AppTone.success, dense: true),
          ]),
          for (final e in c.errors) GoNoticeLine(message: e, tone: AppTone.danger, icon: Icons.error_outline_rounded),
        ]),
      );
    }

    return OrgPushedPage(
      title: gs('pg_sc_title'),
      child: GoLoader<({List<GoPgScheme> rows, bool canEdit})>(
        load: () async {
          final j = await api.schemes();
          return (rows: [for (final s in j['schemes'] is List ? j['schemes'] as List : const []) if (s is Map<String, dynamic>) GoPgScheme.fromJson(s)], canEdit: j['can_edit'] == true);
        },
        builder: (context, d, reload) => GoPgSchemesBody(
          schemes: d.rows,
          canEdit: d.canEdit,
          onNew: () => edit(null, reload),
          onEdit: (s) => edit(s, reload),
          onTry: tryIt,
          onStatus: (s, a) async {
            if (!await appConfirm(context, message: gs('pg_sc_confirm_$a'))) return;
            final r = await orgCall(() => api.schemeAction(s.id, a), ok: gs('pg_sc_saved'));
            if (r.ok) await reload();
          },
        ),
      ),
    );
  }
}

/// The scheme editor: the name, the university decision, payer and budget line (needed to activate), how the
/// amount is found (quartile bands, a flat amount) and how it is shared. Pops the request body.
class GoPgSchemeForm extends StatefulWidget {
  const GoPgSchemeForm({super.key, this.scheme});

  final GoPgScheme? scheme;

  @override
  State<GoPgSchemeForm> createState() => _GoPgSchemeFormState();
}

class _GoPgSchemeFormState extends State<GoPgSchemeForm> {
  late final Map<String, dynamic> _r = widget.scheme?.rules ?? const {};
  late final _name = TextEditingController(text: widget.scheme?.name ?? '');
  late final _decision = TextEditingController(text: widget.scheme?.decisionRef ?? '');
  late final _payer = TextEditingController(text: '${_r['payer'] ?? 'faculty'}');
  late final _budget = TextEditingController(text: '${_r['budget_line'] ?? ''}');
  late final _flat = TextEditingController(text: _num(_r['flat_amount']));
  late final _factor = TextEditingController(text: _num(_r['external_factor'] ?? 1));
  late final _cap = TextEditingController(text: _num(_r['yearly_cap']));
  late final _recency = TextEditingController(text: _num(_r['recency_months'] ?? 24));
  late final _ban = TextEditingController(text: _num(_r['ban_months'] ?? 12));
  late final Map<String, TextEditingController> _bands = {
    for (final q in pgQuartiles) q: TextEditingController(text: _num((_r['bands'] is Map ? (_r['bands'] as Map)[q] : null) ?? 0)),
  };
  late String _basis = pgTierBasis.contains(_r['tier_basis']) ? '${_r['tier_basis']}' : 'quartile';
  late String _share = pgShareRules.contains(_r['share_rule']) ? '${_r['share_rule']}' : 'equal_internal';

  static String _num(Object? v) => v is num ? (v == v.roundToDouble() ? '${v.toInt()}' : '$v') : '';

  @override
  void dispose() {
    for (final c in [_name, _decision, _payer, _budget, _flat, _factor, _cap, _recency, _ban, ..._bands.values]) {
      c.dispose();
    }
    super.dispose();
  }

  double _d(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Map<String, dynamic> _body() => {
        'name': _name.text.trim(),
        'decision_ref': _decision.text.trim().isEmpty ? null : _decision.text.trim(),
        'rules': {
          'tier_basis': _basis,
          'share_rule': _share,
          'payer': _payer.text.trim(),
          'budget_line': _budget.text.trim().isEmpty ? null : _budget.text.trim(),
          'flat_amount': _d(_flat),
          'external_factor': _d(_factor),
          'yearly_cap': _d(_cap),
          'recency_months': _d(_recency).toInt(),
          'ban_months': _d(_ban).toInt(),
          if (_basis == 'quartile') 'bands': {for (final e in _bands.entries) e.key: _d(e.value)},
        },
      };

  Widget _numField(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppField(controller: c, label: label, keyboard: const TextInputType.numberWithOptions(decimal: true), ltr: true),
      );

  @override
  Widget build(BuildContext context) => ListView(shrinkWrap: true, padding: _pad, children: [
        Text(widget.scheme == null ? gs('pg_sc_new') : gs('pg_pf_edit'), style: AppType.section(context)),
        _gap,
        if (widget.scheme != null && widget.scheme!.status != 'draft') ...[GoNoticeLine(message: gs('pg_sc_new_version'), icon: Icons.history_rounded), _gap],
        AppField(controller: _name, label: gs('pg_sc_name'), required: true, onChanged: (_) => setState(() {})),
        _gap,
        AppField(controller: _decision, label: gs('pg_sc_decision_field'), helper: gs('pg_sc_needed_to_activate')),
        _gap,
        AppField(controller: _payer, label: gs('pg_sc_payer')),
        _gap,
        AppField(controller: _budget, label: gs('pg_sc_budget')),
        _gap,
        Text(gs('pg_sc_basis'), style: AppType.bodyStrong(context)),
        AppDropdown<String>(
          value: _basis,
          items: [for (final b in pgTierBasis) DropdownMenuItem(value: b, child: Text(gs('pg_sc_basis_$b')))],
          onChanged: (v) => setState(() => _basis = v ?? _basis),
        ),
        _gap,
        if (_basis == 'quartile') for (final e in _bands.entries) _numField(e.value, gs('pg_sc_band').replaceAll('{q}', e.key)),
        if (_basis == 'flat') _numField(_flat, gs('pg_sc_flat')),
        if (_basis == 'percentile') GoNoticeLine(message: gs('pg_sc_percentile_kept'), icon: Icons.info_outline_rounded),
        Text(gs('pg_sc_share'), style: AppType.bodyStrong(context)),
        AppDropdown<String>(
          value: _share,
          items: [for (final b in pgShareRules) DropdownMenuItem(value: b, child: Text(gs('pg_sc_share_$b')))],
          onChanged: (v) => setState(() => _share = v ?? _share),
        ),
        _gap,
        _numField(_factor, gs('pg_sc_factor')),
        _numField(_cap, gs('pg_sc_cap')),
        _numField(_recency, gs('pg_sc_recency')),
        _numField(_ban, gs('pg_sc_ban')),
        AppButton(label: gs('pg_pf_save'), onPressed: _name.text.trim().isEmpty ? null : () => Navigator.pop(context, _body())),
      ]);
}
