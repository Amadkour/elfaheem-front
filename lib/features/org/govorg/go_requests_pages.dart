// lib/features/org/govorg/go_requests_pages.dart — the request engine's screens (A2 §8, Phase 2): the services page,
// the apply wizard, «طلباتي» and the request page — one page for the applicant and the unit's staff, the server
// decides what each sees (`role`, `actions`: only the actions the viewer may take now, UX sticky bar).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, confirm;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_api.dart';
import 'go_councils_pages.dart' show GoMemoStrip;
import 'go_common.dart';
import 'go_models.dart';
import 'go_req_models.dart';

/// A server date ("2026-12-20") or naive-UTC timestamp, formatted by [AppTime].
String goDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  if (iso.length == 10) {
    final d = DateTime.tryParse(iso);
    return d == null ? iso : AppTime.wall(d);
  }
  final t = DateTime.tryParse(iso.endsWith('Z') || iso.contains('+') ? iso : '${iso}Z');
  return t == null ? iso : AppTime.date(t.toUtc());
}

IconData goCategoryIcon(String c) => switch (c) {
      'complaint' => Icons.report_problem_rounded,
      'grievance' => Icons.balance_rounded,
      'internal' => Icons.lock_rounded,
      'document' => Icons.description_rounded,
      _ => Icons.assignment_rounded,
    };

/// One request as a tile (UX-R16): type, number, «لدى …», the status chip with the overdue marker.
class GoRequestTile extends StatelessWidget {
  const GoRequestTile({super.key, required this.request, this.onTap});

  final GoRequest request;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final with_ = r.holder == null || r.holder!.text.isEmpty ? null : '${gs('req_with')} ${r.holder!.text}';
    return GovTile(
      icon: goCategoryIcon(r.category),
      title: r.typeName,
      description: [r.number ?? gs('req_draft_no_number'), ?with_].join(' · '),
      chip: GovStatusChip(
        label: r.statusAr.isEmpty ? r.status : r.statusAr,
        category: r.chipCategory,
        overdueLabel: r.overdue ? gs('req_overdue') : null,
      ),
      onTap: onTap,
    );
  }
}

// ═════ services (screen 1) ═════

class GoServicesPage extends StatefulWidget {
  const GoServicesPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoServicesPage> createState() => _GoServicesPageState();
}

