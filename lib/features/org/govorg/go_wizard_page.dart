// lib/features/org/govorg/go_wizard_page.dart — «معالج إعداد الكلية» (A1 UX 1): seven steps on the start-side
// step rail, each saved on leaving. ① بيانات الكلية ② القيادات ③ – ⑥ catalog rows by lane (a switch, the name,
// a head picker; «+ إضافة أخرى» on multi-instance rows, «+ وحدة مخصصة» last) ⑦ المراجعة والتشغيل (headless units
// are warnings, never blockers). The primary button names the next step. Finishing is idempotent on the server.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show askText, asMap, asStr;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_api.dart';
import 'go_models.dart';

class GoWizardPage extends StatefulWidget {
  const GoWizardPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoWizardPage> createState() => _GoWizardPageState();
}

class _GoWizardPageState extends State<GoWizardPage> {
  GoWizard? _w;
  Object? _error;
  bool _busy = false;
  int _step = 1;

  // step ① fields
  final _short = TextEditingController();
  final _uniAr = TextEditingController();
  final _uniEn = TextEditingController();
  final _headTitle = TextEditingController();

  // step ② picks: position key → {user_id, decision_no, …}; names of the people picked here
  final Map<String, Map<String, dynamic>> _leaders = {};
  final Map<int, String> _names = {};

  // steps ③ – ⑥: the rows as edited (raw maps, sent back whole)
  final Map<int, List<Map<String, dynamic>>> _rows = {};

  GoApi get _api => GoApi(widget.orgId);

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    for (final c in [_short, _uniAr, _uniEn, _headTitle]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    try {
      final w = await _api.wizard();
      if (!mounted) return;
      final a1 = w.answer(1);
      _short.text = asStr(a1['short_name'], w.status.shortName);
      _uniAr.text = asStr(a1['university_ar']);
      _uniEn.text = asStr(a1['university_en']);
      _headTitle.text = asStr(a1['department_head_title'], w.departmentHeadTitle);
      _leaders
        ..clear()
        ..addAll({for (final e in asMap(w.answer(2)['positions']).entries) e.key: asMap(e.value)});
      for (final p in w.leaders) {
        final h = p.holder;
        if (h != null) {
          _leaders.putIfAbsent(p.key, () => {'user_id': h.userId, 'decision_no': h.decisionNo});
          if (h.name != null) _names[h.userId] = h.name!;
        }
      }
      _rows
        ..clear()
        ..addAll({for (final e in w.rows.entries) e.key: [for (final r in e.value) Map<String, dynamic>.from(r.raw)]});
      setState(() {
        _w = w;
        _error = null;
        if (first) _step = w.step.clamp(1, 7);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Map<String, dynamic> _data(int n) {
    if (n == 1) {
      return {'short_name': _short.text, 'university_ar': _uniAr.text, 'university_en': _uniEn.text, 'department_head_title': _headTitle.text};
    }
    if (n == 2) return {'positions': _leaders};
    final rows = _rows[n] ?? const [];
    return {
      'rows': [
        for (final r in rows.where((r) => r['extra'] != true))
          {'key': r['key'], 'on': r['on'] == true, 'name_ar': r['name_ar'], 'name_en': r['name_en'], 'head_user_id': r['head_user_id'], 'merge_into': r['merge_into']},
      ],
      'extra': [
        for (final r in rows.where((r) => r['extra'] == true))
          {'template': r['template'], 'name_ar': r['name_ar'], 'name_en': r['name_en'], 'binding': r['binding'], 'head_user_id': r['head_user_id'], 'custom_kind': r['custom_kind']},
      ],
    };
  }

  /// Saves the current step (on leaving it) and moves to [to]. A refusal keeps the person on the step.
  Future<void> _go(int to) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = _step == 7 || (await orgCall(() => _api.saveStep(_step, _data(_step)))).ok;
    if (ok) {
      await orgCall(() => _api.resume(to), quiet: true);
      _step = to;
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final r = await orgCall(() => _api.finish(), ok: gs('wizard_finished'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final w = _w;
    final Widget body;
    if (w == null) {
      body = _error == null
          ? const AppListSkeleton()
          : AppStateView<GoWizard>(loading: false, error: _error, builder: (_, _) => const SizedBox.shrink(), onRetry: () => _load(first: true));
    } else {
      body = AppSideTabsFrame(
        items: [
          for (final s in w.steps)
            AppSideTabItem(
              id: '${s.n}',
              label: '${s.n}. ${s.titleAr}',
              icon: s.status == 'done' ? Icons.check_circle_rounded : (s.n == _step ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
            ),
        ],
        selectedId: '$_step',
        onSelected: (id) => _go(int.parse(id)),
        child: _stepBody(context, w),
      );
    }
    return OrgPushedPage(title: gs('wizard_title'), width: AppWidth.wide, child: body);
  }

  String _title(GoWizard w, int n) => w.steps.firstWhere((s) => s.n == n, orElse: () => GoStep(n, '', '', '')).titleAr;

  Widget _stepBody(BuildContext context, GoWizard w) {
    final children = switch (_step) {
      1 => _basics(),
      2 => _leadersStep(w),
      7 => _review(w),
      _ => _rowsStep(_step),
    };
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      Text(_title(w, _step), style: AppType.pageTitle(context)),
      const SizedBox(height: AppSpace.md),
      ...children,
      const SizedBox(height: AppSpace.lg),
      Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        if (_step < 7)
          AppButton(label: '${gs('next')}: ${_title(w, _step + 1)}', icon: Icons.arrow_forward_rounded, busy: _busy, onPressed: () => _go(_step + 1)),
        if (_step == 7) AppButton(label: gs('wizard_finish'), icon: Icons.rocket_launch_rounded, busy: _busy, onPressed: _finish),
        if (_step > 1) AppButton(label: gs('back'), variant: AppButtonVariant.secondary, onPressed: _busy ? null : () => _go(_step - 1)),
      ]),
    ]);
  }

  List<Widget> _basics() => [
        AppField(controller: _short, label: gs('short_name'), helper: gs('short_name_help')),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _uniAr, label: gs('university_ar')),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _uniEn, label: gs('university_en'), ltr: true),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _headTitle, label: gs('department_head_title'), helper: gs('department_head_title_help')),
      ];

