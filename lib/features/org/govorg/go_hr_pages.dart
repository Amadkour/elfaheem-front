// lib/features/org/govorg/go_hr_pages.dart — gov-org Phase 8 screens, B1 Staff Services (D-2620 – D-2629).
// «خدماتي الوظيفية» (the strip, the running leaves with their declarations, the leave cards), the leave wizard
// (type card → dates and substitute → the server's check → send), «مسيرتي الوظيفية» (Career Road), the staff
// registry, and the Staff Affairs desk: «ملفات لدى الجامعة» with their follow-up dates and the deadline radar.
// The server decides who may do what; every page body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show askText;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_hr_api.dart';
import 'go_hr_models.dart';
import 'go_models.dart';
import 'go_p8_hr_pages.dart';
import 'go_requests_pages.dart' show goDate;

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

AppTone hrLeaveTone(String status) => switch (status) {
      'overstayed' => AppTone.danger,
      'started' => AppTone.info,
      'approved' => AppTone.success,
      _ => AppTone.neutral,
    };

// ═════ «خدماتي الوظيفية» ═════

class GoHrHomeBody extends StatelessWidget {
  const GoHrHomeBody({super.key, required this.home, this.cards = const [], this.onCard, this.onDeclare, this.onRoad, this.onStatement, this.onPromotion, this.onPerf});

  final GoHrHome home;
  final List<GoLeaveCard> cards;
  final void Function(GoLeaveCard c)? onCard;
  final void Function(GoLeave l, String action)? onDeclare;
  final VoidCallback? onRoad, onStatement, onPromotion, onPerf;

  @override
  Widget build(BuildContext context) {
    final s = home.strip;
    if (s == null) {
      return ListView(padding: _pad, children: [AppEmpty(icon: Icons.badge_rounded, title: gs('hr_no_record'), message: home.empty)]);
    }
    return ListView(padding: _pad, children: [
      _card([
        Text(s.rankAr.isEmpty ? gs('hr_title') : s.rankAr, style: AppType.bodyStrong(context)),
        _gap,
        _chips([AppStatusBadge(label: s.statusAr.isEmpty ? s.status : s.statusAr, tone: s.status == 'active' ? AppTone.success : AppTone.warning, dense: true)]),
      ]),
      if (home.leaves.isNotEmpty)
        GoSection(
          title: gs('hr_running'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final l in home.leaves) GoLeaveTile(leave: l, onDeclare: onDeclare == null ? null : (a) => onDeclare!(l, a)),
          ]),
        ),
      GoSection(
        title: gs('hr_cards'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (cards.isEmpty) GoQuiet(gs('hr_cards_none')),
          for (final c in cards) GoLeaveCardTile(card: c, onTap: onCard == null || !c.available ? null : () => onCard!(c)),
        ]),
      ),
      if (onRoad != null) ...[
        AppActionCard(icon: Icons.timeline_rounded, title: gs('hr_road_title'), subtitle: gs('hr_road_sub'), onTap: onRoad),
        _gap,
      ],
      if (onPromotion != null && s.category == 'faculty') ...[
        AppActionCard(icon: Icons.trending_up_rounded, title: gs('p8_promo_title'), subtitle: gs('p8_promo_sub'), onTap: onPromotion),
        _gap,
      ],
      if (onPerf != null && s.category == 'employee') ...[
        AppActionCard(icon: Icons.assignment_turned_in_rounded, title: gs('p8_perf_title'), subtitle: gs('p8_perf_sub'), onTap: onPerf),
        _gap,
      ],
      if (onStatement != null) AppActionCard(icon: Icons.description_rounded, title: gs('hr_statement'), subtitle: gs('hr_statement_sub'), onTap: onStatement),
    ]);
  }
}

/// A leave type card: the balance line, the rule, or disabled with the reason and the date it opens.
class GoLeaveCardTile extends StatelessWidget {
  const GoLeaveCardTile({super.key, required this.card, this.onTap});

