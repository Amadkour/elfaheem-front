// lib/features/org/govorg/go_slc_pages.dart — gov-org Phase 11 screens (B9; D-2680 – D-2688).
// The red «بلاغ طارئ» tile and page (icon, place, send; offline: the phone numbers), activities with sign-up and QR
// check-in, the Activity Passport, the election roadmap with turnout meters, solidarity (pre-check, consent, «لا تغيير»,
// the staff board), the Minimal Health Card (consent before optional data, withdraw), the clinic queue (counts only and
// «بيانات طبية محمية» for anyone else), alumni shelves / directory / map, field-training placements, the green tree,
// the crisis board (merge offers, acknowledge, broadcast, all clear), and protected support (only the viewer's cases,
// the case page with its access list, the intake with a quick-hide button, the anonymous follow-up by code, the
// Accommodation Card as a pick-list with no diagnosis field). The server decides who may do what; bodies take plain
// values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show askText;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_models.dart';
import 'go_slc_api.dart';
import 'go_slc_models.dart';
import 'go_slc_admin_pages.dart';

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

String slcCommittee(String k) => _l('slc_com_$k', k);
String slcStage(String k) => _l('slc_stage_$k', k);
String slcIcon(String k) => _l('slc_icon_$k', k);
String slcArr(String k) => _l('slc_arr_$k', k);
String slcCategory(String k) => _l('slc_cat_$k', k);

AppTone _checkTone(String s) => switch (s) {
      'failed' => AppTone.danger,
      'missing' => AppTone.warning,
      'skipped' => AppTone.neutral,
      _ => AppTone.success,
    };

IconData slcIncidentIcon(String k) => switch (k) {
      'fire' => Icons.local_fire_department_rounded,
      'medical' => Icons.medical_services_rounded,
      'injury' => Icons.personal_injury_rounded,
      'electric' => Icons.electric_bolt_rounded,
      'gas' => Icons.gas_meter_rounded,
      'flood' => Icons.water_damage_rounded,
      'violence' => Icons.front_hand_rounded,
      _ => Icons.warning_amber_rounded,
    };

const slcIcons = ['fire', 'medical', 'injury', 'electric', 'gas', 'flood', 'violence', 'other'];
const slcArrangements = ['extra_time', 'enlarged_print', 'reader', 'scribe', 'sign_language', 'electronic_format', 'braille', 'oral_format', 'companion', 'ground_floor'];

Widget _numbers(BuildContext context, List<(String, String)> numbers) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (name, n) in numbers)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Row(children: [
            Icon(Icons.call_rounded, color: context.colors.danger),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(name, style: AppType.body(context))),
            Text(n, style: AppType.bodyStrong(context), textDirection: TextDirection.ltr),
          ]),
        ),
    ]);

// ═════ the red tile and «بلاغ طارئ» ═════

/// The red tile on every user's home (B9 §6 Crisis).
class GoEmergencyTile extends StatelessWidget {
  const GoEmergencyTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: gs('slc_sos_title'),
      child: Material(
        color: c.danger,
        borderRadius: BorderRadius.circular(AppRadius.block),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.block),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(children: [
              Icon(Icons.sos_rounded, color: c.onHero, size: AppIconSize.lg),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(gs('slc_sos_title'), style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
                  Text(gs('slc_sos_sub'), style: AppType.meta(context).copyWith(color: c.onHero)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Choose an icon, confirm the place, send. Without a connection the page shows the phone numbers (B9 §6).
class GoEmergencyBody extends StatelessWidget {
  const GoEmergencyBody({super.key, required this.location, this.icon, this.onIcon, this.onSend, this.sent = false, this.mergeOffered = false, this.numbers = const [], this.offline = false});

  final TextEditingController location;
  final String? icon;
  final ValueChanged<String>? onIcon;
  final VoidCallback? onSend;
  final bool sent;
  final bool mergeOffered;
  final List<(String, String)> numbers;
  final bool offline;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (offline) ...[
          GoNoticeLine(tone: AppTone.danger, icon: Icons.wifi_off_rounded, message: gs('slc_sos_offline')),
          _gap,
          _numbers(context, numbers),
        ] else if (sent) ...[
          AppEmpty(icon: Icons.check_circle_rounded, title: gs('slc_sos_sent'), message: mergeOffered ? gs('slc_sos_merged') : gs('slc_sos_sent_sub')),
          _gap,
          _numbers(context, numbers),
        ] else ...[
          Text(gs('slc_sos_pick'), style: AppType.section(context)),
          _gap,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final k in slcIcons)
              ChoiceChip(
                avatar: Icon(slcIncidentIcon(k), size: AppIconSize.sm),
                label: Text(slcIcon(k)),
                selected: icon == k,
                onSelected: onIcon == null ? null : (_) => onIcon!(k),
              ),
          ]),
          _gap,
          AppField(controller: location, label: gs('slc_sos_place'), hint: gs('slc_sos_place_hint')),
          _gap,
          AppButton(label: gs('slc_sos_send'), icon: Icons.send_rounded, variant: AppButtonVariant.dangerFilled, onPressed: icon == null ? null : onSend),
          _gap,
          _numbers(context, numbers),
        ],
      ]);
}

class GoEmergencyPage extends StatefulWidget {
  const GoEmergencyPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoEmergencyPage> createState() => _GoEmergencyPageState();
}

class _GoEmergencyPageState extends State<GoEmergencyPage> {
  final _loc = TextEditingController();
  String? _icon;
  bool _sent = false, _merged = false, _offline = false;
  List<(String, String)> _numbers = const [('الشرطة', '122'), ('الإسعاف', '123'), ('المطافئ', '180')];

