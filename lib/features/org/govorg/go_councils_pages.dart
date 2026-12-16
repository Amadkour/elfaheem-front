// lib/features/org/govorg/go_councils_pages.dart — gov-org Phase 3 screens (A1 delegation and councils, A2 memo and
// correspondence; D-2540 – D-2551): delegations given / received, the councils list, one council, one sitting
// (agenda, attendance and quorum, decisions, minutes), the memo strip on a request and the correspondence registers.
// The server decides who may do what (`can_create`, `can_manage`, `is_chair`); the screens only hide what it refuses.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, confirm;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_api.dart';
import 'go_common.dart';
import 'go_council_models.dart';
import 'go_models.dart';
import 'go_requests_pages.dart' show goDate;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

GovChipCategory _delegationChip(String s) => switch (s) {
      'active' => GovChipCategory.positive,
      'scheduled' => GovChipCategory.withUnit,
      'suspended' => GovChipCategory.withOther,
      _ => GovChipCategory.inactive,
    };

GovChipCategory _phaseChip(String p) => switch (p) {
      'draft' => GovChipCategory.inactive,
      'agenda_approved' || 'open' => GovChipCategory.withUnit,
      'closed' || 'minutes_signed' => GovChipCategory.withOther,
      _ => GovChipCategory.positive,
    };

// ═════ delegations (GOV-AC8 – AC10) ═════

class GoDelegationsPage extends StatefulWidget {
  const GoDelegationsPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoDelegationsPage> createState() => _GoDelegationsPageState();
}

class _GoDelegationsPageState extends State<GoDelegationsPage> {
  final _key = GlobalKey<GoLoaderState<GoDelegations>>();

  GoApi get _api => GoApi(widget.orgId);

  Future<void> _new() async {
    final s = await _api.structure();
    if (!mounted) return;
    final units = [for (final b in s.bands) ...b.units.where((u) => !u.isCouncil)];
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _DelegateSheet(orgId: widget.orgId, units: units));
    if (body == null) return;
    final r = await orgCall(() => _api.delegate(body), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _revoke(GoDelegation d) async {
    if (!await confirm(context, message: gs('dlg_revoke_confirm'), danger: true)) return;
    final r = await orgCall(() => _api.revokeDelegation(d.id), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('dlg_title'),
      child: GoLoader<GoDelegations>(
        key: _key,
        load: () => _api.delegations(),
        builder: (context, d, _) => GoDelegationsBody(data: d, onNew: d.canCreate ? _new : null, onRevoke: _revoke),
      ),
    );
  }
}

/// The delegations page as plain values (the layout harness renders it).
class GoDelegationsBody extends StatelessWidget {
  const GoDelegationsBody({super.key, required this.data, this.onNew, this.onRevoke});

  final GoDelegations data;
  final VoidCallback? onNew;
  final void Function(GoDelegation d)? onRevoke;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      if (onNew != null) ...[
        AppButton(label: gs('dlg_new'), icon: Icons.add_rounded, onPressed: onNew),
        const SizedBox(height: AppSpace.md),
      ],
      GoSection(
        title: gs('dlg_received'),
        child: data.received.isEmpty
            ? GoQuiet(gs('dlg_received_empty'))
            : Column(children: [for (final x in data.received) GoDelegationCard(delegation: x, received: true)]),
      ),
      GoSection(
        title: gs('dlg_given'),
        child: data.given.isEmpty
            ? GoQuiet(gs('dlg_given_empty'))
            : Column(children: [
                for (final x in data.given) GoDelegationCard(delegation: x, onRevoke: x.live && onRevoke != null ? () => onRevoke!(x) : null),
              ]),
      ),
    ]);
  }
}

class GoDelegationCard extends StatelessWidget {
  const GoDelegationCard({super.key, required this.delegation, this.received = false, this.onRevoke});