  final GoLeaveCard card;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = card;
    return _card(onTap: onTap, [
      Row(children: [
        Icon(c.available ? Icons.event_available_rounded : Icons.event_busy_rounded, size: AppIconSize.md, color: c.available ? context.colors.primary : context.colors.textMedium),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(c.name, style: AppType.bodyStrong(context))),
      ]),
      if (c.line != null) ...[_gap, Text(c.line!, style: AppType.body(context))],
      if (c.left != null && c.total != null && c.total! > 0) ...[
        _gap,
        Semantics(
          label: c.line ?? '',
          child: LinearProgressIndicator(value: (c.left! / c.total!).clamp(0.0, 1.0), backgroundColor: context.colors.kit.track),
        ),
      ],
      if (!c.available && c.reason != null) ...[_gap, GoNoticeLine(message: c.reason!, icon: Icons.lock_clock_rounded, tone: AppTone.warning)],
      if (c.rule != null) ...[_gap, Text(c.rule!, style: AppType.meta(context))],
    ]);
  }
}

class GoLeaveTile extends StatelessWidget {
  const GoLeaveTile({super.key, required this.leave, this.onDeclare});

  final GoLeave leave;
  final void Function(String action)? onDeclare;

  @override
  Widget build(BuildContext context) {
    final l = leave;
    return _card([
      Text(l.name == null ? l.typeAr : '${l.name} · ${l.typeAr}', style: AppType.bodyStrong(context)),
      _gap,
      _chips([
        AppStatusBadge(label: _l('hr_lv_${l.status}', l.status), tone: hrLeaveTone(l.status), dense: true),
        AppStatusBadge(label: gs('hr_days_n').replaceAll('{n}', _num(l.days)), dense: true),
      ]),
      _gap,
      Text('${goDate(l.startsOn)} – ${goDate(l.endsOn)}', style: AppType.meta(context)),
      if (l.returnOn != null) Text('${gs('hr_return_on')}: ${goDate(l.returnOn)}', style: AppType.meta(context)),
      if (l.substitute != null) Text('${gs('hr_substitute')}: ${l.substitute}', style: AppType.meta(context)),
      if (onDeclare != null && (l.status == 'approved' || l.status == 'started' || l.status == 'overstayed')) ...[
        _gap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            label: gs(l.status == 'approved' ? 'hr_declare_start' : 'hr_declare_return'),
            variant: AppButtonVariant.secondary,
            onPressed: () => onDeclare!(l.status == 'approved' ? 'start' : 'return'),
          ),
        ),
      ],
    ]);
  }
}

class GoHrHomePage extends StatefulWidget {
  const GoHrHomePage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoHrHomePage> createState() => _GoHrHomePageState();
}

class _GoHrHomePageState extends State<GoHrHomePage> {
  final _key = GlobalKey<GoLoaderState<(GoHrHome, List<GoLeaveCard>)>>();

  GoHrApi get _api => GoHrApi(widget.orgId);

  Future<(GoHrHome, List<GoLeaveCard>)> _load() async {
    final h = await _api.home();
    if (h.strip == null) return (h, const <GoLeaveCard>[]);
    return (h, (await _api.cards()).cards);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('hr_title'),
        child: GoLoader<(GoHrHome, List<GoLeaveCard>)>(
          key: _key,
          load: _load,
          builder: (context, d, reload) => GoHrHomeBody(
            home: d.$1,
            cards: d.$2,
            onCard: (c) async {
              await goPush(context, GoLeaveWizardPage(orgId: widget.orgId, card: c));
              await reload();
            },
            onDeclare: (l, a) async {
              if ((await orgCall(() => _api.declare(l.id, a), ok: gs('saved'))).ok) await reload();
            },
            onRoad: () => goPush(context, GoCareerRoadPage(orgId: widget.orgId)),
            onPromotion: () async {
              await goPush(context, GoPromotionPage(orgId: widget.orgId));
              await reload();
            },
            onPerf: () => goPush(context, GoPerfPage(orgId: widget.orgId)),
            onStatement: () async {
              final r = await orgCall(() => _api.statement());
              if (r.ok && context.mounted) {
                final doc = r.map['document'] is Map ? r.map['document'] as Map : const {};
                showAppNotice('${gs('hr_statement_ready')} ${doc['serial'] ?? ''}');
              }
            },
          ),
        ),
      );
}

// ═════ the leave wizard ═════