  Future<int?> _pick(String title, int? current) async {
    final p = await pickGovPerson(context, widget.orgId, title: title, selectedId: current);
    if (p == null) return null;
    _names[p.id] = p.name;
    return p.id;
  }

  String _personLabel(int? uid) => uid == null ? gs('vacant') : (_names[uid] ?? gs('head_chosen'));

  List<Widget> _leadersStep(GoWizard w) => [
        Text(gs('leaders_help'), style: AppType.body(context).copyWith(color: context.colors.textMedium)),
        const SizedBox(height: AppSpace.md),
        for (final p in w.leaders)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: _LeaderCard(
              key: ValueKey(p.key),
              title: p.title,
              value: _leaders[p.key] ?? const {},
              personLabel: _personLabel(asMap(_leaders[p.key])['user_id'] == null ? null : (asMap(_leaders[p.key])['user_id'] as num).toInt()),
              onPick: () async {
                final cur = asMap(_leaders[p.key])['user_id'];
                final uid = await _pick(p.title, cur is num ? cur.toInt() : null);
                if (uid == null) return;
                setState(() => _leaders[p.key] = {...asMap(_leaders[p.key]), 'user_id': uid});
              },
              onVacant: () => setState(() => _leaders[p.key] = {...asMap(_leaders[p.key]), 'user_id': null}),
              onChanged: (k, v) => _leaders[p.key] = {...asMap(_leaders[p.key]), k: v},
            ),
          ),
      ];

  List<Widget> _rowsStep(int n) {
    final rows = _rows[n] ?? <Map<String, dynamic>>[];
    final byLane = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      byLane.putIfAbsent(asStr(r['lane'], '-'), () => []).add(r);
    }
    final c = context.colors;
    return [
      for (final e in byLane.entries) ...[
        Text(gs('lane_${e.key}'), style: AppType.section(context)),
        const SizedBox(height: AppSpace.xs),
        for (final r in e.value) _row(r, n),
        const SizedBox(height: AppSpace.md),
      ],
      AppButton(
        label: gs('add_custom'),
        icon: Icons.add_rounded,
        variant: AppButtonVariant.secondary,
        onPressed: () => _addExtra(n, 'custom_unit', null),
      ),
      if (rows.isEmpty) Text(gs('rows_empty'), style: AppType.body(context).copyWith(color: c.textMedium)),
    ];
  }

  Widget _row(Map<String, dynamic> r, int n) {
    final on = r['on'] == true;
    final locked = r['locked'] == true;
    final uid = r['head_user_id'] is num ? (r['head_user_id'] as num).toInt() : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSwitchTile(
            title: asStr(r['name_ar']),
            subtitle: locked ? gs('row_locked') : null,
            value: on,
            onChanged: (v) {
              if (locked) return;
              setState(() => r['on'] = v);
            },
          ),
          if (on)
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              TextButton.icon(
                icon: const Icon(Icons.person_search_rounded),
                label: Text('${gs('head')}: ${_personLabel(uid)}'),
                onPressed: () async {
                  final id = await _pick(asStr(r['name_ar']), uid);
                  if (id != null) setState(() => r['head_user_id'] = id);
                },
              ),
              TextButton(
                onPressed: () async {
                  final v = await askText(context, title: gs('rename_ar'), hint: asStr(r['name_ar']));
                  if (v != null && v.trim().isNotEmpty) setState(() => r['name_ar'] = v.trim());
                },
                child: Text(gs('more_options')),
              ),
              if (r['multi'] == true && r['extra'] != true)
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(gs('add_another')),
                  onPressed: () => _addExtra(n, asStr(r['template']), r),
                ),
              if (r['extra'] == true)
                TextButton(
                  onPressed: () => setState(() => _rows[n]?.remove(r)),
                  child: Text(gs('remove')),
                ),
            ]),
        ]),
      ),
    );
  }

  Future<void> _addExtra(int n, String template, Map<String, dynamic>? like) async {
    final name = await askText(context, title: gs('unit_name'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    Map<String, dynamic>? binding;
    if (template == 'control') {
      final lvl = await askText(context, title: gs('control_level'));
      final v = int.tryParse((lvl ?? '').trim());
      if (v == null) return;
      binding = {'kind': 'level', 'value': v};
    }
    setState(() => (_rows[n] ??= []).add({
          'key': 'new:${DateTime.now().microsecondsSinceEpoch}',
          'template': template,
          'name_ar': name.trim(),
          'name_en': '',
          'lane': like?['lane'],
          'on': true,
          'multi': true,
          'extra': true,
          'binding': binding,
        }));
  }

  List<Widget> _review(GoWizard w) {
    final c = context.colors;
    final on = [for (final n in const [3, 4, 5, 6]) ...?_rows[n]?.where((r) => r['on'] == true)];
    return [
      Text(countText(on.length, ar1: 'وحدة واحدة', ar2: 'وحدتان', arFew: '${on.length} وحدات', arMany: '${on.length} وحدة', en1: '1 unit', en: '${on.length} units'),
          style: AppType.bodyStrong(context)),
      const SizedBox(height: AppSpace.md),
      if (w.warnings.isEmpty) Text(gs('review_clean'), style: AppType.body(context).copyWith(color: c.textMedium)),
      for (final t in w.warnings)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const AppStatusBadge(label: '!', tone: AppTone.warning, dense: true),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(t, style: AppType.body(context))),
          ]),
        ),
    ];
  }
}

