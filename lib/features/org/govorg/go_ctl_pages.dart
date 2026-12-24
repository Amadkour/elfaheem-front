// lib/features/org/govorg/go_ctl_pages.dart — gov-org Phase 7 screens (B6; D-2600 – D-2609). The exam sessions
// list, the setup page with the coverage map (each level covered by exactly one Control), a Control's home in
// three bands (الإعداد / أعمال الكنترول / النتيجة) with the war-room belt, a mark sheet (secret numbers while the
// vault is closed, discrepancies, lock, the two-key vault), the Examinations Unit's timetable («نقل إلى…», publish)
// and rota (the fairness meter), and «امتحاناتي». The server decides who may do what; every page body takes plain
// values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show askText, t;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_pages.dart' show GoNoticeLine;
import 'go_common.dart';
import 'go_ctl_api.dart';
import 'go_ctl_desk_pages.dart';
import 'go_ctl_models.dart';
import 'go_models.dart';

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

/// A translated label with the raw key as the fallback.
String _l(String key, String raw) {
  final v = gs(key);
  return v == 'gov.$key' ? raw : v;
}

GovChipCategory _chip(String s) => switch (s) {
      'published' || 'final_published' || 'council_approved' || 'handed_to_it' || 'locked' || 'confirmed' || 'attended' => GovChipCategory.positive,
      'cancelled' || 'absent' || 'refused' => GovChipCategory.negative,
      'draft' || 'proposed' => GovChipCategory.waitingApplicant,
      _ => GovChipCategory.withUnit,
    };

/// The lamps of a sheet (CTL-R16), each with its text so the meaning never rests on colour alone.
Widget _lamps(List<GoLamp> lamps) => _chips([
      for (final l in lamps) AppStatusBadge(label: l.label, tone: l.on ? AppTone.success : AppTone.neutral, dot: true, dense: true),
    ]);

// ═════ sessions ═════

class GoCtlSessionsBody extends StatelessWidget {
  const GoCtlSessionsBody({super.key, required this.sessions, this.onOpen, this.onCreate});

  final List<GoExamSession> sessions;
  final void Function(GoExamSession s)? onOpen;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onCreate != null) ...[
          Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('ct_new_session'), icon: Icons.add_rounded, onPressed: onCreate)),
          _gap,
        ],
        if (sessions.isEmpty) AppEmpty(icon: Icons.fact_check_rounded, title: gs('ct_no_sessions'), message: gs('ct_no_sessions_sub')),
        for (final s in sessions)
          _card(onTap: onOpen == null ? null : () => onOpen!(s), [
            Text(s.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              GovStatusChip(label: s.statusAr.isEmpty ? s.status : s.statusAr, category: _chip(s.status)),
              AppStatusBadge(label: _l('ct_kind_${s.kind}', s.kind), dense: true),
            ]),
          ]),
      ]);
}