class _GoServicesPageState extends State<GoServicesPage> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('services_title'),
      child: GoLoader<List<GoServiceGroup>>(
        load: () => GoApi(widget.orgId).services(),
        builder: (context, groups, reload) {
          final q = _q.text.trim();
          bool hit(GoService s) => q.isEmpty || s.name.contains(q) || s.summary.contains(q);
          final shown = [
            for (final g in groups)
              if (g.services.any(hit)) g,
          ];
          return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
            AppSearchField(controller: _q, hint: gs('services_search'), onChanged: (_) => setState(() {})),
            const SizedBox(height: AppSpace.md),
            if (shown.isEmpty) AppEmpty(icon: Icons.room_service_outlined, title: gs('services_empty'), message: gs('services_empty_body')),
            for (final g in shown)
              GoSection(
                title: g.unitName,
                child: GovTileGrid(children: [
                  for (final s in g.services.where(hit))
                    GovTile(
                      icon: goCategoryIcon(s.category),
                      title: s.name,
                      description: s.summary.isEmpty ? null : s.summary,
                      number: s.slaDays,
                      numberLabel: s.slaDays == null ? null : gs('services_days'),
                      onTap: () => goPush(context, GoApplyPage(orgId: widget.orgId, serviceKey: s.key)),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

// ═════ the apply wizard (screen 2) ═════

class GoApplyPage extends StatefulWidget {
  const GoApplyPage({super.key, required this.orgId, required this.serviceKey});

  final int orgId;
  final String serviceKey;

  @override
  State<GoApplyPage> createState() => _GoApplyPageState();
}

class _GoApplyPageState extends State<GoApplyPage> {
  final Map<String, TextEditingController> _ctl = {};
  final Map<String, Map<String, dynamic>> _docs = {};
  bool _anonymous = false;
  bool _busy = false;
  bool _seeded = false;

  GoApi get _api => GoApi(widget.orgId);

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _seed(GoService s) {
    if (_seeded) return;
    _seeded = true;
    for (final f in s.fields) {
      _ctl[f.key] = TextEditingController();
    }
    for (final w in s.wallet) {
      final k = '${w['key'] ?? ''}';
      if (k.isNotEmpty) _docs[k] = w;
    }
  }

  Future<void> _attach(GoServiceDoc d) async {
    final url = await askText(context, title: '${gs('apply_attach')}: ${d.name}', hint: gs('apply_attach_hint'));
    if (url == null || url.trim().isEmpty) return;
    setState(() => _docs[d.key] = {'key': d.key, 'name_ar': d.name, 'url': url.trim()});
  }

  Future<void> _send(GoService s) async {
    setState(() => _busy = true);
    final answers = {for (final e in _ctl.entries) e.key: e.value.text.trim()};
    final r = await orgCall(() async {
      final draft = await _api.createRequest({
        'type_key': s.key,
        'answers': answers,
        'attachments': _docs.values.toList(),
        if (_anonymous) 'anonymous': true,
      });
      final done = await _api.submit(draft.id, code: draft.followCode);
      return (draft, done);
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return;
    final (draft, done) = r.data as (GoRequest, GoRequest);
    if (draft.followCode != null) {
      await showAppDialog<void>(
        context,
        title: gs('apply_code_title'),
        icon: Icons.key_rounded,
        body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SelectableText(draft.followCode!, textAlign: TextAlign.center, style: AppType.pageTitle(context)),
          const SizedBox(height: AppSpace.sm),
          Text(draft.followCodeNote ?? gs('apply_code_note'), style: AppType.body(context)),
        ]),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    showAppNotice('${gs('apply_done')} ${done.number ?? ''}');
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GoRequestPage(orgId: widget.orgId, requestId: done.id)));
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('apply_title'),
      child: GoLoader<GoService>(
        load: () => _api.service(widget.serviceKey),
        builder: (context, s, reload) {
          _seed(s);
          return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
            Text(s.name, style: AppType.pageTitle(context)),
            if (s.summary.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Text(s.summary, style: AppType.body(context)),
            ],
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              if (s.unitName != null) AppStatusBadge(label: s.unitName!, icon: Icons.account_tree_rounded, dense: true),
              if (s.slaDays != null) AppStatusBadge(label: '${s.slaDays} ${gs('services_days')}', icon: Icons.schedule_rounded, dense: true),
            ]),
            for (final h in s.holds) ...[
              const SizedBox(height: AppSpace.md),
              GoNotice(icon: Icons.block_rounded, tone: AppTone.danger, text: '${h.message ?? gs('hold_default')} — ${h.unitName ?? ''}'),
            ],
            if (s.steps.isNotEmpty)
              GoSection(
                title: gs('apply_path'),
                child: AppStatusPath(stops: [for (final l in s.steps) AppStatusStop(l)], reached: -1),
              ),
            GoSection(
              title: gs('apply_fields'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final f in s.fields) ...[
                  AppField(controller: _ctl[f.key]!, label: f.label, required: f.required, maxLines: f.multiline ? 4 : 1),
                  const SizedBox(height: AppSpace.sm),
                ],
                if (s.fields.isEmpty) GoQuiet(gs('apply_no_fields')),
              ]),
            ),
            if (s.documents.isNotEmpty)
              GoSection(
                title: gs('apply_documents'),
                child: Column(children: [
                  for (final d in s.documents)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.xs),
                      child: AppActionCard(
                        icon: _docs.containsKey(d.key) ? Icons.check_circle_rounded : Icons.attach_file_rounded,
                        title: d.name + (d.mandatory ? ' *' : ''),
                        subtitle: _docs.containsKey(d.key)
                            ? (_docs[d.key]!['wallet_id'] != null ? gs('apply_from_wallet') : gs('apply_attached'))
                            : gs('apply_attach'),
                        onTap: () => _attach(d),
                      ),
                    ),
                ]),
              ),
            if (s.anonymousAllowed)
              AppSwitchTile(
                title: gs('apply_anonymous'),
                subtitle: gs('apply_anonymous_sub'),
                value: _anonymous,
                onChanged: (v) => setState(() => _anonymous = v),
              ),
            const SizedBox(height: AppSpace.md),
            AppButtonRow(
              primary: AppButton(
                label: gs('apply_submit'),
                icon: Icons.send_rounded,
                busy: _busy,
                onPressed: s.canApply && s.holds.isEmpty ? () => _send(s) : null,
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// A one-line coloured notice (a hold, a banner, «المطلوب منك الآن»): icon + text, never colour alone.
class GoNotice extends StatelessWidget {
  const GoNotice({super.key, required this.icon, required this.text, this.tone = AppTone.info});

  final IconData icon;
  final String text;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.flat,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppStatusBadge(label: '', tone: tone, icon: icon, dense: true),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(text, style: AppType.bodyStrong(context))),
      ]),
    );
  }
}

// ═════ «طلباتي» (screen 3) ═════

class GoMyRequestsPage extends StatelessWidget {
  const GoMyRequestsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('zone_requests'),
      child: GoLoader<List<GoRequest>>(
        load: () => GoApi(orgId).mine(),
        builder: (context, items, reload) => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
          AppActionCard(icon: Icons.add_rounded, title: gs('services_new'), subtitle: gs('services_new_sub'), onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoServicesPage(orgId: orgId)));
            await reload();
          }),
          const SizedBox(height: AppSpace.md),
          if (items.isEmpty) GoQuiet(gs('zone_requests_empty')),
          for (final r in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: GoRequestTile(request: r, onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoRequestPage(orgId: orgId, requestId: r.id)));
                await reload();
              }),
            ),
        ]),
      ),
    );
  }
}