  final GoDelegation delegation;
  final bool received;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final d = delegation;
    final c = context.colors;
    final who = received ? '${gs('dlg_from')} ${d.fromTitle}${d.fromName.isEmpty ? '' : ' (${d.fromName})'}' : '${gs('dlg_to')} ${d.toName}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(d.unitName, style: AppType.section(context)),
            GovStatusChip(label: d.statusAr.isEmpty ? d.status : d.statusAr, category: _delegationChip(d.status)),
          ]),
          const SizedBox(height: AppSpace.xs),
          Text(who, style: AppType.body(context)),
          Text('${gs('dlg_until')} ${goDate(d.endsOn)}${d.decisionNo == null ? '' : ' · ${gs('dlg_decision')} ${d.decisionNo}'}',
              style: AppType.meta(context).copyWith(color: c.textMedium)),
          if (received && d.live && d.band.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            AppCard(
              variant: AppCardVariant.tint,
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Text(d.band, style: AppType.meta(context)),
            ),
          ],
          if (onRevoke != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(label: gs('dlg_revoke'), variant: AppButtonVariant.link, onPressed: onRevoke),
            ),
        ]),
      ),
    );
  }
}

class _DelegateSheet extends StatefulWidget {
  const _DelegateSheet({required this.orgId, required this.units});

  final int orgId;
  final List<GoUnit> units;

  @override
  State<_DelegateSheet> createState() => _DelegateSheetState();
}

class _DelegateSheetState extends State<_DelegateSheet> {
  int? _unit;
  ({int id, String name})? _to;
  DateTime? _end;
  final _reason = TextEditingController();
  final _decision = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    _decision.dispose();
    super.dispose();
  }

  String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  @override
  Widget build(BuildContext context) {
    final ok = _unit != null && _to != null && _end != null;
    return AppSheetContent(
      title: gs('dlg_new'),
      children: [
        AppDropdown<int>(
          value: _unit,
          decoration: InputDecoration(labelText: gs('dlg_unit')),
          items: [for (final u in widget.units) DropdownMenuItem(value: u.id, child: Text(u.name))],
          onChanged: (v) => setState(() => _unit = v),
        ),
        _gap,
        AppButton(
          label: _to == null ? gs('dlg_pick_person') : '${gs('dlg_to')} ${_to!.name}',
          variant: AppButtonVariant.secondary,
          icon: Icons.person_search_rounded,
          onPressed: () async {
            final p = await pickGovPerson(context, widget.orgId, title: gs('dlg_pick_person'));
            if (p != null) setState(() => _to = (id: p.id, name: p.name));
          },
        ),
        _gap,
        AppButton(
          label: _end == null ? gs('dlg_pick_end') : '${gs('dlg_until')} ${goDate(_iso(_end!))}',
          variant: AppButtonVariant.secondary,
          icon: Icons.event_rounded,
          onPressed: () async {
            final now = DateTime.now();
            final d = await showDatePicker(context: context, firstDate: now, lastDate: DateTime(now.year + 5), initialDate: now.add(const Duration(days: 30)));
            if (d != null) setState(() => _end = d);
          },
        ),
        _gap,
        AppField(controller: _decision, label: gs('dlg_decision')),
        _gap,
        AppField(controller: _reason, label: gs('dlg_reason'), maxLines: 2),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton(
            label: gs('dlg_save'),
            onPressed: ok
                ? () => Navigator.of(context).pop(<String, dynamic>{
                      'dept_id': _unit,
                      'to_user_id': _to!.id,
                      'ends_on': _iso(_end!),
                      if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
                      if (_decision.text.trim().isNotEmpty) 'decision_no': _decision.text.trim(),
                    })
                : null,
          ),
        ),
      ],
    );
  }
}

// ═════ councils ═════