  @override
  void dispose() {
    _loc.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final r = await orgCall(() => GoSlcApi(widget.orgId).report(_icon!, _loc.text.trim().isEmpty ? null : _loc.text.trim()));
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _sent = true;
        _merged = r.map['merge_offer'] != null;
      } else {
        _offline = r.error?.code == null;
      }
    });
    if (!r.ok) {
      try {
        final n = await GoSlcApi(widget.orgId).numbers();
        if (mounted) setState(() => _numbers = n);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_sos_title'),
        child: GoEmergencyBody(
          location: _loc,
          icon: _icon,
          onIcon: (k) => setState(() => _icon = k),
          onSend: _send,
          sent: _sent,
          mergeOffered: _merged,
          numbers: _numbers,
          offline: _offline,
        ),
      );
}

// ═════ activities and the passport ═════

class GoActivitiesBody extends StatelessWidget {
  const GoActivitiesBody({super.key, required this.events, this.passport = const [], this.onSignup, this.onCheckin});

  final List<GoSlcEvent> events;
  final List<GoPassportPage> passport;
  final void Function(GoSlcEvent e)? onSignup;
  final void Function(GoSlcEvent e)? onCheckin;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        GoSection(
          title: gs('slc_passport'),
          child: passport.isEmpty
              ? Text(gs('slc_passport_empty'), style: AppType.meta(context))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final p in passport)
                    _card([
                      Text(slcCommittee(p.committee), style: AppType.bodyStrong(context)),
                      _gap,
                      _chips([for (final (t, _) in p.stamps) AppStatusBadge(label: t, tone: AppTone.success, dense: true)]),
                    ]),
                ]),
        ),
        GoSection(
          title: gs('slc_events'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (events.isEmpty) AppEmpty(icon: Icons.celebration_rounded, title: gs('slc_events_none')),
            for (final e in events)
              _card([
                Text(e.title, style: AppType.bodyStrong(context)),
                _gap,
                _chips([
                  AppStatusBadge(label: e.statusAr.isEmpty ? e.status : e.statusAr, tone: e.open ? AppTone.success : AppTone.neutral, dense: true),
                  if (e.committee != null) AppStatusBadge(label: slcCommittee(e.committee!), dense: true),
                  if (e.capacity != null) AppStatusBadge(label: gs('slc_seats_n').replaceAll('{n}', '${e.signed}').replaceAll('{m}', '${e.capacity}'), dense: true),
                  if (e.mine != null) AppStatusBadge(label: _l('slc_mine_${e.mine}', e.mine!), tone: AppTone.info, dense: true),
                ]),
                if (e.venue != null) ...[_gap, Text(e.venue!, style: AppType.meta(context))],
                if (!e.open && e.blockers.isNotEmpty) ...[
                  _gap,
                  GoNoticeLine(tone: AppTone.warning, icon: Icons.lock_clock_rounded, message: '${gs('slc_blocked')} ${e.blockers.join('، ')}'),
                ],
                if (e.open) ...[
                  _gap,
                  _chips([
                    if (e.mine == null && onSignup != null) AppButton(label: gs('slc_signup'), icon: Icons.how_to_reg_rounded, onPressed: () => onSignup!(e)),
                    if (e.mine == 'signed' && onCheckin != null) AppButton(label: gs('slc_checkin'), icon: Icons.qr_code_scanner_rounded, variant: AppButtonVariant.secondary, onPressed: () => onCheckin!(e)),
                  ]),
                ],
              ]),
          ]),
        ),
      ]);
}

class GoActivitiesPage extends StatelessWidget {
  const GoActivitiesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_activities'),
      child: GoLoader<(List<GoSlcEvent>, List<GoPassportPage>)>(
        load: () async => ((await api.events()).$1, await api.passport()),
        builder: (context, d, reload) => GoActivitiesBody(
          events: d.$1,
          passport: d.$2,
          onSignup: (e) async {
            if ((await orgCall(() => api.signup(e.id), ok: gs('saved'))).ok) await reload();
          },
          onCheckin: (e) async {
            final r = await orgCall(() => api.checkin(e.id));
            if (r.ok) {
              showAppNotice(gs('slc_checked_in'));
              await reload();
            }
          },
        ),
      ),
    );
  }
}

// ═════ elections ═════

/// The horizontal stage roadmap, the candidates with their checklist and a turnout meter per study year with the
/// quorum line at one half (SLC-R2).
class GoElectionBody extends StatelessWidget {
  const GoElectionBody({super.key, required this.election});

  final GoElection election;

  @override
  Widget build(BuildContext context) {
    final el = election;
    final at = el.stages.indexOf(el.stage);
    return ListView(padding: _pad, children: [
      AppHScroll(
        child: Row(children: [
          for (var i = 0; i < el.stages.length; i++) ...[
            AppStatusBadge(label: slcStage(el.stages[i]), tone: i < at ? AppTone.success : (i == at ? AppTone.brand : AppTone.neutral), dense: true),
            if (i < el.stages.length - 1) Icon(Icons.chevron_left_rounded, size: AppIconSize.sm, color: context.colors.textLight),
          ],
        ]),
      ),
      _gap,
      if (el.appointments > 0) GoNoticeLine(tone: AppTone.warning, icon: Icons.assignment_ind_rounded, message: gs('slc_appointment')),
      for (final t in el.turnout)
        _card([
          Text(gs('slc_year_n').replaceAll('{n}', t.studyYear), style: AppType.bodyStrong(context)),
          _gap,
          Semantics(
            label: gs('slc_turnout_n').replaceAll('{n}', '${(t.share * 100).round()}'),
            child: Stack(alignment: AlignmentDirectional.centerStart, children: [
              LinearProgressIndicator(value: t.share, minHeight: AppSpace.sm, backgroundColor: context.colors.kit.track),
              FractionallySizedBox(widthFactor: 0.5, child: Align(alignment: AlignmentDirectional.centerEnd, child: Container(width: 2, height: AppSpace.md, color: context.colors.danger))),
            ]),
          ),
          _gap,
          Text('${gs('slc_turnout_n').replaceAll('{n}', '${(t.share * 100).round()}')} · ${_l('slc_outcome_${t.outcome}', t.outcome)}', style: AppType.meta(context)),
          if (t.rerunOn != null) Text(gs('slc_rerun').replaceAll('{d}', t.rerunOn!).replaceAll('{n}', '${t.rerunThreshold ?? 0}'), style: AppType.meta(context)),
        ]),
      for (final (name, committee, status, checks) in el.candidates)
        _card([
          Text(name, style: AppType.bodyStrong(context)),
          Text('${slcCommittee(committee)} · ${_l('slc_cand_$status', status)}', style: AppType.meta(context)),
          _gap,
          for (final ch in checks)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AppStatusBadge(label: _l('slc_check_${ch.state}', ch.state), tone: _checkTone(ch.state), dense: true),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Text(ch.label, style: AppType.meta(context))),
              ]),
            ),
        ]),
    ]);
  }
}