class GoLeaveWizardBody extends StatelessWidget {
  const GoLeaveWizardBody({super.key, required this.card, this.starts, this.ends, this.substitute, this.check, this.error, this.busy = false, this.onDates, this.onSubstitute, this.onCheck, this.onSend});

  final GoLeaveCard card;
  final String? starts, ends, substitute, error;
  final GoLeaveCheck? check;
  final bool busy;
  final VoidCallback? onDates, onSubstitute, onCheck, onSend;

  @override
  Widget build(BuildContext context) {
    final ready = starts != null && ends != null && (!card.substituteRequired || substitute != null);
    return ListView(padding: _pad, children: [
      GoLeaveCardTile(card: card),
      GoSection(
        title: gs('hr_wz_dates'),
        child: _card(onTap: onDates, [
          Row(children: [
            Icon(Icons.date_range_rounded, size: AppIconSize.md, color: context.colors.primary),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(starts == null ? gs('hr_wz_pick_dates') : '${goDate(starts)} – ${goDate(ends)}', style: AppType.body(context))),
          ]),
        ]),
      ),
      if (card.substituteRequired)
        GoSection(
          title: gs('hr_substitute'),
          child: _card(onTap: onSubstitute, [
            Row(children: [
              Icon(Icons.person_search_rounded, size: AppIconSize.md, color: context.colors.primary),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(substitute ?? gs('hr_wz_pick_substitute'), style: AppType.body(context))),
            ]),
          ]),
        ),
      if (error != null) ...[GoNoticeLine(message: error!, icon: Icons.block_rounded, tone: AppTone.danger), _gap],
      if (check != null) ...[
        _card([
          Text(gs('hr_wz_checked'), style: AppType.bodyStrong(context)),
          _gap,
          Text(gs('hr_days_n').replaceAll('{n}', _num(check!.days)), style: AppType.body(context)),
          Text('${gs('hr_return_on')}: ${goDate(check!.returnOn)}', style: AppType.meta(context)),
          for (final w in check!.warnings) ...[_gap, GoNoticeLine(message: w, icon: Icons.warning_amber_rounded, tone: AppTone.warning)],
        ]),
      ],
      AppButton(
        label: check == null ? gs('hr_wz_check') : gs('hr_wz_send'),
        icon: check == null ? Icons.fact_check_rounded : Icons.send_rounded,
        busy: busy,
        onPressed: !ready || busy ? null : (check == null ? onCheck : onSend),
      ),
    ]);
  }
}

class GoLeaveWizardPage extends StatefulWidget {
  const GoLeaveWizardPage({super.key, required this.orgId, required this.card});

  final int orgId;
  final GoLeaveCard card;

  @override
  State<GoLeaveWizardPage> createState() => _GoLeaveWizardPageState();
}

class _GoLeaveWizardPageState extends State<GoLeaveWizardPage> {
  String? _starts, _ends, _error;
  ({int id, String name})? _sub;
  GoLeaveCheck? _check;
  bool _busy = false;

  GoHrApi get _api => GoHrApi(widget.orgId);

  String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> get _body => {'type_key': widget.card.key, 'starts_on': _starts, 'ends_on': _ends, 'substitute_id': ?_sub?.id};

  Future<void> _dates() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: now.subtract(const Duration(days: 30)), lastDate: now.add(const Duration(days: 730)));
    if (r == null) return;
    setState(() {
      _starts = _iso(r.start);
      _ends = _iso(r.end);
      _check = null;
      _error = null;
    });
  }

  Future<void> _substitute() async {
    final u = await pickGovPerson(context, widget.orgId, title: gs('hr_wz_pick_substitute'));
    if (u == null) return;
    setState(() {
      _sub = (id: u.id, name: u.name);
      _check = null;
      _error = null;
    });
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: widget.card.name,
        child: GoLeaveWizardBody(
          card: widget.card,
          starts: _starts,
          ends: _ends,
          substitute: _sub?.name,
          check: _check,
          error: _error,
          busy: _busy,
          onDates: _dates,
          onSubstitute: _substitute,
          onCheck: () => _run(() async {
            final c = await _api.check(_body);
            if (mounted) setState(() => _check = c);
          }),
          onSend: () => _run(() async {
            await _api.apply(_body);
            if (!mounted) return;
            showAppNotice(gs('hr_wz_sent'));
            Navigator.of(context).pop();
          }),
        ),
      );
}