class GoCouncilsPage extends StatelessWidget {
  const GoCouncilsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('cn_title'),
      child: GoLoader<List<GoCouncilRef>>(
        load: () => GoApi(orgId).councils(),
        builder: (context, list, _) => ListView(padding: _pad, children: [
          if (list.isEmpty) GoQuiet(gs('cn_empty')),
          GovTileGrid(children: [
            for (final c in list)
              GovTile(
                icon: c.level == 'committee' ? Icons.groups_rounded : Icons.gavel_rounded,
                title: c.name,
                description: countText(c.members, ar1: 'عضو واحد', ar2: 'عضوان', arFew: 'أعضاء', arMany: 'عضوًا', en1: 'member', en: 'members'),
                onTap: () => goPush(context, GoCouncilPage(orgId: orgId, councilId: c.id)),
              ),
          ]),
        ]),
      ),
    );
  }
}

class GoCouncilPage extends StatefulWidget {
  const GoCouncilPage({super.key, required this.orgId, required this.councilId});

  final int orgId;
  final int councilId;

  @override
  State<GoCouncilPage> createState() => _GoCouncilPageState();
}

class _GoCouncilPageState extends State<GoCouncilPage> {
  final _key = GlobalKey<GoLoaderState<GoCouncil>>();

  Future<void> _open(int sessionId) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoSessionPage(orgId: widget.orgId, sessionId: sessionId)));
    await _key.currentState?.reload();
  }

  Future<void> _new() async {
    final r = await orgCall(() => GoApi(widget.orgId).newSession(widget.councilId));
    final s = r.data;
    if (s is GoSession) await _open(s.id);
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('cn_title'),
      child: GoLoader<GoCouncil>(
        key: _key,
        load: () => GoApi(widget.orgId).council(widget.councilId),
        builder: (context, c, _) => GoCouncilBody(council: c, onSession: _open, onNew: c.ref.canManage ? _new : null),
      ),
    );
  }
}

/// One council as plain values: its name and chair, the minutes follow-up (GOV-AC16) and the sittings.
class GoCouncilBody extends StatelessWidget {
  const GoCouncilBody({super.key, required this.council, this.onSession, this.onNew});

  final GoCouncil council;
  final void Function(int sessionId)? onSession;
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    final c = council;
    final tone = context.colors;
    return ListView(padding: _pad, children: [
      Text(c.ref.name, style: AppType.section(context)),
      if (c.chairName.isNotEmpty) Text('${gs('cn_chair')}: ${c.chairName}', style: AppType.body(context).copyWith(color: tone.textMedium)),
      const SizedBox(height: AppSpace.md),
      if (c.followups.isNotEmpty)
        GoSection(
          title: gs('cn_followups'),
          child: Column(children: [
            for (final f in c.followups)
              GovTile(
                icon: Icons.outgoing_mail,
                title: f.task,
                description: '${f.overdue ? '${gs('req_overdue')} · ' : ''}${gs('cn_due')} ${goDate(f.dueOn)}',
                onTap: onSession == null ? null : () => onSession!(f.sessionId),
              ),
          ]),
        ),
      if (onNew != null) ...[
        AppButton(label: gs('cn_new_session'), icon: Icons.add_rounded, onPressed: onNew),
        const SizedBox(height: AppSpace.md),
      ],
      GoSection(
        title: gs('cn_sessions'),
        child: c.sessions.isEmpty
            ? GoQuiet(gs('cn_sessions_empty'))
            : Column(children: [
                for (final s in c.sessions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: GovTile(
                      icon: Icons.event_note_rounded,
                      title: s.title,
                      // the phase goes in the line, not the chip: the tile's chip slot is half a row at 320 px
                      description: [gs('ph_${s.phase}'), if (s.scheduledAt != null) goDate(s.scheduledAt)].join(' · '),
                      onTap: onSession == null ? null : () => onSession!(s.id),
                    ),
                  ),
              ]),
      ),
    ]);
  }
}

// ═════ one sitting ═════

class GoSessionPage extends StatefulWidget {
  const GoSessionPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  State<GoSessionPage> createState() => _GoSessionPageState();
}

class _GoSessionPageState extends State<GoSessionPage> {
  final _key = GlobalKey<GoLoaderState<GoSession>>();