class GoElectionsPage extends StatelessWidget {
  const GoElectionsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_elections'),
        child: GoLoader<List<GoElection>>(
          load: GoSlcApi(orgId).elections,
          builder: (context, els, reload) => els.isEmpty
              ? AppEmpty(icon: Icons.how_to_vote_rounded, title: gs('slc_elections_none'))
              : GoElectionBody(election: els.first),
        ),
      );
}

// ═════ solidarity ═════

class GoSolidarityBody extends StatelessWidget {
  const GoSolidarityBody({super.key, required this.mine, this.board, this.precheck, this.onPrecheck, this.onApply, this.onRenew});

  final List<GoSolidarity> mine;
  final Map<String, List<GoSolidarity>>? board;
  final GoPrecheck? precheck;
  final VoidCallback? onPrecheck;
  final VoidCallback? onApply;
  final VoidCallback? onRenew;

  Widget _row(BuildContext context, GoSolidarity s) => _card([
        Text(s.applicant ?? s.code, style: AppType.bodyStrong(context)),
        _gap,
        _chips([
          AppStatusBadge(label: s.statusAr.isEmpty ? s.status : s.statusAr, dense: true),
          AppStatusBadge(label: _l('slc_aid_${s.aidType}', s.aidType), dense: true),
          if (s.noChange) AppStatusBadge(label: gs('slc_no_change'), tone: AppTone.info, dense: true),
          if (s.amount != null) AppStatusBadge(label: '${s.amount!.toStringAsFixed(0)} ${gs('slc_egp')}', tone: AppTone.success, dense: true),
        ]),
        if (s.diff.isNotEmpty && s.noChange) ...[_gap, Text('${gs('slc_diff')} ${s.diff.map((k) => _l('slc_r_$k', k)).join('، ')}', style: AppType.meta(context))],
      ]);

  @override
  Widget build(BuildContext context) {
    final b = board;
    return ListView(padding: _pad, children: [
      if (b == null) ...[
        _card([
          Text(gs('slc_precheck_title'), style: AppType.bodyStrong(context)),
          Text(gs('slc_precheck_sub'), style: AppType.meta(context)),
          if (precheck != null) ...[
            _gap,
            GoNoticeLine(
              tone: precheck!.likely ? AppTone.info : AppTone.warning,
              message: precheck!.likely ? gs('slc_likely') : '${gs('slc_needs_review')} ${precheck!.reasons.join('، ')}',
            ),
            _gap,
            Text('${gs('slc_docs')} ${precheck!.documents.join('، ')}', style: AppType.meta(context)),
          ],
          _gap,
          _chips([
            if (onPrecheck != null) AppButton(label: gs('slc_precheck'), icon: Icons.help_outline_rounded, variant: AppButtonVariant.secondary, onPressed: onPrecheck),
            if (onApply != null) AppButton(label: gs('slc_apply'), icon: Icons.volunteer_activism_rounded, onPressed: onApply),
            if (onRenew != null && mine.isNotEmpty) AppButton(label: gs('slc_renew'), icon: Icons.replay_rounded, variant: AppButtonVariant.tonal, onPressed: onRenew),
          ]),
        ]),
        if (mine.isEmpty) AppEmpty(icon: Icons.volunteer_activism_rounded, title: gs('slc_sol_none')),
        for (final s in mine) _row(context, s),
      ] else ...[
        for (final col in const ['new', 'documents', 'research', 'committee', 'decided'])
          GoSection(
            title: '${_l('slc_col_$col', col)} (${b[col]?.length ?? 0})',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ((b[col] ?? const []).isEmpty) Text(gs('slc_sol_open'), style: AppType.meta(context)),
              for (final s in b[col] ?? const <GoSolidarity>[]) _row(context, s),
            ]),
          ),
      ],
    ]);
  }
}

class GoSolidarityPage extends StatefulWidget {
  const GoSolidarityPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSolidarityPage> createState() => _GoSolidarityPageState();
}

class _GoSolidarityPageState extends State<GoSolidarityPage> {
  GoPrecheck? _pre;
  final _key = GlobalKey<GoLoaderState<(List<GoSolidarity>, Map<String, List<GoSolidarity>>?)>>();

  GoSlcApi get _api => GoSlcApi(widget.orgId);

  Future<bool> _consent() async {
    if (!await appConfirm(context, message: gs('slc_consent_research'), confirmLabel: gs('slc_consent_ok'))) return false;
    return (await orgCall(_api.solidarityConsent)).ok;
  }