// ═════ Career Road ═════

class GoCareerRoadBody extends StatelessWidget {
  const GoCareerRoadBody({super.key, required this.road, this.onPerf});

  final GoCareerRoad road;
  final VoidCallback? onPerf;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (road.rankAr != null) _card([Text(road.name.isEmpty ? road.rankAr! : '${road.name} · ${road.rankAr}', style: AppType.bodyStrong(context))]),
        if (onPerf != null) ...[AppActionCard(icon: Icons.assignment_turned_in_rounded, title: gs('p8_perf_title'), subtitle: gs('p8_perf_sub'), onTap: onPerf), _gap],
        GoSection(
          title: gs('hr_road_next'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (road.upcoming.isEmpty) GoQuiet(gs('hr_road_next_none')),
            for (final d in road.upcoming)
              _card([
                Text(d.kindAr, style: AppType.bodyStrong(context)),
                Text(goDate(d.dueOn), style: AppType.meta(context)),
              ]),
          ]),
        ),
        GoSection(
          title: gs('hr_road_past'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (road.past.isEmpty) GoQuiet(gs('hr_road_past_none')),
            for (final r in road.past)
              _card([
                Text(_l('hr_dec_${r.kind}', r.kindAr), style: AppType.bodyStrong(context)),
                Text('${gs('hr_dec_no')} ${r.number} · ${goDate(r.issuedOn)}', style: AppType.meta(context)),
              ]),
          ]),
        ),
      ]);
}

class GoCareerRoadPage extends StatelessWidget {
  const GoCareerRoadPage({super.key, required this.orgId, this.userId});

  final int orgId;
  final int? userId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('hr_road_title'),
        child: GoLoader<GoCareerRoad>(load: () => GoHrApi(orgId).road(userId: userId), builder: (context, r, _) => GoCareerRoadBody(road: r, onPerf: userId == null ? null : () => goPush(context, GoPerfPage(orgId: orgId, userId: userId)))),
      );
}

// ═════ the registry ═════

class GoStaffRegistryBody extends StatelessWidget {
  const GoStaffRegistryBody({super.key, required this.rows, this.onSearch, this.onOpen});

  final List<GoStaffRow> rows;
  final ValueChanged<String>? onSearch;
  final void Function(GoStaffRow r)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onSearch != null) ...[AppSearchField(hint: gs('hr_reg_search'), onChanged: onSearch!), _gap],
        if (rows.isEmpty) AppEmpty(icon: Icons.badge_rounded, title: gs('hr_reg_none')),
        for (final r in rows)
          _card(onTap: onOpen == null ? null : () => onOpen!(r), [
            Text(r.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: _l('hr_cat_${r.category}', r.category), dense: true),
              if (r.rankAr != null && r.rankAr!.isNotEmpty) AppStatusBadge(label: r.rankAr!, tone: AppTone.brand, dense: true),
              AppStatusBadge(label: r.statusAr.isEmpty ? r.status : r.statusAr, tone: r.status == 'active' ? AppTone.success : AppTone.warning, dense: true),
            ]),
          ]),
      ]);
}

class GoStaffRegistryPage extends StatefulWidget {
  const GoStaffRegistryPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoStaffRegistryPage> createState() => _GoStaffRegistryPageState();
}

class _GoStaffRegistryPageState extends State<GoStaffRegistryPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('hr_reg_title'),
        child: GoLoader<List<GoStaffRow>>(
          load: () => GoHrApi(widget.orgId).records(q: _q),
          builder: (context, rows, reload) => GoStaffRegistryBody(
            rows: rows,
            onSearch: (q) {
              _q = q;
              reload();
            },
            onOpen: (r) => goPush(context, GoCareerRoadPage(orgId: widget.orgId, userId: r.userId)),
          ),
        ),
      );
}

// ═════ the desk: files at the university + the radar ═════

class GoHrDeskBody extends StatelessWidget {
  const GoHrDeskBody({super.key, this.files = const [], this.radar = const [], this.onFollowup, this.onResolve});