class _LeaderCard extends StatefulWidget {
  const _LeaderCard({super.key, required this.title, required this.value, required this.personLabel, required this.onPick, required this.onVacant, required this.onChanged});

  final String title;
  final Map<String, dynamic> value;
  final String personLabel;
  final VoidCallback onPick;
  final VoidCallback onVacant;
  final void Function(String key, String value) onChanged;

  @override
  State<_LeaderCard> createState() => _LeaderCardState();
}

class _LeaderCardState extends State<_LeaderCard> {
  late final _no = TextEditingController(text: asStr(widget.value['decision_no']));
  late final _issuer = TextEditingController(text: asStr(widget.value['decision_issuer']));

  @override
  void dispose() {
    _no.dispose();
    _issuer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: widget.title,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppButton(label: widget.personLabel, icon: Icons.person_search_rounded, variant: AppButtonVariant.secondary, size: AppButtonSize.sm, onPressed: widget.onPick),
          TextButton(onPressed: widget.onVacant, child: Text(gs('mark_vacant'))),
        ]),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _no, label: gs('decision_no'), onChanged: (v) => widget.onChanged('decision_no', v)),
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _issuer, label: gs('decision_issuer'), onChanged: (v) => widget.onChanged('decision_issuer', v)),
      ]),
    );
  }
}