  Future<void> _apply({bool renew = false}) async {
    Map<String, dynamic> body = {'no_change': renew};
    if (!renew) {
      final household = int.tryParse(await askText(context, title: gs('slc_r_household')) ?? '');
      if (household == null || !mounted) return;
      final income = int.tryParse(await askText(context, title: gs('slc_r_monthly_income')) ?? '');
      if (income == null || !mounted) return;
      body = {
        'research': {'household': household, 'monthly_income': income},
      };
    }
    var r = await orgCall(() => _api.applySolidarity(body));
    if (r.code == 'consent_required' && mounted && await _consent()) r = await orgCall(() => _api.applySolidarity(body), ok: gs('saved'));
    if (r.ok) await _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_solidarity'),
        child: GoLoader<(List<GoSolidarity>, Map<String, List<GoSolidarity>>?)>(
          key: _key,
          load: _api.solidarity,
          builder: (context, d, reload) => GoSolidarityBody(
            mine: d.$1,
            board: d.$2,
            precheck: _pre,
            onPrecheck: () async {
              final income = int.tryParse(await askText(context, title: gs('slc_r_monthly_income')) ?? '');
              if (income == null) return;
              final r = await orgCall(() => _api.precheck({'monthly_income': income}));
              if (r.ok && mounted) setState(() => _pre = r.data as GoPrecheck);
            },
            onApply: () => _apply(),
            onRenew: () => _apply(renew: true),
          ),
        ),
      );
}

// ═════ the Minimal Health Card ═════

/// One card without tabs: exam status, the emergency contact, and the optional fields behind an explicit consent.
class GoHealthCardBody extends StatelessWidget {
  const GoHealthCardBody({super.key, required this.card, this.onBook, this.onContact, this.onConsent, this.onWithdraw, this.onOptional});

  final GoHealthCard card;
  final VoidCallback? onBook;
  final VoidCallback? onContact;
  final VoidCallback? onConsent;
  final VoidCallback? onWithdraw;
  final void Function(String field)? onOptional;

  @override
  Widget build(BuildContext context) {
    final c = card;
    final ok = c.examStatus == 'fit' || c.examStatus == 'fit_with_note';
    return ListView(padding: _pad, children: [
      _card([
        Row(children: [
          Icon(Icons.health_and_safety_rounded, color: context.colors.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(gs('slc_card_title'), style: AppType.bodyStrong(context))),
          AppStatusBadge(label: c.examStatusAr.isEmpty ? c.examStatus : c.examStatusAr, tone: ok ? AppTone.success : AppTone.warning, dense: true),
        ]),
        _gap,
        Text('${gs('slc_contact')}: ${c.emergencyContact ?? gs('slc_not_set')}', style: AppType.body(context)),
        _gap,
        _chips([
          if (c.canBook && onBook != null) AppButton(label: gs('slc_book'), icon: Icons.event_available_rounded, onPressed: onBook),
          if (onContact != null) AppButton(label: gs('slc_edit_contact'), icon: Icons.contact_phone_rounded, variant: AppButtonVariant.secondary, onPressed: onContact),
        ]),
      ]),
      _card([
        Text(gs('slc_optional'), style: AppType.bodyStrong(context)),
        Text(c.needsGuardian ? gs('slc_optional_guardian') : gs('slc_optional_sub'), style: AppType.meta(context)),
        _gap,
        if (!c.consentActive)
          AppButton(label: gs('slc_consent_give'), icon: Icons.verified_user_rounded, variant: AppButtonVariant.tonal, onPressed: onConsent)
        else ...[
          for (final (k, v) in [('blood_group', c.bloodGroup), ('allergies', c.allergies), ('chronic', c.chronic)])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(gs('slc_f_$k')),
              subtitle: Text(v ?? gs('slc_not_set')),
              trailing: onOptional == null ? null : IconButton(tooltip: gs('slc_edit'), icon: const Icon(Icons.edit_rounded), onPressed: () => onOptional!(k)),
            ),
          AppButton(label: gs('slc_consent_withdraw'), icon: Icons.delete_outline_rounded, variant: AppButtonVariant.danger, onPressed: onWithdraw),
        ],
      ]),
    ]);
  }
}