  GoApi get _api => GoApi(widget.orgId);

  Future<void> _run(Future<dynamic> Function() fn) async {
    final r = await orgCall(fn, ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _op(GoSession s, String op) async {
    if (op == 'sign-minutes' && !await confirm(context, message: gs('ss_sign_confirm'))) return;
    await _run(() => _api.sessionOp(s.id, op));
  }

  Future<void> _add(GoSession s) async {
    final t = await askText(context, title: gs('ss_add_item'), hint: gs('ss_item_hint'), multiline: true);
    if (t == null || t.isEmpty) return;
    await _run(() => _api.addAgenda(s.id, t));
  }

  Future<void> _decide(GoSession s, GoAgendaItem i) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _DecideSheet(item: i));
    if (body == null) return;
    await _run(() => _api.decideItem(i.id, body));
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('ss_title'),
      child: GoLoader<GoSession>(
        key: _key,
        load: () => _api.session(widget.sessionId),
        builder: (context, s, _) => GoSessionBody(
          session: s,
          onOp: s.canManage ? (op) => _op(s, op) : null,
          onAdd: s.canManage && s.phase == 'draft' ? () => _add(s) : null,
          onAttend: s.canManage && (s.phase == 'agenda_approved' || s.phase == 'open')
              ? (uid, present) => _run(() => _api.attendance(s.id, {uid: present ? 'present' : 'absent'}))
              : null,
          onDecide: s.canManage && s.phase == 'open' ? (i) => _decide(s, i) : null,
        ),
      ),
    );
  }
}

/// One sitting as plain values: phase, quorum, the next step, the agenda with decisions and «لا يحضر هذا الموضوع»,
/// and the attendance list.
class GoSessionBody extends StatelessWidget {
  const GoSessionBody({super.key, required this.session, this.onOp, this.onAdd, this.onAttend, this.onDecide});

  final GoSession session;
  final void Function(String op)? onOp;
  final VoidCallback? onAdd;
  final void Function(int userId, bool present)? onAttend;
  final void Function(GoAgendaItem item)? onDecide;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final c = context.colors;
    final q = s.quorum;
    final next = s.nextOp;
    return ListView(padding: _pad, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(s.title, style: AppType.section(context)),
        GovStatusChip(label: gs('ph_${s.phase}'), category: _phaseChip(s.phase)),
      ]),
      if (s.place != null) Text(s.place!, style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.md),
      AppCard(
        variant: q.met ? AppCardVariant.tint : AppCardVariant.flat,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(children: [
          Icon(q.met ? Icons.check_circle_rounded : Icons.groups_rounded, color: q.met ? c.success : c.textMedium, size: AppIconSize.md),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              '${gs('ss_quorum')}: ${q.present} / ${q.members} — ${gs('ss_needed')} ${q.needed}',
              style: AppType.body(context),
            ),
          ),
        ]),
      ),
      if (onOp != null && next != null) ...[
        const SizedBox(height: AppSpace.sm),
        AppButton(label: gs('op_$next'), onPressed: next == 'open' && !q.met ? null : () => onOp!(next)),
        if (next == 'open' && !q.met) Text(gs('ss_quorum_missing'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
      const SizedBox(height: AppSpace.lg),
      GoSection(
        title: gs('ss_agenda'),
        trailing: onAdd == null ? null : AppButton(label: gs('ss_add_item'), variant: AppButtonVariant.link, onPressed: onAdd),
        child: s.items.isEmpty
            ? GoQuiet(gs('ss_agenda_empty'))
            : Column(children: [for (final i in s.items) _ItemCard(session: s, item: i, onDecide: onDecide)]),
      ),
      GoSection(
        title: gs('ss_members'),
        child: Column(children: [
          for (final m in s.members)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: onAttend == null
                  ? Row(children: [
                      Expanded(child: Text(m.name, style: AppType.body(context))),
                      if (m.attendance != null) AppStatusBadge(label: gs('att_${m.attendance}'), tone: m.present ? AppTone.success : AppTone.neutral, dense: true),
                    ])
                  : AppSwitchTile(
                      title: m.name,
                      subtitle: m.rank == null ? null : gs('rank_${m.rank}'),
                      value: m.present,
                      onChanged: (v) => onAttend!(m.userId, v),
                    ),
            ),
        ]),
      ),
    ]);
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.session, required this.item, this.onDecide});

  final GoSession session;
  final GoAgendaItem item;
  final void Function(GoAgendaItem item)? onDecide;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final c = context.colors;
    final d = i.decision;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${i.order}. ${i.summary}', style: AppType.bodyStrong(context)),
          if (i.source == 'memo') Text(gs('ss_from_request'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          if (i.notAttending.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              '${gs('ss_not_attending')}: ${[for (final u in i.notAttending) session.nameOf(u)].join('، ')}',
              style: AppType.meta(context).copyWith(color: c.textMedium),
            ),
          ],
          if (d != null) ...[
            const SizedBox(height: AppSpace.xs),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              AppStatusBadge(label: '${gs('ss_decision')} ${d.number}', tone: AppTone.brand, dense: true),
              AppStatusBadge(label: d.outcomeAr, tone: d.outcome == 'rejected' ? AppTone.danger : AppTone.success, dense: true),
            ]),
            const SizedBox(height: AppSpace.xs),
            Text(d.text, style: AppType.body(context)),
            Text('${gs('ss_for')} ${d.votesFor} · ${gs('ss_against')} ${d.votesAgainst} · ${gs('ss_abstain')} ${d.votesAbstain}',
                style: AppType.meta(context).copyWith(color: c.textMedium)),
          ] else if (onDecide != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(label: gs('ss_decide'), variant: AppButtonVariant.secondary, size: AppButtonSize.sm, onPressed: () => onDecide!(i)),
            ),
        ]),
      ),
    );
  }
}