// ═════ the request page (screens 4 and 5) ═════

class GoRequestPage extends StatefulWidget {
  const GoRequestPage({super.key, required this.orgId, required this.requestId});

  final int orgId;
  final int requestId;

  @override
  State<GoRequestPage> createState() => _GoRequestPageState();
}

/// The actions that need a typed reason (REQ-R: every refusal, return and appeal is reasoned).
const _reasoned = {'reject', 'return', 'appeal', 'appeal_uphold', 'appeal_accept', 'head_reopen', 'break_glass'};

/// The order of the sticky bar; the last one present is the primary button.
const _order = [
  'note', 'reply', 'add_document', 'refer', 'assign', 'cancel', 'return', 'reject', 'appeal_uphold', 'head_reopen', //
  'appeal', 'reactivate', 'resubmit', 'receive', 'advance', 'approve', 'appeal_accept', 'complete', 'submit',
];

class _GoRequestPageState extends State<GoRequestPage> {
  final _key = GlobalKey<GoLoaderState<GoRequest>>();

  GoApi get _api => GoApi(widget.orgId);

  Future<void> _run(Future<dynamic> Function() fn) async {
    final r = await orgCall(fn, ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _act(GoRequest q, String a) async {
    if (a == 'submit') return _run(() => _api.submit(q.id));
    if (a == 'refer') return _refer(q);
    if (a == 'assign') {
      final p = await pickGovPerson(context, widget.orgId, title: gs('act_assign'));
      if (p == null) return;
      return _run(() => _api.act(q.id, 'assign', {'user_id': p.id}));
    }
    if (a == 'reply' || a == 'note') {
      final t = await askText(context, title: gs('act_$a'), multiline: true);
      if (t == null || t.isEmpty) return;
      return _run(() => _api.act(q.id, a, {'text': t}));
    }
    if (a == 'add_document') {
      final url = await askText(context, title: gs('act_add_document'), hint: gs('apply_attach_hint'));
      if (url == null || url.isEmpty) return;
      return _run(() => _api.act(q.id, a, {
            'files': [
              {'key': 'extra', 'url': url},
            ],
          }));
    }
    if (a == 'complete' && q.category == 'complaint') {
      final t = await askText(context, title: gs('act_final_reply'), multiline: true);
      if (t == null || t.isEmpty) return;
      return _run(() => _api.act(q.id, a, {'reply': t}));
    }
    if (a == 'return') {
      final t = await askText(context, title: gs('act_return_items'), hint: gs('act_return_hint'), multiline: true);
      if (t == null || t.isEmpty) return;
      final items = [for (final l in t.split('\n')) if (l.trim().isNotEmpty) l.trim()];
      return _run(() => _api.act(q.id, a, {'items': items, 'reason': t}));
    }
    if (_reasoned.contains(a)) {
      final t = await askText(context, title: gs('act_$a'), hint: gs('act_reason_hint'), multiline: true);
      if (t == null || t.isEmpty) return;
      return _run(() => _api.act(q.id, a, {'reason': t}));
    }
    if (a == 'cancel' && !await confirm(context, message: gs('act_cancel_confirm'), danger: true)) return;
    return _run(() => _api.act(q.id, a));
  }

  Future<void> _refer(GoRequest q) async {
    final s = await GoApi(widget.orgId).structure();
    if (!mounted) return;
    final units = [for (final b in s.bands) ...b.units.where((u) => u.id != q.unitId)];
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _ReferSheet(units: units));
    if (body == null) return;
    await _run(() => _api.refer(q.id, body));
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('req_title'),
      child: GoLoader<GoRequest>(
        key: _key,
        load: () => _api.request(widget.requestId),
        builder: (context, q, reload) {
          final acts = [for (final a in _order) if (q.can(a)) a];
          return Column(children: [
            if (q.isStaff && q.status == 'awaiting_council') GoMemoStrip(orgId: widget.orgId, requestId: q.id, onDone: reload),
            Expanded(child: GoRequestBody(request: q, onReferral: (rf, op) => _run(() => _api.referralOp(q.id, rf.id, op)), onLine: (ln, st) => _run(() => _api.setClearance(q.id, ln.id, st)))),
            if (acts.isNotEmpty)
              DecoratedBox(
                decoration: BoxDecoration(color: context.colors.surface, boxShadow: AppElevation.of(context, 2)),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: AppButtonRow(
                      primary: AppButton(label: gs('act_${acts.last}'), onPressed: () => _act(q, acts.last)),
                      secondary: [
                        for (final a in acts.take(acts.length - 1))
                          AppButton(
                            label: gs('act_$a'),
                            variant: a == 'reject' || a == 'cancel' ? AppButtonVariant.danger : AppButtonVariant.secondary,
                            size: AppButtonSize.sm,
                            onPressed: () => _act(q, a),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// The request page's body as plain values (the layout harness renders it): header, «المطلوب منك الآن», the path,
/// the answers, documents, referrals and clearance (staff), the timeline.
class GoRequestBody extends StatelessWidget {
  const GoRequestBody({super.key, required this.request, this.onReferral, this.onLine});

  final GoRequest request;
  final void Function(GoReferral referral, String op)? onReferral;
  final void Function(GoClearanceLine line, String status)? onLine;

  @override
  Widget build(BuildContext context) {
    final q = request;
    final c = context.colors;
    final cur = q.path.indexWhere((s) => s.state == 'current');
    final reached = cur >= 0 ? cur : (q.path.every((s) => s.state == 'done') && q.path.isNotEmpty ? q.path.length - 1 : -1);
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      Text(q.typeName, style: AppType.pageTitle(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        GovStatusChip(label: q.statusAr.isEmpty ? q.status : q.statusAr, category: q.chipCategory, overdueLabel: q.overdue ? gs('req_overdue') : null),
        if (q.number != null) AppStatusBadge(label: q.number!, icon: Icons.tag_rounded, dense: true),
        if (q.unitName != null) AppStatusBadge(label: q.unitName!, icon: Icons.account_tree_rounded, dense: true),
        if (q.anonymous) AppStatusBadge(label: gs('req_anonymous'), icon: Icons.visibility_off_rounded, dense: true),
      ]),
      if (q.holder != null && q.holder!.text.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Text('${gs('req_with')} ${q.holder!.text}', style: AppType.body(context).copyWith(color: c.textMedium)),
      ],
      if (q.dueOn != null) Text('${gs('req_due')} ${goDate(q.dueOn)}', style: AppType.body(context).copyWith(color: c.textMedium)),
      if (q.requiredNow != null) ...[
        const SizedBox(height: AppSpace.md),
        GoNotice(icon: Icons.flag_rounded, tone: AppTone.warning, text: '${gs('req_required_now')}: ${q.requiredNow}'),
      ],
      if (q.returned.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        GoNotice(icon: Icons.assignment_return_rounded, tone: AppTone.warning, text: q.returned.join('، ')),
      ],
      if (q.bannerAr != null) ...[
        const SizedBox(height: AppSpace.sm),
        GoNotice(icon: Icons.person_search_rounded, tone: AppTone.warning, text: q.bannerAr!),
      ],
      if (q.flagAr != null) ...[
        const SizedBox(height: AppSpace.sm),
        GoNotice(icon: Icons.outlined_flag_rounded, tone: AppTone.danger, text: q.flagAr!),
      ],
      if (q.path.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.lg),
          child: GoSection(title: gs('apply_path'), child: AppStatusPath(stops: [for (final s in q.path) AppStatusStop(s.label)], reached: reached)),
        ),
      if (q.isStaff && q.applicantName != null)
        GoSection(title: gs('req_applicant'), child: Text(q.applicantName!, style: AppType.bodyStrong(context))),
      if (q.answers.isNotEmpty)
        GoSection(
          title: gs('req_answers'),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final e in q.answers.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: Text('${e.key}: ${e.value ?? ''}', style: AppType.body(context)),
                ),
            ]),
          ),
        ),
      if (q.documents.isNotEmpty)
        GoSection(
          title: gs('apply_documents'),
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final d in q.documents) AppStatusBadge(label: '${d['name_ar'] ?? d['key'] ?? ''}', icon: Icons.attach_file_rounded),
          ]),
        ),
      if (q.referrals.isNotEmpty)
        GoSection(
          title: gs('req_referrals'),
          child: Column(children: [
            for (final rf in q.referrals)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text([gs('ref_${rf.purpose}'), if ((rf.targetName ?? '').isNotEmpty) rf.targetName!].join(' — '), style: AppType.bodyStrong(context)),
                    Text(gs('ref_status_${rf.status}'), style: AppType.body(context).copyWith(color: c.textMedium)),
                    if (rf.reply != null) Text(rf.reply!, style: AppType.body(context)),
                    if (rf.open && onReferral != null)
                      AppButtonRow(
                        primary: AppButton(label: gs(rf.status == 'sent' ? 'ref_receive' : 'ref_answer'), size: AppButtonSize.sm, onPressed: () => onReferral!(rf, rf.status == 'sent' ? 'receive' : 'answer')),
                        secondary: [AppButton(label: gs('ref_recall'), size: AppButtonSize.sm, variant: AppButtonVariant.ghost, onPressed: () => onReferral!(rf, 'recall'))],
                      ),
                  ]),
                ),
              ),
          ]),
        ),
      if (q.clearance.isNotEmpty)
        GoSection(
          title: gs('req_clearance'),
          child: Column(children: [
            for (final ln in q.clearance)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppCard(
                  child: Row(children: [
                    Expanded(child: Text(ln.unitName ?? ln.template ?? '', style: AppType.bodyStrong(context))),
                    GovStatusChip(
                      label: gs('line_${ln.status}') + (ln.auto ? ' · ${gs('line_auto')}' : ''),
                      category: ln.status == 'cleared' ? GovChipCategory.positive : (ln.status == 'has_dues' ? GovChipCategory.negative : GovChipCategory.withUnit),
                    ),
                    if (ln.status != 'cleared' && !ln.auto && onLine != null)
                      AppIconButton(icon: Icons.check_rounded, tooltip: gs('line_clear'), onPressed: () => onLine!(ln, 'cleared')),
                  ]),
                ),
              ),
          ]),
        ),
      GoSection(
        title: gs('req_timeline'),
        child: q.timeline.isEmpty
            ? GoQuiet(gs('req_timeline_empty'))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final e in q.timeline.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(e.internal ? Icons.lock_outline_rounded : Icons.circle, size: AppIconSize.sm, color: e.internal ? c.textMedium : c.primary),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.text, style: AppType.body(context)),
                          Text([e.actor ?? '', goDate(e.at)].where((x) => x.isNotEmpty).join(' · '), style: AppType.meta(context)),
                        ]),
                      ),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}