class GoHealthCardPage extends StatelessWidget {
  const GoHealthCardPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_card_title'),
      child: GoLoader<GoHealthCard>(
        load: api.myCard,
        builder: (context, card, reload) => GoHealthCardBody(
          card: card,
          onBook: () async {
            if ((await orgCall(api.bookExam, ok: gs('slc_booked'))).ok) await reload();
          },
          onContact: () async {
            final v = await askText(context, title: gs('slc_contact'));
            if (v == null) return;
            if ((await orgCall(() => api.saveCard({'emergency_contact': v}), ok: gs('saved'))).ok) await reload();
          },
          onConsent: () async {
            if (!await appConfirm(context, message: card.needsGuardian ? gs('slc_consent_guardian') : gs('slc_consent_health'), confirmLabel: gs('slc_consent_ok'))) return;
            if ((await orgCall(() => api.healthConsent(true, guardian: card.needsGuardian), ok: gs('saved'))).ok) await reload();
          },
          onWithdraw: () async {
            if (!await appConfirm(context, message: gs('slc_withdraw_q'), danger: true)) return;
            if ((await orgCall(() => api.healthConsent(false), ok: gs('slc_withdrawn'))).ok) await reload();
          },
          onOptional: (k) async {
            final v = await askText(context, title: gs('slc_f_$k'));
            if (v == null) return;
            if ((await orgCall(() => api.saveCard({k: v}), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the clinic ═════

class GoClinicBody extends StatelessWidget {
  const GoClinicBody({super.key, required this.queue, this.onRecord, this.onBreakGlass});

  final GoClinicQueue queue;
  final void Function(int uid, String status)? onRecord;
  final VoidCallback? onBreakGlass;

  @override
  Widget build(BuildContext context) {
    final q = queue;
    return ListView(padding: _pad, children: [
      if (q.protected) ...[
        GoNoticeLine(tone: AppTone.warning, icon: Icons.lock_rounded, message: gs('slc_protected')),
        _gap,
      ],
      _card([
        Text(gs('slc_counts'), style: AppType.bodyStrong(context)),
        _gap,
        _chips([for (final e in q.counts.entries) AppStatusBadge(label: '${_l('slc_ex_${e.key}', e.key)}: ${e.value}', dense: true)]),
      ]),
      if (q.protected && q.canBreakGlass && onBreakGlass != null)
        AppButton(label: gs('slc_break_glass'), icon: Icons.emergency_rounded, variant: AppButtonVariant.danger, onPressed: onBreakGlass),
      if (!q.protected) ...[
        if (q.queue.isEmpty) AppEmpty(icon: Icons.event_busy_rounded, title: gs('slc_queue_none')),
        for (final (uid, name, slot) in q.queue)
          _card([
            Text(name, style: AppType.bodyStrong(context)),
            if (slot != null) Text(slot, style: AppType.meta(context), textDirection: TextDirection.ltr),
            _gap,
            _chips([
              for (final s in const ['fit', 'fit_with_note', 'referred'])
                AppButton(label: _l('slc_ex_$s', s), variant: s == 'fit' ? AppButtonVariant.primary : AppButtonVariant.secondary, onPressed: onRecord == null ? null : () => onRecord!(uid, s)),
            ]),
          ]),
      ],
    ]);
  }
}

class GoClinicPage extends StatelessWidget {
  const GoClinicPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_clinic'),
      child: GoLoader<GoClinicQueue>(
        load: api.clinicQueue,
        builder: (context, q, reload) => GoClinicBody(
          queue: q,
          onRecord: (uid, s) async {
            if ((await orgCall(() => api.recordExam(uid, s), ok: gs('saved'))).ok) await reload();
          },
          onBreakGlass: () async {
            final uid = int.tryParse(await askText(context, title: gs('slc_bg_student')) ?? '');
            if (uid == null || !context.mounted) return;
            final reason = await askText(context, title: gs('slc_bg_reason'));
            if (reason == null || reason.trim().isEmpty) return;
            final hours = slcParseHours(await askText(context, title: gs('slc_bg_hours')));
            if (hours == null) {
              showAppNotice(gs('slc_bg_hours_bad'), error: true);
              return;
            }
            await orgCall(() => api.breakGlass(uid, reason.trim(), hours), ok: gs('slc_bg_done'));
          },
        ),
      ),
    );
  }
}

// ═════ alumni, training, green ═════

class GoAlumniBody extends StatelessWidget {
  const GoAlumniBody({super.key, required this.view});

  final GoAlumniView view;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card([
          _chips([
            AppStatusBadge(label: gs('slc_alumni_total').replaceAll('{n}', '${view.total}'), dense: true),
            AppStatusBadge(label: gs('slc_alumni_employed').replaceAll('{n}', '${view.employed}'), tone: AppTone.success, dense: true),
          ]),
        ]),
        GoSection(
          title: gs('slc_shelves'),
          child: view.shelves.isEmpty
              ? AppEmpty(icon: Icons.school_rounded, title: gs('slc_shelf_none'))
              : _chips([for (final (y, n) in view.shelves) AppStatusBadge(label: '$y · $n', dense: true)]),
        ),
        GoSection(
          title: gs('slc_map'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (city, n, agg) in view.map) Text('$city: $n${agg ? ' ${gs('slc_aggregate')}' : ''}', style: AppType.body(context)),
          ]),
        ),
        GoSection(
          title: gs('slc_directory'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (name, prog, y) in view.directory) _card([Text(name, style: AppType.bodyStrong(context)), Text('${prog ?? ''} · $y', style: AppType.meta(context))]),
          ]),
        ),
      ]);
}

class GoAlumniPage extends StatelessWidget {
  const GoAlumniPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_alumni'),
        child: GoLoader<GoAlumniView>(load: GoSlcApi(orgId).alumni, builder: (context, v, _) => GoAlumniBody(view: v)),
      );
}

class GoPlacementsBody extends StatelessWidget {
  const GoPlacementsBody({super.key, required this.placements});

  final List<GoPlacement> placements;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (placements.isEmpty) AppEmpty(icon: Icons.work_outline_rounded, title: gs('slc_placements_none')),
        for (final p in placements)
          _card([
            Text(p.student, style: AppType.bodyStrong(context)),
            if (p.host != null) Text(p.host!, style: AppType.meta(context)),
            _gap,
            _chips([
              AppStatusBadge(label: p.statusAr.isEmpty ? p.status : p.statusAr, dense: true),
              if (p.hostEvalBy != null) AppStatusBadge(label: _l('slc_eval_${p.hostEvalBy}', p.hostEvalBy!), tone: AppTone.info, dense: true),
              if (p.finalGrade != null) AppStatusBadge(label: '${p.finalGrade}', tone: AppTone.success, dense: true),
              if (p.locked) AppStatusBadge(label: gs('slc_sent_control'), tone: AppTone.neutral, dense: true),
            ]),
          ]),
      ]);
}

class GoPlacementsPage extends StatelessWidget {
  const GoPlacementsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_training'),
        child: GoLoader<(List<GoPlacement>, bool)>(load: GoSlcApi(orgId).placements, builder: (context, d, _) => GoPlacementsBody(placements: d.$1)),
      );
}

/// The tree scoreboard: one leaf per month; grey = no reading (never zero) and out of the comparison (SLC-R27).
class GoGreenBody extends StatelessWidget {
  const GoGreenBody({super.key, required this.board});

  final GoScoreboard board;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Color tone(String s) => switch (s) {
          'green' => c.success,
          'amber' => c.warning,
          'none' => c.primary,
          _ => c.textLight,
        };
    return ListView(padding: _pad, children: [
      _card([
        Text(gs('slc_green_title'), style: AppType.bodyStrong(context)),
        Text(gs('slc_green_score').replaceAll('{n}', '${board.filled}').replaceAll('{m}', '${board.compared}'), style: AppType.meta(context)),
        _gap,
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final l in board.leaves)
            Semantics(
              label: '${l.month}: ${_l('slc_leaf_${l.state}', l.state)}',
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(l.state == 'grey' ? Icons.eco_outlined : Icons.eco_rounded, color: tone(l.state)),
                Text(l.month.length >= 7 ? l.month.substring(5) : l.month, style: AppType.meta(context)),
              ]),
            ),
        ]),
        if (board.changePct != null) ...[_gap, Text(gs('slc_change').replaceAll('{n}', '${board.changePct}'), style: AppType.body(context))],
      ]),
    ]);
  }
}