class _DecideSheet extends StatefulWidget {
  const _DecideSheet({required this.item});

  final GoAgendaItem item;

  @override
  State<_DecideSheet> createState() => _DecideSheetState();
}

class _DecideSheetState extends State<_DecideSheet> {
  final _for = TextEditingController();
  final _against = TextEditingController();
  final _abstain = TextEditingController();
  final _text = TextEditingController();
  String _outcome = 'votes';
  String? _chair;

  @override
  void dispose() {
    for (final c in [_for, _against, _abstain, _text]) {
      c.dispose();
    }
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final byVotes = _outcome == 'votes';
    final tie = byVotes && _n(_for) == _n(_against);
    final ok = !byVotes || !tie || _chair != null;
    return AppSheetContent(
      title: gs('ss_decide'),
      subtitle: widget.item.summary,
      children: [
        AppDropdown<String>(
          value: _outcome,
          decoration: InputDecoration(labelText: gs('ss_outcome')),
          items: [
            for (final o in const ['votes', 'deferred', 'noted', 'referred_to_committee']) DropdownMenuItem(value: o, child: Text(gs('out_$o'))),
          ],
          onChanged: (v) => setState(() => _outcome = v ?? _outcome),
        ),
        if (byVotes) ...[
          _gap,
          Text('${gs('ss_eligible')}: ${widget.item.eligible}', style: AppType.meta(context)),
          _gap,
          AppField(controller: _for, label: gs('ss_for'), keyboard: TextInputType.number, onChanged: (_) => setState(() {})),
          _gap,
          AppField(controller: _against, label: gs('ss_against'), keyboard: TextInputType.number, onChanged: (_) => setState(() {})),
          _gap,
          AppField(controller: _abstain, label: gs('ss_abstain'), keyboard: TextInputType.number),
          if (tie) ...[
            _gap,
            AppDropdown<String>(
              value: _chair,
              decoration: InputDecoration(labelText: gs('ss_chair_vote')),
              items: [for (final v in const ['for', 'against']) DropdownMenuItem(value: v, child: Text(gs('ss_$v')))],
              onChanged: (v) => setState(() => _chair = v),
            ),
          ],
        ],
        _gap,
        AppField(controller: _text, label: gs('ss_decision_text'), maxLines: 3),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton(
            label: gs('ss_record'),
            onPressed: ok
                ? () => Navigator.of(context).pop(<String, dynamic>{
                      if (!byVotes) 'outcome': _outcome,
                      'votes_for': _n(_for),
                      'votes_against': _n(_against),
                      'votes_abstain': _n(_abstain),
                      if (tie) 'chair_vote': _chair,
                      if (_text.text.trim().isNotEmpty) 'text': _text.text.trim(),
                    })
                : null,
          ),
        ),
      ],
    );
  }
}