/// The referral sheet (A2 §4.3): purpose, target unit (or an external body with its outgoing number), instruction.
class _ReferSheet extends StatefulWidget {
  const _ReferSheet({required this.units});

  final List<GoUnit> units;

  @override
  State<_ReferSheet> createState() => _ReferSheetState();
}

class _ReferSheetState extends State<_ReferSheet> {
  String _purpose = 'for_opinion';
  int? _unit;
  final _ins = TextEditingController();
  final _ext = TextEditingController();
  final _out = TextEditingController();

  @override
  void dispose() {
    _ins.dispose();
    _ext.dispose();
    _out.dispose();
    super.dispose();
  }

  bool get _external => _purpose == 'for_external';
  bool get _council => _purpose == 'for_council';

  @override
  Widget build(BuildContext context) {
    final ok = _external ? _ext.text.trim().isNotEmpty && _out.text.trim().isNotEmpty : _unit != null;
    final targets = [for (final u in widget.units) if (u.isCouncil == _council) u];
    return AppSheetContent(
      title: gs('act_refer'),
      children: [
        AppDropdown<String>(
          value: _purpose,
          decoration: InputDecoration(labelText: gs('ref_purpose')),
          items: [
            for (final p in const ['for_opinion', 'for_action', 'for_information', 'for_external', 'for_council'])
              DropdownMenuItem(value: p, child: Text(gs('ref_$p'))),
          ],
          onChanged: (v) => setState(() {
            _purpose = v ?? _purpose;
            _unit = null;
          }),
        ),
        const SizedBox(height: AppSpace.sm),
        if (!_external)
          AppDropdown<int>(
            value: _unit,
            decoration: InputDecoration(labelText: gs(_council ? 'ref_council' : 'ref_target')),
            items: [for (final u in targets) DropdownMenuItem(value: u.id, child: Text(u.name))],
            onChanged: (v) => setState(() => _unit = v),
          ),
        if (_external) ...[
          AppField(controller: _ext, label: gs('ref_external_name'), required: true, onChanged: (_) => setState(() {})),
          const SizedBox(height: AppSpace.sm),
          AppField(controller: _out, label: gs('ref_outgoing_no'), required: true, onChanged: (_) => setState(() {})),
        ],
        const SizedBox(height: AppSpace.sm),
        AppField(controller: _ins, label: gs('ref_instruction'), maxLines: 3),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton(
            label: gs('ref_send'),
            onPressed: ok
                ? () => Navigator.of(context).pop(<String, dynamic>{
                      'purpose': _purpose,
                      'target_dept_id': ?_unit,
                      if (_external) 'target_name': _ext.text.trim(),
                      if (_external) 'outgoing_no': _out.text.trim(),
                      if (_external) 'expected_on': DateTime.now().add(const Duration(days: 14)).toIso8601String().substring(0, 10),
                      if (_ins.text.trim().isNotEmpty) 'instruction': _ins.text.trim(),
                    })
                : null,
          ),
        ),
      ],
    );
  }
}