class GoGreenPage extends StatelessWidget {
  const GoGreenPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_green'),
        child: GoLoader<GoScoreboard>(load: () => GoSlcApi(orgId).scoreboard(DateTime.now().year), builder: (context, b, _) => GoGreenBody(board: b)),
      );
}

// ═════ crisis board ═════

class GoCrisisBody extends StatelessWidget {
  const GoCrisisBody({super.key, required this.board, this.onAction, this.onMerge, this.onBroadcast, this.onAllClear});

  final GoCrisisBoard board;
  final void Function(GoIncident i, String action)? onAction;
  final void Function(int keep, int merge)? onMerge;
  final VoidCallback? onBroadcast;
  final void Function(GoIncident b)? onAllClear;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (board.canBroadcast && onBroadcast != null) ...[
          AppButton(label: gs('slc_broadcast'), icon: Icons.campaign_rounded, variant: AppButtonVariant.danger, onPressed: onBroadcast),
          _gap,
        ],
        for (final b in board.broadcasts.where((b) => !b.allClear))
          _card([
            Text(b.text ?? '', style: AppType.bodyStrong(context)),
            Text(gs('slc_acks_n').replaceAll('{n}', '${b.acks}'), style: AppType.meta(context)),
            if (onAllClear != null) ...[_gap, AppButton(label: gs('slc_all_clear'), icon: Icons.check_rounded, onPressed: () => onAllClear!(b))],
          ]),
        for (final (keep, merge) in board.mergeOffers)
          _card([
            GoNoticeLine(tone: AppTone.warning, icon: Icons.merge_rounded, message: gs('slc_merge_offer')),
            if (onMerge != null) ...[_gap, AppButton(label: gs('slc_merge'), variant: AppButtonVariant.secondary, onPressed: () => onMerge!(keep, merge))],
          ]),
        if (board.incidents.isEmpty) AppEmpty(icon: Icons.verified_rounded, title: gs('slc_incidents_none')),
        for (final i in board.incidents)
          _card([
            Row(children: [
              Icon(slcIncidentIcon(i.icon), color: context.colors.danger),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text('${slcIcon(i.icon)} · ${i.location ?? gs('slc_no_place')}', style: AppType.bodyStrong(context))),
            ]),
            _gap,
            _chips([
              AppStatusBadge(label: i.statusAr.isEmpty ? i.status : i.statusAr, tone: i.status == 'reported' ? AppTone.danger : AppTone.info, dense: true),
              if (onAction != null)
                for (final a in switch (i.status) {
                  'reported' => const ['acknowledge', 'false_alarm'],
                  'acknowledged' => const ['respond'],
                  'responding' => const ['contain'],
                  'contained' => const ['close'],
                  _ => const <String>[],
                })
                  AppButton(label: _l('slc_act_$a', a), variant: AppButtonVariant.secondary, onPressed: () => onAction!(i, a)),
            ]),
          ]),
      ]);
}

class GoCrisisPage extends StatelessWidget {
  const GoCrisisPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_crisis'),
      child: GoLoader<GoCrisisBoard>(
        load: api.board,
        builder: (context, b, reload) => GoCrisisBody(
          board: b,
          onAction: (i, a) async {
            if ((await orgCall(() => api.incidentAction(i.id, a), ok: gs('saved'))).ok) await reload();
          },
          onMerge: (keep, merge) async {
            if ((await orgCall(() => api.incidentAction(merge, 'merge', {'into': keep}), ok: gs('saved'))).ok) await reload();
          },
          onBroadcast: () async {
            final t = await askText(context, title: gs('slc_broadcast_text'));
            if (t == null || t.trim().isEmpty) return;
            if ((await orgCall(() => api.broadcast(t.trim()), ok: gs('saved'))).ok) await reload();
          },
          onAllClear: (x) async {
            if ((await orgCall(() => api.allClear(x.id), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ protected support ═════

/// The intake: category, the text, «دون اسم» on by default, and the quick-hide button that leaves at once.
class GoCaseIntakeBody extends StatelessWidget {
  const GoCaseIntakeBody({super.key, required this.text, this.category, this.onCategory, this.anonymous = true, this.onAnonymous, this.onSend, this.onHide, this.code});

  final TextEditingController text;
  final String? category;
  final ValueChanged<String>? onCategory;
  final bool anonymous;
  final ValueChanged<bool>? onAnonymous;
  final VoidCallback? onSend;
  final VoidCallback? onHide;
  final String? code;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton(label: gs('slc_hide'), icon: Icons.visibility_off_rounded, variant: AppButtonVariant.ghost, onPressed: onHide),
        ),
        if (code != null) ...[
          AppEmpty(icon: Icons.mark_email_read_rounded, title: gs('slc_case_sent'), message: gs('slc_case_code').replaceAll('{code}', code!)),
          _gap,
          SelectableText(code!, style: AppType.section(context), textAlign: TextAlign.center, textDirection: TextDirection.ltr),
        ] else ...[
          Text(gs('slc_case_intro'), style: AppType.body(context)),
          _gap,
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final k in const ['harassment', 'violence', 'bullying', 'discrimination', 'other'])
              ChoiceChip(label: Text(slcCategory(k)), selected: category == k, onSelected: onCategory == null ? null : (_) => onCategory!(k)),
          ]),
          _gap,
          AppField(controller: text, label: gs('slc_case_text'), maxLines: 5),
          AppSwitchTile(title: gs('slc_anonymous'), value: anonymous, onChanged: onAnonymous),
          _gap,
          AppButton(label: gs('slc_case_send'), icon: Icons.send_rounded, onPressed: category == null ? null : onSend),
        ],
      ]);
}

class GoCaseIntakePage extends StatefulWidget {
  const GoCaseIntakePage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoCaseIntakePage> createState() => _GoCaseIntakePageState();
}

class _GoCaseIntakePageState extends State<GoCaseIntakePage> {
  final _text = TextEditingController();
  String? _cat, _code;
  bool _anon = true;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_case_title'),
        child: GoCaseIntakeBody(
          text: _text,
          category: _cat,
          onCategory: (k) => setState(() => _cat = k),
          anonymous: _anon,
          onAnonymous: (v) => setState(() => _anon = v),
          code: _code,
          onHide: () => Navigator.of(context).popUntil((r) => r.isFirst),
          onSend: () async {
            final r = await orgCall(() => GoSlcApi(widget.orgId).fileCase(_cat!, _text.text.trim(), anonymous: _anon));
            if (r.ok && mounted) setState(() => _code = '${r.map['follow_code']}');
          },
        ),
      );
}