  final List<GoExtFile> files;
  final List<GoDeadline> radar;
  final void Function(GoExtFile f)? onFollowup;
  final void Function(GoDeadline d)? onResolve;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        GoSection(
          title: gs('hr_board_title'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (files.isEmpty) GoQuiet(gs('hr_board_none')),
            for (final f in files)
              _card([
                Text(f.person == null ? f.title : '${f.title} · ${f.person}', style: AppType.bodyStrong(context)),
                _gap,
                _chips([
                  AppStatusBadge(label: f.number, dense: true),
                  AppStatusBadge(label: gs('hr_days_waiting_n').replaceAll('{n}', '${f.days}'), tone: f.days > 30 ? AppTone.warning : AppTone.neutral, dense: true),
                ]),
                if (f.target != null) ...[_gap, Text('${gs('hr_board_to')}: ${f.target}', style: AppType.meta(context))],
                if (f.followupDue != null) Text('${gs('hr_board_followup_due')}: ${goDate(f.followupDue)}', style: AppType.meta(context)),
                if (onFollowup != null) ...[
                  _gap,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(label: gs('hr_board_followup'), variant: AppButtonVariant.secondary, onPressed: () => onFollowup!(f)),
                  ),
                ],
              ]),
          ]),
        ),
        GoSection(
          title: gs('hr_radar_title'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (radar.isEmpty) GoQuiet(gs('hr_radar_none')),
            for (final d in radar)
              _card(onTap: onResolve == null ? null : () => onResolve!(d), [
                Text('${d.kindAr} · ${d.name}', style: AppType.bodyStrong(context)),
                Text(goDate(d.dueOn), style: AppType.meta(context)),
              ]),
          ]),
        ),
      ]);
}

class GoHrDeskPage extends StatelessWidget {
  const GoHrDeskPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoHrApi(orgId);
    return OrgPushedPage(
      title: gs('hr_desk_title'),
      child: GoLoader<(List<GoExtFile>, List<GoDeadline>)>(
        load: () async => (await api.board(), await api.radar()),
        builder: (context, d, reload) => GoHrDeskBody(
          files: d.$1,
          radar: d.$2,
          onFollowup: (f) async {
            final note = await askText(context, title: gs('hr_board_followup'), multiline: true);
            if (note == null || note.isEmpty) return;
            if ((await orgCall(() => api.followup(f.itemId, note), ok: gs('saved'))).ok) await reload();
          },
          onResolve: (x) async {
            if (!await appConfirm(context, confirmLabel: gs('hr_radar_resolve'), message: '${x.kindAr} · ${x.name}')) return;
            if ((await orgCall(() => api.resolve(x.id), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

/// «خدماتي الوظيفية» on the home of any staff member.
List<Widget> goHrHomeCards(BuildContext context, int orgId, {required bool staff}) => [
      if (staff) ...[
        AppActionCard(icon: Icons.badge_rounded, title: gs('hr_title'), subtitle: gs('hr_sub'), onTap: () => goPush(context, GoHrHomePage(orgId: orgId))),
        _gap,
      ],
    ];

/// The Staff Affairs / Faculty Affairs unit page: the registry and the desk.
List<Widget> goHrUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.templateKeys.contains('staff_affairs') || u.templateKeys.contains('faculty_affairs')) ...[
        AppActionCard(icon: Icons.folder_shared_rounded, title: gs('hr_reg_title'), subtitle: gs('hr_reg_sub'), onTap: () => goPush(context, GoStaffRegistryPage(orgId: orgId))),
        _gap,
        AppActionCard(icon: Icons.radar_rounded, title: gs('hr_desk_title'), subtitle: gs('hr_desk_sub'), onTap: () => goPush(context, GoHrDeskPage(orgId: orgId))),
        _gap,
        AppActionCard(icon: Icons.gavel_rounded, title: gs('p8_dec_title'), subtitle: gs('p8_dec_sub'), onTap: () => goPush(context, GoDecisionsPage(orgId: orgId))),
      ],
      if (u.canManage && !u.isCouncil && u.kind != 'committee') ...[
        _gap,
        AppActionCard(icon: Icons.event_available_rounded, title: gs('p8_att_title'), subtitle: gs('p8_att_sub'), onTap: () => goPush(context, GoAttendancePage(orgId: orgId, deptId: u.id))),
      ],
    ];