class GoCtlSessionsPage extends StatelessWidget {
  const GoCtlSessionsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ct_title'),
      child: GoLoader<List<GoExamSession>>(
        load: api.sessions,
        builder: (context, list, reload) => GoCtlSessionsBody(
          sessions: list,
          onOpen: (s) async {
            await goPush(context, GoCtlSetupPage(orgId: orgId, sessionId: s.id));
            await reload();
          },
          onCreate: () async {
            final name = await askText(context, title: gs('ct_session_name'));
            if (name == null || name.trim().isEmpty) return;
            if ((await orgCall(() => api.createSession(name.trim(), 'final'), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ setup + coverage map (CTL-AC1) ═════

class GoCtlSetupBody extends StatelessWidget {
  const GoCtlSetupBody({super.key, required this.setup, this.onScope, this.onDeclare, this.onTimetable, this.onRota, this.onCommittees, this.onPapers, this.onCheat, this.onCover});

  final GoCtlSetup setup;

  /// Gives the uncovered cohorts to a Control (the warning's own button).
  final VoidCallback? onCover;
  final void Function(GoCtlScope s)? onScope;
  final VoidCallback? onDeclare;
  final VoidCallback? onTimetable;
  final VoidCallback? onRota;
  final VoidCallback? onCommittees;
  final VoidCallback? onPapers;
  final VoidCallback? onCheat;

  @override
  Widget build(BuildContext context) {
    final st = setup;
    return ListView(padding: _pad, children: [
      _chips([GovStatusChip(label: st.session.statusAr.isEmpty ? st.session.status : st.session.statusAr, category: _chip(st.session.status))]),
      _gap,
      GoSection(
        title: gs('ct_coverage'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (st.uncovered.isNotEmpty) GoNoticeLine(message: gs('ct_uncovered_n').replaceAll('{n}', st.uncovered.join('، ')), tone: AppTone.danger, icon: Icons.error_outline_rounded),
          if (st.uncovered.isNotEmpty && st.scopes.isNotEmpty && st.canSetup && onCover != null) ...[
            _gap,
            AppButton(label: t('تعيين كنترول لها', 'Assign a Control'), icon: Icons.add_task_rounded, onPressed: onCover),
          ],
          if (st.overlaps.isNotEmpty) GoNoticeLine(message: gs('ct_overlap_n').replaceAll('{n}', st.overlaps.join('، ')), tone: AppTone.danger, icon: Icons.error_outline_rounded),
          _gap,
          for (final c in st.cohorts)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: Row(children: [
                Expanded(child: Text(c, style: AppType.body(context))),
                Flexible(
                  child: () {
                    final by = st.coveredBy(c);
                    return AppStatusBadge(
                      label: by.isEmpty ? gs('ct_not_covered') : by.map((s) => s.name).join('، '),
                      tone: by.length == 1 ? AppTone.success : AppTone.danger,
                      dense: true,
                    );
                  }(),
                ),
              ]),
            ),
        ]),
      ),
      _gap,
      GoSection(
        title: gs('ct_controls'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final s in st.scopes)
            _card(onTap: onScope == null ? null : () => onScope!(s), [
              Text(s.name, style: AppType.bodyStrong(context)),
              _gap,
              _chips([
                AppStatusBadge(label: s.levels.isEmpty ? gs('ct_no_levels') : s.levels.join('، '), dense: true),
                AppStatusBadge(label: '${gs('ct_head')}: ${s.head ?? gs('vacant')}', tone: s.head == null ? AppTone.warning : AppTone.neutral, dense: true),
                if (s.mine) AppStatusBadge(label: gs('ct_mine'), tone: AppTone.info, dense: true),
              ]),
            ]),
        ]),
      ),
      _gap,
      GoSection(
        title: t('الإقرار والجداول', 'Declaration and schedules'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (icon, label, tap) in [
            (Icons.how_to_reg_rounded, gs('ct_declare_none'), onDeclare),
            (Icons.calendar_month_rounded, gs('ex_tt_title'), onTimetable),
            (Icons.groups_rounded, gs('ex_rota_title'), onRota),
            (Icons.meeting_room_rounded, gs('ex_cm_title'), onCommittees),
            (Icons.description_rounded, gs('ex_pp_title'), onPapers),
            (Icons.report_gmailerrorred_rounded, gs('ex_ch_title'), onCheat),
          ])
            if (tap != null) Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: AppActionCard(icon: icon, title: label, onTap: () async => tap())),
        ]),
      ),
    ]);
  }
}

class GoCtlSetupPage extends StatelessWidget {
  const GoCtlSetupPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ct_setup_title'),
      child: GoLoader<GoCtlSetup>(
        load: () => api.setup(sessionId),
        builder: (context, st, reload) => GoCtlSetupBody(
          setup: st,
          onScope: (s) => goPush(context, GoCtlScopePage(orgId: orgId, scopeId: s.id, title: s.name)),
          onCover: () async {
            final s = await showAppSheet<GoCtlScope>(
              context,
              (sheet) => ListView(shrinkWrap: true, padding: const EdgeInsets.all(AppSpace.md), children: [
                Text(t('أي كنترول يغطي: ${st.uncovered.join('، ')}؟', 'Which Control covers: ${st.uncovered.join(', ')}?'), style: AppType.section(sheet)),
                _gap,
                for (final s in st.scopes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: AppActionCard(icon: Icons.fact_check_rounded, title: s.name, subtitle: s.levels.isEmpty ? gs('ct_no_levels') : s.levels.join('، '), onTap: () async => Navigator.of(sheet).pop(s)),
                  ),
              ]),
            );
            if (s == null) return;
            final row = {'control_id': s.controlId, 'type': s.type, 'levels': [...s.levels, ...st.uncovered], 'programs': s.programs, 'depts': s.depts, 'clerks': s.clerks};
            if ((await orgCall(() => api.putSetup(sessionId, [row]), ok: gs('saved'))).ok) await reload();
          },
          onDeclare: () async {
            if ((await orgCall(() => api.declareNone(sessionId), ok: gs('saved'))).ok) await reload();
          },
          onTimetable: () => goPush(context, GoExTimetablePage(orgId: orgId, sessionId: sessionId)),
          onRota: () => goPush(context, GoExRotaPage(orgId: orgId, sessionId: sessionId)),
          onCommittees: () => goPush(context, GoExCommitteesPage(orgId: orgId, sessionId: sessionId)),
          onPapers: () => goPush(context, GoExPapersPage(orgId: orgId, sessionId: sessionId)),
          onCheat: () => goPush(context, GoExCheatPage(orgId: orgId, sessionId: sessionId)),
        ),
      ),
    );
  }
}