/// The case page: the timeline of messages and the access list. No export, no break-glass (SLC-R23).
class GoCaseBody extends StatelessWidget {
  const GoCaseBody({super.key, required this.item, this.onReply, this.staff = true});

  final GoCase item;
  final VoidCallback? onReply;
  final bool staff;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        _card([
          _chips([
            AppStatusBadge(label: slcCategory(item.category), dense: true),
            AppStatusBadge(label: _l('slc_cs_${item.status}', item.status), tone: AppTone.info, dense: true),
            if (item.risk != 'normal') AppStatusBadge(label: _l('slc_risk_${item.risk}', item.risk), tone: AppTone.danger, dense: true),
          ]),
          if (staff && item.access.isNotEmpty) ...[_gap, Text('${gs('slc_access_list')} ${item.access.join('، ')}', style: AppType.meta(context))],
        ]),
        for (final m in item.messages)
          _card([
            Text(m.byReporter ? gs('slc_by_reporter') : gs('slc_by_staff'), style: AppType.meta(context)),
            Text(m.text, style: AppType.body(context)),
          ]),
        if (onReply != null) AppButton(label: gs('slc_reply'), icon: Icons.reply_rounded, onPressed: onReply),
      ]);
}

class GoCasesBody extends StatelessWidget {
  const GoCasesBody({super.key, required this.cases, this.onOpen});

  final List<GoCase> cases;
  final void Function(GoCase c)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (cases.isEmpty) AppEmpty(icon: Icons.shield_rounded, title: gs('slc_cases_none')),
        for (final c in cases)
          _card([
            Text('${slcCategory(c.category)} · #${c.id}', style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: _l('slc_cs_${c.status}', c.status), dense: true),
              if (c.risk != 'normal') AppStatusBadge(label: _l('slc_risk_${c.risk}', c.risk), tone: AppTone.danger, dense: true),
            ]),
          ], onTap: onOpen == null ? null : () => onOpen!(c)),
      ]);
}