// ═════ the memo on a request (REQ-AC8) ═════

/// Shown on a request awaiting the council: the memo and, while it is a draft, «اعتماد المذكرة» (the server allows
/// only the sending unit's head).
class GoMemoStrip extends StatelessWidget {
  const GoMemoStrip({super.key, required this.orgId, required this.requestId, this.onDone});

  final int orgId;
  final int requestId;
  final Future<void> Function()? onDone;

  @override
  Widget build(BuildContext context) {
    return GoLoader<List<GoMemo>>(
      load: () => GoApi(orgId).memos(requestId),
      builder: (context, memos, reload) {
        if (memos.isEmpty) return const SizedBox.shrink();
        final m = memos.last;
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, 0),
          child: AppCard(
            variant: AppCardVariant.tint,
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              const Icon(Icons.gavel_rounded, size: AppIconSize.md),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text('${gs('memo_${m.status}')} — ${m.text.split('\n').first}', style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
              if (m.status == 'draft')
                AppButton(
                  label: gs('memo_approve'),
                  size: AppButtonSize.sm,
                  onPressed: () async {
                    final r = await orgCall(() => GoApi(orgId).approveMemo(m.id), ok: gs('saved'));
                    if (!r.ok) return;
                    await reload();
                    await onDone?.call();
                  },
                ),
            ]),
          ),
        );
      },
    );
  }
}

// ═════ correspondence (A2) ═════

class GoCorrespondencePage extends StatefulWidget {
  const GoCorrespondencePage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoCorrespondencePage> createState() => _GoCorrespondencePageState();
}

class _GoCorrespondencePageState extends State<GoCorrespondencePage> {
  final _key = GlobalKey<GoLoaderState<(List<GoLetter>, List<GoUnit>)>>();
  final _q = TextEditingController();
  String? _dir;

  GoApi get _api => GoApi(widget.orgId);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _new(List<GoUnit> units) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, (ctx) => _LetterSheet(units: units));
    if (body == null) return;
    final r = await orgCall(() => _api.registerLetter(body), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  Future<void> _actions(GoLetter l) async {
    final op = await showAppSheet<String>(
      context,
      (ctx) => AppSheetContent(title: l.number, subtitle: l.subject, children: [
        for (final o in const ['circulate', 'read', 'archive'])
          ListTile(title: Text(gs('corr_$o')), onTap: () => Navigator.of(ctx).pop(o)),
      ]),
    );
    if (op == null || !mounted) return;
    Map<String, dynamic> body = const {};
    if (op == 'circulate') {
      final p = await pickGovPerson(context, widget.orgId, title: gs('corr_circulate'));
      if (p == null) return;
      body = {'user_ids': [p.id]};
    } else if (op == 'archive') {
      if (!mounted) return;
      final ref = await askText(context, title: gs('corr_archive'), hint: gs('corr_archive_ref'));
      if (ref == null) return;
      body = {'ref': ?(ref.isEmpty ? null : ref)};
    }
    final r = await orgCall(() => _api.letterOp(l.id, op, body), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('corr_title'),
      child: GoLoader<(List<GoLetter>, List<GoUnit>)>(
        key: _key,
        load: () async => (await _api.letters(direction: _dir, q: _q.text.trim()), (await _api.me()).units),
        builder: (context, d, reload) {
          final (letters, units) = d;
          return ListView(padding: _pad, children: [
            if (units.isNotEmpty) ...[
              AppButton(label: gs('corr_new'), icon: Icons.add_rounded, onPressed: () => _new(units)),
              const SizedBox(height: AppSpace.md),
            ],
            AppSearchField(controller: _q, hint: gs('corr_search'), onChanged: (_) => reload()),
            _gap,
            AppDropdown<String?>(
              value: _dir,
              decoration: InputDecoration(labelText: gs('corr_direction')),
              items: [for (final x in const [null, 'in', 'out']) DropdownMenuItem(value: x, child: Text(gs('corr_dir_${x ?? 'all'}')))],
              onChanged: (v) {
                setState(() => _dir = v);
                reload();
              },
            ),
            const SizedBox(height: AppSpace.md),
            if (letters.isEmpty) GoQuiet(gs('corr_empty')),
            for (final l in letters) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: GoLetterTile(letter: l, onTap: () => _actions(l))),
          ]);
        },
      ),
    );
  }
}