// ═════ a Control's home: three bands ═════

class GoCtlScopeBody extends StatelessWidget {
  const GoCtlScopeBody({super.key, required this.board, this.book, this.onSheet, this.onCheckin, this.onGrid, this.onPresence, this.onEnvelopes, this.onMercy, this.onBuildBook, this.onBookStep, this.onHandoff});

  final GoCtlBoard board;
  final GoCtlBook? book;
  final void Function(GoBoardRow r)? onSheet;
  final VoidCallback? onCheckin;
  final VoidCallback? onGrid;
  final VoidCallback? onPresence;
  final VoidCallback? onEnvelopes;
  final VoidCallback? onMercy;
  final VoidCallback? onBuildBook;
  final void Function(String action)? onBookStep;
  final VoidCallback? onHandoff;

  /// The book's next approval step (CTL-R22: sign → examiners' committee → council → hand to IT).
  static String? nextStep(String status) => switch (status) {
        'book_signed' => 'examiners',
        'examiners_committee' => 'council',
        'council_approved' => 'handoff',
        'handed_to_it' || 'published' => null,
        _ => 'sign',
      };

  @override
  Widget build(BuildContext context) {
    final b = board;
    final bk = book;
    final step = bk == null ? null : nextStep(bk.status);
    return ListView(padding: _pad, children: [
      GoSection(
        title: gs('ct_band_setup'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _chips([GovStatusChip(label: _l('ct_grid_${b.scope.gridStatus}', b.scope.gridStatus), category: _chip(b.scope.gridStatus))]),
          _gap,
          _chips([
          if (onGrid != null) AppButton(label: gs('ct_grid'), icon: Icons.grid_view_rounded, variant: AppButtonVariant.ghost, onPressed: onGrid),
          if (onPresence != null) AppButton(label: gs('ct_presence'), icon: Icons.event_available_rounded, variant: AppButtonVariant.ghost, onPressed: onPresence),
          if (onEnvelopes != null) AppButton(label: gs('ct_envelopes'), icon: Icons.inventory_2_rounded, variant: AppButtonVariant.ghost, onPressed: onEnvelopes),
          if (onCheckin != null) AppButton(label: gs('ct_checkin'), icon: DirIcons.login, variant: AppButtonVariant.secondary, onPressed: onCheckin),
          ]),
        ]),
      ),
      _gap,
      GoSection(
        title: gs('ct_band_work'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (b.belt.isNotEmpty) ...[
            _chips([for (final x in b.belt) AppStatusBadge(label: '${x.label} · ${x.count}', tone: AppTone.info, dense: true)]),
            _gap,
          ],
          if (b.rows.isEmpty) GoNoticeLine(message: b.emptyAr ?? gs('ct_no_sheets')),
          for (final r in b.rows)
            _card(onTap: onSheet == null ? null : () => onSheet!(r), [
              Text('${r.course} · ${_l('ct_comp_${r.component}', r.component)}', style: AppType.bodyStrong(context)),
              _gap,
              _lamps(r.lamps),
              if (r.discrepancies > 0 || r.exceptions > 0) ...[
                _gap,
                _chips([
                  if (r.discrepancies > 0) AppStatusBadge(label: gs('ct_disc_n').replaceAll('{n}', '${r.discrepancies}'), tone: AppTone.warning, dense: true),
                  if (r.exceptions > 0) AppStatusBadge(label: gs('ct_exc_n').replaceAll('{n}', '${r.exceptions}'), tone: AppTone.warning, dense: true),
                ]),
              ],
            ]),
        ]),
      ),
      _gap,
      GoSection(
        title: gs('ct_band_result'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (bk != null) ...[
            _chips([
              GovStatusChip(label: _l('ct_book_${bk.status}', bk.status), category: _chip(bk.status)),
              AppStatusBadge(label: gs('ct_version_n').replaceAll('{n}', '${bk.version}'), dense: true),
              AppStatusBadge(label: gs('ct_pass_rate').replaceAll('{n}', '${bk.passRate}'), dense: true),
            ]),
            _gap,
          ],
          _chips([
            if (onMercy != null) AppButton(label: gs('ct_mercy'), icon: Icons.volunteer_activism_rounded, variant: AppButtonVariant.ghost, onPressed: onMercy),
            if (onBuildBook != null) AppButton(label: gs(bk == null ? 'ct_book_build' : 'ct_book_rebuild'), icon: Icons.menu_book_rounded, variant: AppButtonVariant.secondary, onPressed: onBuildBook),
            if (step == 'handoff' && onHandoff != null) AppButton(label: gs('ct_handoff'), icon: Icons.outbox_rounded, onPressed: onHandoff),
            if (step != null && step != 'handoff' && onBookStep != null) AppButton(label: gs('ct_book_do_$step'), onPressed: () => onBookStep!(step)),
          ]),
        ]),
      ),
    ]);
  }
}