class GoCasesPage extends StatelessWidget {
  const GoCasesPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_cases'),
      child: GoLoader<List<GoCase>>(
        load: api.cases,
        builder: (context, cs, reload) => GoCasesBody(
          cases: cs,
          onOpen: (c) => goPush(
            context,
            OrgPushedPage(
              title: gs('slc_case_title'),
              child: GoLoader<GoCase>(
                load: () => api.caseView(c.id),
                builder: (context, item, again) => GoCaseBody(
                  item: item,
                  onReply: () async {
                    final t = await askText(context, title: gs('slc_reply'));
                    if (t == null || t.trim().isEmpty) return;
                    if ((await orgCall(() => api.caseAction(c.id, 'reply', {'text': t.trim()}), ok: gs('saved'))).ok) await again();
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The anonymous follow-up (SLC-AC11): type the code, read the replies, add information — no sign-in.
class GoCaseFollowPage extends StatefulWidget {
  const GoCaseFollowPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoCaseFollowPage> createState() => _GoCaseFollowPageState();
}

class _GoCaseFollowPageState extends State<GoCaseFollowPage> {
  final _code = TextEditingController();
  GoCase? _case;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await orgCall(() => GoSlcApi(widget.orgId).followCase(_code.text.trim().toUpperCase()));
    if (r.ok && mounted) setState(() => _case = r.data as GoCase);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('slc_follow'),
        child: _case == null
            ? ListView(padding: _pad, children: [
                AppField(controller: _code, label: gs('slc_follow_code'), hint: 'S-XXXXXXXXXX', ltr: true),
                _gap,
                AppButton(label: gs('slc_follow_open'), icon: Icons.search_rounded, onPressed: _load),
              ])
            : GoCaseBody(
                item: _case!,
                staff: false,
                onReply: () async {
                  final t = await askText(context, title: gs('slc_add_info'));
                  if (t == null || t.trim().isEmpty) return;
                  if ((await orgCall(() => GoSlcApi(widget.orgId).followReply(_code.text.trim().toUpperCase(), t.trim()), ok: gs('saved'))).ok) await _load();
                },
              ),
      );
}

/// Accommodation profiles: the coordinator's pick-list editor — arrangements only, no diagnosis field (SLC-R21).
class GoAccommodationsBody extends StatelessWidget {
  const GoAccommodationsBody({super.key, required this.profiles, this.onDecide});

  final List<GoAccommodation> profiles;
  final void Function(GoAccommodation a)? onDecide;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (profiles.isEmpty) AppEmpty(icon: Icons.accessible_rounded, title: gs('slc_cases_none')),
        for (final a in profiles)
          _card([
            Text(a.mine ? gs('slc_my_card') : (a.name ?? ''), style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              AppStatusBadge(label: a.statusAr.isEmpty ? a.status : a.statusAr, dense: true),
              for (final k in a.arrangements) AppStatusBadge(label: slcArr(k), tone: AppTone.info, dense: true),
            ]),
            if (!a.mine && onDecide != null) ...[_gap, AppButton(label: gs('slc_arr_edit'), icon: Icons.edit_note_rounded, variant: AppButtonVariant.secondary, onPressed: () => onDecide!(a))],
          ]),
      ]);
}

class GoAccommodationsPage extends StatelessWidget {
  const GoAccommodationsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoSlcApi(orgId);
    return OrgPushedPage(
      title: gs('slc_accommodations'),
      child: GoLoader<List<GoAccommodation>>(
        load: api.accommodations,
        builder: (context, ps, reload) => GoAccommodationsBody(
          profiles: ps,
          onDecide: (a) async {
            final picked = {...a.arrangements};
            final ok = await showAppDialog<bool>(
              context,
              title: gs('slc_arr_edit'),
              body: StatefulBuilder(
                builder: (context, set) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  for (final k in slcArrangements)
                    FilterChip(label: Text(slcArr(k)), selected: picked.contains(k), onSelected: (v) => set(() => v ? picked.add(k) : picked.remove(k))),
                  AppButton(label: gs('saved'), onPressed: () => Navigator.pop(context, true)),
                ]),
              ),
            );
            if (ok != true || picked.isEmpty) return;
            if ((await orgCall(() => api.decideAccommodation(a.id, picked.toList()), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ entries ═════

/// The unit tiles of B9 (the server still decides what each caller may do).
List<Widget> goSlcUnitCards(BuildContext context, int orgId, GoUnit u) {
  Widget tile(IconData i, String t, String s, Widget page) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppActionCard(icon: i, title: gs(t), subtitle: gs(s), onTap: () => goPush(context, page)),
      );
  final k = u.templateKeys;
  return [
    if (k.contains('youth_welfare')) ...[
      tile(Icons.celebration_rounded, 'slc_activities', 'slc_activities_sub', GoActivitiesPage(orgId: orgId)),
      if (u.canManage) tile(Icons.event_note_rounded, 'slc_events_admin', 'slc_events_admin_sub', GoEventsAdminPage(orgId: orgId)),
      tile(Icons.how_to_vote_rounded, 'slc_elections', 'slc_elections_sub', GoElectionsPage(orgId: orgId)),
      tile(Icons.volunteer_activism_rounded, 'slc_solidarity', 'slc_solidarity_sub', GoSolidarityPage(orgId: orgId)),
    ],
    if (k.contains('medical_clinic')) tile(Icons.local_hospital_rounded, 'slc_clinic', 'slc_clinic_sub', GoClinicPage(orgId: orgId)),
    if (k.contains('alumni')) tile(Icons.school_rounded, 'slc_alumni', 'slc_alumni_sub', GoAlumniPage(orgId: orgId)),
    if (k.contains('field_training')) tile(Icons.work_rounded, 'slc_training', 'slc_training_sub', GoPlacementsPage(orgId: orgId)),
    if (k.contains('green_office')) tile(Icons.eco_rounded, 'slc_green', 'slc_green_sub', GoGreenPage(orgId: orgId)),
    if (k.contains('crisis_management')) tile(Icons.emergency_share_rounded, 'slc_crisis', 'slc_crisis_sub', GoCrisisPage(orgId: orgId)),
    if (k.contains('crisis_management')) ...[
      tile(Icons.warning_amber_rounded, 'slc_risks', 'slc_risks_sub', GoRisksPage(orgId: orgId)),
      tile(Icons.directions_run_rounded, 'slc_drills', 'slc_drills_sub', GoDrillsPage(orgId: orgId)),
    ],
    if (k.contains('disability_support')) tile(Icons.accessible_rounded, 'slc_accommodations', 'slc_accommodations_sub', GoAccommodationsPage(orgId: orgId)),
    if (k.contains('anti_violence')) tile(Icons.shield_rounded, 'slc_cases', 'slc_cases_sub', GoCasesPage(orgId: orgId)),
  ];
}

/// On every member's home: the red «بلاغ طارئ» tile, the Health Card, activities, a confidential report and its
/// follow-up. Each appears only when its unit is on.
class GoSlcHomeCards extends StatelessWidget {
  const GoSlcHomeCards({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => FutureBuilder<GoSlcHome>(
        future: () async {
          try {
            return await GoSlcApi(orgId).home();
          } catch (_) {
            return const GoSlcHome();
          }
        }(),
        builder: (context, s) => GoSlcHomeBody(orgId: orgId, home: s.data ?? const GoSlcHome()),
      );
}

class GoSlcHomeBody extends StatelessWidget {
  const GoSlcHomeBody({super.key, required this.orgId, required this.home});

  final int orgId;
  final GoSlcHome home;

  @override
  Widget build(BuildContext context) {
    final h = home;
    Widget tile(IconData i, String t, String s, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppActionCard(icon: i, title: gs(t), subtitle: gs(s), onTap: () => goPush(context, page)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (h.emergencyTile) ...[GoEmergencyTile(onTap: () => goPush(context, GoEmergencyPage(orgId: orgId))), _gap],
      if (h.on('medical_clinic')) tile(Icons.health_and_safety_rounded, 'slc_card_title', 'slc_card_sub', GoHealthCardPage(orgId: orgId)),
      if (h.on('youth_welfare')) tile(Icons.celebration_rounded, 'slc_activities', 'slc_activities_sub', GoActivitiesPage(orgId: orgId)),
      if (h.on('anti_violence')) ...[
        tile(Icons.shield_rounded, 'slc_case_title', 'slc_case_sub', GoCaseIntakePage(orgId: orgId)),
        tile(Icons.mark_chat_read_rounded, 'slc_follow', 'slc_follow_sub', GoCaseFollowPage(orgId: orgId)),
      ],
    ]);
  }
}