class GoLetterTile extends StatelessWidget {
  const GoLetterTile({super.key, required this.letter, this.onTap});

  final GoLetter letter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = letter;
    final parts = [l.number, goDate(l.datedOn), if (l.party != null) l.party!, if (l.circulated > 0) '${gs('corr_read')} ${l.read}/${l.circulated}'];
    return GovTile(
      icon: l.direction == 'in' ? Icons.move_to_inbox_rounded : Icons.outbox_rounded,
      title: l.subject,
      description: parts.join(' · '),
      chip: GovStatusChip(label: gs('corr_st_${l.status}'), category: l.status == 'archived' ? GovChipCategory.inactive : GovChipCategory.withUnit),
      onTap: onTap,
    );
  }
}

class _LetterSheet extends StatefulWidget {
  const _LetterSheet({required this.units});

  final List<GoUnit> units;

  @override
  State<_LetterSheet> createState() => _LetterSheetState();
}

class _LetterSheetState extends State<_LetterSheet> {
  String _dir = 'in';
  late int _unit = widget.units.first.id;
  final _subject = TextEditingController();
  final _party = TextEditingController();
  final _ref = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _party.dispose();
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: gs('corr_new'),
      children: [
        AppDropdown<String>(
          value: _dir,
          decoration: InputDecoration(labelText: gs('corr_direction')),
          items: [for (final x in const ['in', 'out']) DropdownMenuItem(value: x, child: Text(gs('corr_dir_$x')))],
          onChanged: (v) => setState(() => _dir = v ?? _dir),
        ),
        _gap,
        AppDropdown<int>(
          value: _unit,
          decoration: InputDecoration(labelText: gs('dlg_unit')),
          items: [for (final u in widget.units) DropdownMenuItem(value: u.id, child: Text(u.name))],
          onChanged: (v) => setState(() => _unit = v ?? _unit),
        ),
        _gap,
        AppField(controller: _subject, label: gs('corr_subject'), required: true, onChanged: (_) => setState(() {})),
        _gap,
        AppField(controller: _party, label: gs('corr_party')),
        _gap,
        AppField(controller: _ref, label: gs('corr_their_ref')),
        const SizedBox(height: AppSpace.md),
        AppButtonRow(
          primary: AppButton(
            label: gs('corr_register'),
            onPressed: _subject.text.trim().isEmpty
                ? null
                : () => Navigator.of(context).pop(<String, dynamic>{
                      'direction': _dir,
                      'dept_id': _unit,
                      'subject': _subject.text.trim(),
                      if (_party.text.trim().isNotEmpty) 'party': _party.text.trim(),
                      if (_ref.text.trim().isNotEmpty) 'their_ref': _ref.text.trim(),
                    }),
          ),
        ),
      ],
    );
  }
}