class GoCtlScopePage extends StatefulWidget {
  const GoCtlScopePage({super.key, required this.orgId, required this.scopeId, this.title = ''});

  final int orgId;
  final int scopeId;
  final String title;

  @override
  State<GoCtlScopePage> createState() => _GoCtlScopePageState();
}

class _GoCtlScopePageState extends State<GoCtlScopePage> {
  late final GoCtlApi api = GoCtlApi(widget.orgId);

  Future<(GoCtlBoard, GoCtlBook?)> _load() async {
    final b = await api.board(widget.scopeId);
    GoCtlBook? book;
    try {
      book = await api.book(widget.scopeId);
    } catch (_) {}
    return (b, book);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: widget.title.isEmpty ? gs('ct_title') : widget.title,
        child: GoLoader<(GoCtlBoard, GoCtlBook?)>(
          load: _load,
          builder: (context, d, reload) => GoCtlScopeBody(
            board: d.$1,
            book: d.$2,
            onSheet: (r) async {
              await goPush(context, GoCtlSheetPage(orgId: widget.orgId, sheetId: r.sheetId, scopeId: widget.scopeId));
              await reload();
            },
            onCheckin: () => orgCall(() => api.checkin(widget.scopeId), ok: gs('ct_checked_in')),
            onGrid: () => goPush(context, GoCtlGridPage(orgId: widget.orgId, scopeId: widget.scopeId)),
            onPresence: () => goPush(context, GoCtlPresencePage(orgId: widget.orgId, scopeId: widget.scopeId)),
            onEnvelopes: () => goPush(context, GoCtlEnvelopePage(orgId: widget.orgId, scopeId: widget.scopeId)),
            onMercy: () async {
              final r = await orgCall(() => api.mercy(widget.scopeId));
              if (!r.ok || !context.mounted) return;
              final n = r.map['beneficiaries'] ?? 0;
              final yes = await appConfirm(context, message: gs('ct_mercy_sim').replaceAll('{n}', '$n'));
              if (yes && (await orgCall(() => api.applyMercy(widget.scopeId), ok: gs('saved'))).ok) await reload();
            },
            onBuildBook: () async {
              if ((await orgCall(() => api.buildBook(widget.scopeId), ok: gs('saved'))).ok) await reload();
            },
            onBookStep: (step) async {
              String? ref;
              if (step != 'sign') {
                ref = await askText(context, title: gs(step == 'council' ? 'ct_council_ref' : 'ct_minutes_ref'));
                if (ref == null || ref.trim().isEmpty) return;
              }
              if ((await orgCall(() => api.bookAction(d.$2!.id, step, ref: ref?.trim()), ok: gs('saved'))).ok) await reload();
            },
            onHandoff: () async {
              if ((await orgCall(() => api.handoff(d.$2!.id), ok: gs('ct_handed'))).ok) await reload();
            },
          ),
        ),
      );
}

// ═════ a mark sheet ═════

class GoCtlSheetBody extends StatelessWidget {
  const GoCtlSheetBody({super.key, required this.sheet, this.onEnter, this.onResolve, this.onWindow, this.onLock, this.onSecret, this.onVault, this.onGrievance});

  final GoCtlSheet sheet;
  final void Function(GoSheetRow r)? onEnter;
  final void Function(GoSheetRow r)? onResolve;
  final void Function(String which)? onWindow;
  final VoidCallback? onLock;
  final void Function(String action)? onSecret;
  final VoidCallback? onVault;
  final VoidCallback? onGrievance;

  static String? nextSecret(String status) => switch (status) {
        'none' || 'void' => 'generate',
        'generated' => 'apply',
        'applied' => 'seal',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final s = sheet;
    final sec = nextSecret(s.secretStatus);
    return ListView(padding: _pad, children: [
      _chips([
        AppStatusBadge(label: s.stageAr.isEmpty ? s.stage : s.stageAr, tone: AppTone.info, dense: true),
        if (s.maxValue != null) AppStatusBadge(label: gs('ct_max_n').replaceAll('{n}', '${s.maxValue}'), dense: true),
        AppStatusBadge(label: gs(s.vaultOpen ? 'ct_vault_open' : 'ct_vault_closed'), tone: s.vaultOpen ? AppTone.success : AppTone.neutral, dense: true),
        if (s.locked) AppStatusBadge(label: gs('ct_locked'), tone: AppTone.success, dense: true),
      ]),
      _gap,
      _lamps(s.lamps),
      _gap,
      _chips([
        if (onWindow != null && !s.locked) ...[
          AppButton(label: gs(s.entryOpen ? 'ct_close_entry' : 'ct_open_entry'), variant: AppButtonVariant.ghost, onPressed: () => onWindow!('entry')),
          AppButton(label: gs(s.reviewOpen ? 'ct_close_review' : 'ct_open_review'), variant: AppButtonVariant.ghost, onPressed: () => onWindow!('review')),
        ],
        if (onSecret != null && sec != null) AppButton(label: gs('ct_secret_$sec'), icon: Icons.pin_rounded, variant: AppButtonVariant.secondary, onPressed: () => onSecret!(sec)),
        if (onLock != null && !s.locked) AppButton(label: gs('ct_lock'), icon: Icons.lock_rounded, onPressed: onLock),
        if (onVault != null && s.locked && !s.vaultOpen) AppButton(label: gs('ct_vault_key').replaceAll('{n}', '${s.vaultKeys}'), icon: Icons.key_rounded, variant: AppButtonVariant.secondary, onPressed: onVault),
        if (onGrievance != null) AppButton(label: gs('ct_grievances'), icon: Icons.gavel_rounded, variant: AppButtonVariant.ghost, onPressed: onGrievance),
      ]),
      _gap,
      if (s.blind) GoNoticeLine(message: gs('ct_blind'), icon: Icons.visibility_off_rounded),
      if (s.rows == null) GoNoticeLine(message: gs('ct_counts_only'))
      else if (s.rows!.isEmpty) AppEmpty(icon: Icons.inbox_rounded, title: gs('ct_no_rows'))
      else
        for (final r in s.rows!)
          _card(onTap: r.discrepancyId != null ? (onResolve == null ? null : () => onResolve!(r)) : (r.flagged || onEnter == null ? null : () => onEnter!(r)), [
            Row(children: [
              Expanded(child: Text(r.label, style: AppType.bodyStrong(context))),
              Text(r.value == null ? '—' : '${r.value}', style: AppType.bodyStrong(context)),
            ]),
            if (r.flagged || r.discrepancyId != null || r.exception) ...[
              _gap,
              _chips([
                if (r.flagged) AppStatusBadge(label: r.statusAr, tone: AppTone.warning, dense: true),
                if (r.discrepancyId != null) AppStatusBadge(label: '${gs('ct_discrepancy')}: ${r.discrepancyValues.join(' / ')}', tone: AppTone.danger, dense: true),
                if (r.exception) AppStatusBadge(label: gs('ct_exception'), tone: AppTone.warning, dense: true),
              ]),
            ],
          ]),
    ]);
  }
}

class GoCtlSheetPage extends StatelessWidget {
  const GoCtlSheetPage({super.key, required this.orgId, required this.sheetId, this.scopeId});

  final int orgId;
  final int sheetId;

  /// The Control's scope, so the grievance page can offer its members for a re-tally.
  final int? scopeId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    Future<num?> ask(String title) async {
      final t = await askText(context, title: title);
      return t == null ? null : num.tryParse(t.trim());
    }

    return OrgPushedPage(
      title: gs('ct_sheet_title'),
      child: GoLoader<GoCtlSheet>(
        load: () => api.sheet(sheetId),
        builder: (context, sh, reload) => GoCtlSheetBody(
          sheet: sh,
          onGrievance: () => goPush(context, GoCtlGrievancePage(orgId: orgId, sheetId: sheetId, scopeId: scopeId)),
          onEnter: (r) async {
            final v = await ask('${gs('ct_enter')} · ${r.label}');
            if (v != null && (await orgCall(() => api.enter(sheetId, r.rowId, v), ok: gs('saved'))).ok) await reload();
          },
          onResolve: (r) async {
            final v = await ask('${gs('ct_resolve')} · ${r.label}');
            if (v != null && (await orgCall(() => api.resolve(sheetId, r.discrepancyId!, v), ok: gs('saved'))).ok) await reload();
          },
          onWindow: (w) async {
            final open = w == 'entry' ? !sh.entryOpen : !sh.reviewOpen;
            if ((await orgCall(() => api.window(sheetId, entry: w == 'entry' ? open : null, review: w == 'review' ? open : null), ok: gs('saved'))).ok) await reload();
          },
          onLock: () async {
            if ((await orgCall(() => api.lock(sheetId), ok: gs('ct_locked'))).ok) await reload();
          },
          onSecret: (a) async {
            if ((await orgCall(() => api.secret(sheetId, a), ok: gs('saved'))).ok) await reload();
          },
          onVault: () async {
            if ((await orgCall(() => api.vault(sheetId), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the Examinations Unit: timetable ═════

class GoExTimetableBody extends StatelessWidget {
  const GoExTimetableBody({super.key, required this.timetable, this.onCreate, this.onMove, this.onPublish});

  final GoExTimetable? timetable;
  final VoidCallback? onCreate;
  final void Function(GoExSlot s)? onMove;
  final void Function(String stage)? onPublish;

  @override
  Widget build(BuildContext context) {
    final t = timetable;
    if (t == null) {
      return ListView(padding: _pad, children: [
        AppEmpty(icon: Icons.calendar_month_rounded, title: gs('ex_tt_none'), message: gs('ex_tt_none_sub')),
        if (onCreate != null) Center(child: AppButton(label: gs('ex_tt_create'), icon: Icons.add_rounded, onPressed: onCreate)),
      ]);
    }
    final days = t.byDate;
    return ListView(padding: _pad, children: [
      _chips([
        GovStatusChip(label: t.statusAr.isEmpty ? t.status : t.statusAr, category: _chip(t.status)),
        AppStatusBadge(label: gs('ex_clashes_n').replaceAll('{n}', '${t.clashes}'), tone: t.clashes == 0 ? AppTone.success : AppTone.danger, dense: true),
      ]),
      _gap,
      if (onPublish != null)
        _chips([
          if (t.status == 'draft') AppButton(label: gs('ex_publish_pre'), variant: AppButtonVariant.secondary, onPressed: () => onPublish!('preliminary')),
          if (t.status != 'final_published') AppButton(label: gs('ex_publish_final'), onPressed: () => onPublish!('final')),
        ]),
      _gap,
      for (final e in days.entries)
        GoSection(
          title: DateTime.tryParse(e.key) == null ? e.key : AppTime.wall(DateTime.parse(e.key)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final s in e.value)
              _card([
                Text(s.course, style: AppType.bodyStrong(context)),
                Text([if (s.start != null) AppTime.clockRange(s.start, s.end), gs('ex_students_n').replaceAll('{n}', '${s.students}')].join(' · '), style: AppType.meta(context)),
                if (onMove != null) Align(alignment: AlignmentDirectional.centerEnd, child: AppButton(label: gs('ex_move_to'), variant: AppButtonVariant.ghost, onPressed: () => onMove!(s))),
              ]),
          ]),
        ),
    ]);
  }
}

class GoExTimetablePage extends StatelessWidget {
  const GoExTimetablePage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ex_tt_title'),
      child: GoLoader<GoExTimetable?>(
        load: () => api.timetable(sessionId),
        builder: (context, t, reload) => GoExTimetableBody(
          timetable: t,
          onCreate: () async {
            final from = await askText(context, title: gs('ex_start_date'), hint: 'YYYY-MM-DD');
            if (from == null || !context.mounted) return;
            final to = await askText(context, title: gs('ex_end_date'), hint: 'YYYY-MM-DD');
            if (to == null) return;
            if ((await orgCall(() => api.createTimetable(sessionId, from.trim(), to.trim()), ok: gs('saved'))).ok) await reload();
          },
          onMove: (s) async {
            final d = await askText(context, title: '${gs('ex_move_to')} · ${s.course}', hint: 'YYYY-MM-DD');
            if (d == null || d.trim().isEmpty) return;
            if ((await orgCall(() => api.moveSlot(sessionId, s.id, d.trim()), ok: gs('saved'))).ok) await reload();
          },
          onPublish: (stage) async {
            String? ref;
            if (stage == 'final') {
              ref = await askText(context, title: gs('ct_council_ref'));
              if (ref == null || ref.trim().isEmpty) return;
            }
            if ((await orgCall(() => api.publishTimetable(sessionId, stage, councilRef: ref?.trim()), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the rota with the fairness meter ═════

class GoExRotaBody extends StatelessWidget {
  const GoExRotaBody({super.key, required this.rota, this.onPublish, this.committeeNames = const {}});

  final GoExRota rota;

  /// Committee id → how people know it (name · course · date), for the short committees.
  final Map<int, String> committeeNames;

  static const int _shortShown = 6;
  final VoidCallback? onPublish;

  @override
  Widget build(BuildContext context) {
    final r = rota;
    return ListView(padding: _pad, children: [
      GoSection(
        title: gs('ex_fairness'),
        child: _chips([
          AppStatusBadge(label: gs(r.within ? 'ex_fair_ok' : 'ex_fair_off'), tone: r.within ? AppTone.success : AppTone.warning, dense: true),
          AppStatusBadge(label: gs('ex_fair_avg').replaceAll('{n}', '${r.average}'), dense: true),
          AppStatusBadge(label: gs('ex_fair_spread').replaceAll('{n}', '${r.spread}').replaceAll('{t}', '${r.tolerance}'), dense: true),
        ]),
      ),
      _gap,
      if (r.shortages.isNotEmpty) ...[_short(context), _gap],
      if (onPublish != null && r.duties.any((d) => d.status == 'proposed'))
        Align(alignment: AlignmentDirectional.centerStart, child: AppButton(label: gs('ex_rota_publish'), onPressed: r.shortages.isEmpty ? onPublish : null)),
      _gap,
      if (r.duties.isEmpty) AppEmpty(icon: Icons.groups_rounded, title: gs('ex_rota_none')),
      for (final d in r.duties)
        _card([
          Row(children: [
            Expanded(child: Text(d.name, style: AppType.bodyStrong(context))),
            GovStatusChip(label: _l('ex_duty_${d.status}', d.status), category: _chip(d.status)),
          ]),
          Text('${_l('ex_role_${d.role}', d.role)} · ${gs('ex_points_n').replaceAll('{n}', '${d.points}')}', style: AppType.meta(context)),
        ]),
    ]);
  }
}

extension on GoExRotaBody {
  /// Why publishing is off: which committees lack observers, and by how many.
  Widget _short(BuildContext context) {
    final list = rota.shortages;
    final n = list.length;
    final more = n - GoExRotaBody._shortShown;
    return Column(key: const ValueKey('go_ex_rota_short'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppBanner(
        icon: Icons.group_add_outlined,
        color: context.colors.warning,
        text: t('لا يُنشر الجدول قبل استكمال الملاحظين. أضف ملاحظين ثم أعد التوزيع.', 'The rota is published once every committee has enough observers. Add observers, then assign again.'),
      ),
      const SizedBox(height: AppSpace.xs),
      _card([
        for (final (i, s) in list.take(GoExRotaBody._shortShown).indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          Row(children: [
            Expanded(child: Text(committeeNames[s.committeeId] ?? '${t('لجنة', 'Committee')} ${i + 1}', style: AppType.bodyStrong(context))),
            const SizedBox(width: AppSpace.xs),
            AppStatusBadge(label: t('الملاحظون ${s.assigned} من ${s.needed}', 'Observers ${s.assigned} of ${s.needed}'), tone: AppTone.warning, dense: true),
          ]),
        ],
        if (more > 0) Text(t('ولجان أخرى: $more', '$more more committees'), style: AppType.meta(context)),
      ]),
    ]);
  }
}

class GoExRotaPage extends StatelessWidget {
  const GoExRotaPage({super.key, required this.orgId, required this.sessionId});

  final int orgId;
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final api = GoCtlApi(orgId);
    return OrgPushedPage(
      title: gs('ex_rota_title'),
      child: GoLoader<(GoExRota, Map<int, String>)>(
        load: () async {
          final r = await api.rota(sessionId);
          return (r, r.shortages.isEmpty ? const <int, String>{} : await _names(api));
        },
        builder: (context, data, reload) => GoExRotaBody(
          rota: data.$1,
          committeeNames: data.$2,
          onPublish: () async {
            // a 409 `rota_short` shows the server's words; reloading then lists the short committees
            final res = await orgCall(() => api.publishRota(sessionId), ok: gs('saved'));
            if (res.ok || res.error?.code == 'rota_short') await reload();
          },
        ),
      ),
    );
  }

  /// Committee names with their course and date; an empty map when they can't be read (the list still shows).
  Future<Map<int, String>> _names(GoCtlApi api) async {
    try {
      final slots = {for (final x in (await api.timetable(sessionId))?.slots ?? const <GoExSlot>[]) x.id: x};
      return {
        for (final c in await api.committees(sessionId))
          c.id: [c.name, if (slots[c.slotId] != null) ...[slots[c.slotId]!.course, '\u2066${slots[c.slotId]!.date}\u2069']].join(' · '),
      };
    } catch (_) {
      return const {};
    }
  }
}

// ═════ «امتحاناتي» ═════

class GoMyExamsBody extends StatelessWidget {
  const GoMyExamsBody({super.key, required this.data});

  final GoMyExams data;

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d.isEmpty) return ListView(padding: _pad, children: [AppEmpty(icon: Icons.event_note_rounded, title: gs('ex_me_none'))]);
    return ListView(padding: _pad, children: [
      for (final s in d.sessions)
        GoSection(
          title: s.session,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _chips([
              if (s.seatNo != null) AppStatusBadge(label: gs('ex_seat_n').replaceAll('{n}', s.seatNo!), tone: AppTone.info, dense: true),
              if (s.timetableAr.isNotEmpty) AppStatusBadge(label: s.timetableAr, dense: true),
            ]),
            _gap,
            for (final e in s.exams)
              _card([
                Text(e.course, style: AppType.bodyStrong(context)),
                Text(
                  [DateTime.tryParse(e.date) == null ? e.date : AppTime.wall(DateTime.parse(e.date)), if (e.start != null) AppTime.clock(e.start), ?e.hall, ?e.committee].join(' · '),
                  style: AppType.meta(context),
                ),
              ]),
          ]),
        ),
      if (d.results.isNotEmpty)
        GoSection(
          title: gs('ex_results'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final r in d.results)
              _card([
                Row(children: [
                  Expanded(child: Text(r.course, style: AppType.bodyStrong(context))),
                  Text(r.withheld ? r.statusAr : (r.letter ?? '—'), style: AppType.bodyStrong(context)),
                ]),
                if (!r.withheld && r.percent != null) Text('${r.percent}%', style: AppType.meta(context)),
              ]),
          ]),
        ),
    ]);
  }
}

class GoMyExamsPage extends StatelessWidget {
  const GoMyExamsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('ex_me_title'),
        child: GoLoader<GoMyExams>(load: GoCtlApi(orgId).me, builder: (context, d, reload) => GoMyExamsBody(data: d)),
      );
}

// ═════ entries ═════

/// The card a Control or the Examinations Unit adds to its Overview.
List<Widget> goCtlUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.kind == 'control' || u.templateKeys.contains('control') || u.templateKeys.contains('examinations'))
        AppActionCard(icon: Icons.fact_check_rounded, title: gs('ct_title'), subtitle: gs('ct_sub'), onTap: () => goPush(context, GoCtlSessionsPage(orgId: orgId))),
    ];

/// «امتحاناتي» on the home, shown once a session has published something for the user.
class GoCtlHomeCards extends StatelessWidget {
  const GoCtlHomeCards({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => FutureBuilder<GoMyExams>(
        future: () async {
          try {
            return await GoCtlApi(orgId).me();
          } catch (_) {
            return const GoMyExams();
          }
        }(),
        builder: (context, s) => (s.data ?? const GoMyExams()).isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppActionCard(icon: Icons.event_note_rounded, title: gs('ex_me_title'), subtitle: gs('ex_me_sub'), onTap: () => goPush(context, GoMyExamsPage(orgId: orgId))),
              ),
      );
}

