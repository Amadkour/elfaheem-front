// lib/features/org/govorg/go_acad_pages.dart — gov-org Phase 5 screens (B5; D-2580 – D-2589).
// The student: «التسجيل» (the proposed plan pre-ticked, every broken rule with its rule and bylaw article, the
// advisor's decision and reason, the timetable with rooms). The counter: the same page for one student with a
// reason and the signed-form tick. The advisor: «طلابي» (three tiles, bulk approval of the clean ones, one
// registration's decision). The Advising Unit Head: the distribution (bars, the unassigned counter, one-click
// fixes, confirm disabled while anyone is unassigned). A department: its workspace (head title, offerings with the
// eligible count, load bars). The Vice Dean: specialization rounds. The IT Unit: the results vault and the
// read-only student data. The server decides who may do what; every page body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' show openChatWith;

import '../../admin/admin_common.dart' show askText, confirm, t;
import '../governance/gov_ui.dart' show pickGovPerson;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_acad_api.dart';
import 'go_acad_models.dart';
import 'go_common.dart';
import 'go_models.dart';

const _pad = EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xl);
const _gap = SizedBox(height: AppSpace.sm);

Widget _card(BuildContext context, List<Widget> children, {VoidCallback? onTap}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );

Widget _chips(List<Widget> chips) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips);

String _hours(num v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

String _day(String d) => gs('acad_day_$d') == 'gov.acad_day_$d' ? d : gs('acad_day_$d');

/// One quiet line with an icon: a Hold, the unassigned counter, the read-only note.
class GoNoticeLine extends StatelessWidget {
  const GoNoticeLine({super.key, required this.message, this.icon = Icons.info_outline_rounded, this.tone = AppTone.info});

  final String message;
  final IconData icon;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = switch (tone) {
      AppTone.warning => c.warning,
      AppTone.danger => c.danger,
      _ => c.primary,
    };
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.md, color: color),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(message, style: AppType.body(context))),
      ]),
    );
  }
}

/// The blocks of a validation: one line per broken rule, with its rule and article (REG-R22).
class GoRuleList extends StatelessWidget {
  const GoRuleList({super.key, required this.items, this.warning = false});

  final List<GoRuleBlock> items;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final b in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(warning ? Icons.info_outline_rounded : Icons.block_rounded, size: AppIconSize.sm, color: warning ? c.textMedium : c.danger),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([if (b.course != null) b.course!, b.message].join(' — '), style: AppType.body(context)),
                if (b.rule.isNotEmpty || b.article.isNotEmpty) Text('${b.rule} · ${b.article}', style: AppType.meta(context)),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

// ═════ the student (and the counter) ═════

/// The registration page body. [selected] = the ticked courses; [editable] off once sent to the advisor.
class GoRegBody extends StatelessWidget {
  const GoRegBody({
    super.key,
    required this.me,
    required this.selected,
    this.validation,
    this.onToggle,
    this.onSubmit,
    this.counter = false,
    this.busy = false,
  });

  final GoRegMe me;
  final Set<int> selected;
  final GoValidation? validation;
  final void Function(int courseId, bool on)? onToggle;
  final VoidCallback? onSubmit;
  final bool counter;
  final bool busy;

  bool get editable => me.registration == null || me.registration!.canEdit || me.registration!.status == 'draft';

  @override
  Widget build(BuildContext context) {
    final r = me.registration;
    final t = me.term;
    final load = validation?.load ?? me.available.where((a) => selected.contains(a.courseId)).fold<double>(0, (s, a) => s + a.credits);
    final max = validation?.max ?? me.max;
    final blocks = validation?.blocks ?? const <GoRuleBlock>[];
    final sending = editable && me.holds.isEmpty;
    final list = ListView(padding: _pad, children: [
      if (t != null)
        _chips([
          AppStatusBadge(label: '${gs('acad_term')} ${t.year}', icon: Icons.event_rounded, dense: true),
          AppStatusBadge(label: gs('acad_window_${t.window}') == 'gov.acad_window_${t.window}' ? t.window : gs('acad_window_${t.window}'), tone: t.open ? AppTone.success : AppTone.neutral, dense: true),
          if (me.advisorName != null) AppStatusBadge(label: '${gs('acad_advisor')}: ${me.advisorName}', icon: Icons.person_pin_rounded, dense: true),
        ]),
      if (counter && me.name != null) ...[
        _gap,
        Text(me.name!, style: AppType.section(context)),
      ],
      for (final h in me.holds) ...[
        _gap,
        GoNoticeLine(tone: AppTone.warning, icon: Icons.lock_rounded, message: h.message),
      ],
      _gap,
      if (r != null) GoRegStatusCard(reg: r),
      if (editable && me.holds.isEmpty) ...[
        GoSection(
          title: gs('acad_courses'),
          child: me.available.isEmpty
              ? AppEmpty(icon: Icons.menu_book_rounded, title: gs('acad_no_courses'), message: gs('acad_no_courses_sub'))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final a in me.available)
                    AppSwitchTile(
                      title: [if (a.code.isNotEmpty) a.code, a.name].join(' · '),
                      subtitle: [
                        '${_hours(a.credits)} ${gs('acad_hours')}',
                        if (a.inPlan) gs('acad_in_plan'),
                        if (!a.ok) gs('acad_not_now'),
                        if (!a.ok && a.reason.isNotEmpty) AppConfig.lang == 'ar' || a.reasonEn.isEmpty ? a.reason : a.reasonEn,
                      ].join(' · '),
                      value: selected.contains(a.courseId),
                      // a course that is not open can only be taken off, never ticked
                      onChanged: onToggle == null || (!a.ok && !selected.contains(a.courseId)) ? null : (v) => onToggle!(a.courseId, v),
                    ),
                ]),
        ),
        if (blocks.isNotEmpty) GoSection(title: gs('acad_blocks'), child: GoRuleList(items: blocks)),
        if ((validation?.warnings ?? const []).isNotEmpty) GoSection(title: gs('acad_warnings'), child: GoRuleList(items: validation!.warnings, warning: true)),
      ],
    ]);
    if (!sending) return list;
    // the load, why it cannot be sent and the button stay in reach while the courses scroll
    final c = context.colors;
    final over = load > max;
    final reason = blocks.isEmpty ? null : blocks.first.message;
    return Column(children: [
      Expanded(child: list),
      Material(
        color: c.surface,
        elevation: 6,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${gs('acad_load')}: ${_hours(load)} / $max ${gs('acad_hours')}', style: AppType.bodyStrong(context).copyWith(color: over ? c.danger : null)),
              if (reason != null) Text(reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.danger)),
              const SizedBox(height: AppSpace.xs),
              AppButton(
                label: gs(counter ? 'acad_counter_send' : 'acad_send'),
                icon: Icons.send_rounded,
                busy: busy,
                onPressed: selected.isEmpty || blocks.isNotEmpty || onSubmit == null ? null : onSubmit,
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// The registration's state: status, the advisor's decision and reason, and the timetable with rooms.
class GoRegStatusCard extends StatelessWidget {
  const GoRegStatusCard({super.key, required this.reg, this.onAppeal});

  final GoRegistration reg;
  final VoidCallback? onAppeal;

  @override
  Widget build(BuildContext context) {
    final r = reg;
    return _card(context, [
      _chips([
        GovStatusChip(label: r.statusAr.isEmpty ? r.status : r.statusAr, category: goAcadChip(r.status)),
        if (r.origin == 'counter') AppStatusBadge(label: gs('acad_from_counter'), icon: Icons.point_of_sale_rounded, dense: true),
        if (r.load != null) AppStatusBadge(label: '${_hours(r.load!)} ${gs('acad_hours')}', dense: true),
        if (r.escalated) AppStatusBadge(label: gs('acad_escalated'), tone: AppTone.warning, dense: true),
      ]),
      if (r.decisionReason != null) ...[
        _gap,
        Text('${gs('acad_reason')}: ${r.decisionReason}', style: AppType.body(context)),
      ],
      if (r.counterReason != null) ...[
        _gap,
        Text('${gs('acad_counter_by')} ${r.counterOfficer ?? ''} — ${r.counterReason}', style: AppType.meta(context)),
      ],
      for (final l in r.lines) ...[
        _gap,
        Text([if (l.code.isNotEmpty) l.code, l.name].join(' · '), style: AppType.bodyStrong(context)),
        const SizedBox(height: AppSpace.xxs),
        _chips([GovStatusChip(label: gs('acad_line_${l.state}'), category: goAcadChip(l.state))]),
        for (final m in l.meetings)
          Text([_day(m.day), if (m.from != null) '${m.from}–${m.to ?? ''}', if (m.room != null) m.room!].join(' · '), style: AppType.meta(context)),
      ],
      if (r.canAppeal && onAppeal != null) ...[
        _gap,
        AppButton(label: gs('acad_appeal'), variant: AppButtonVariant.secondary, onPressed: onAppeal),
      ],
    ]);
  }
}

class GoRegPage extends StatefulWidget {
  const GoRegPage({super.key, required this.orgId, this.studentId});

  final int orgId;

  /// Set at the counter: the student being registered.
  final int? studentId;

  @override
  State<GoRegPage> createState() => _GoRegPageState();
}

class _GoRegPageState extends State<GoRegPage> {
  GoAcadApi get _api => GoAcadApi(widget.orgId);
  GoRegMe? _me;
  GoValidation? _v;
  Object? _error;
  int? _term;
  final Set<int> _sel = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _term ??= (await _api.terms()).currentTerm?.id;
      if (_term == null) {
        setState(() => _error = 'no_term');
        return;
      }
      final me = widget.studentId == null ? await _api.me(_term!) : await _api.counter(widget.studentId!, _term!);
      _sel
        ..clear()
        ..addAll(me.startLines);
      setState(() {
        _me = me;
        _error = null;
      });
      await _validate();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _validate() async {
    if (_term == null || _sel.isEmpty || widget.studentId != null) {
      if (mounted) setState(() => _v = null);
      return;
    }
    final r = await orgCall(() => _api.validate(_term!, _sel.toList()), quiet: true);
    if (mounted && r.ok) setState(() => _v = r.data as GoValidation);
  }

  Future<void> _submit() async {
    if (widget.studentId != null) {
      final reason = await askText(context, title: gs('acad_counter_reason'), hint: gs('acad_counter_reason_hint'));
      if (reason == null || reason.isEmpty || !mounted) return;
      final signed = await confirm(context, message: gs('acad_counter_signed'), confirmLabel: gs('acad_counter_signed_yes'));
      if (!signed) return;
      setState(() => _busy = true);
      final r = await orgCall(() => _api.counterSubmit(widget.studentId!, _term!, _sel.toList(), reason: reason, signedForm: true), ok: gs('acad_sent'));
      if (mounted) setState(() => _busy = false);
      if (r.ok) await _load();
      return;
    }
    setState(() => _busy = true);
    final r = await orgCall(() => _api.submit(_term!, _sel.toList()), ok: gs('acad_sent'));
    if (mounted) setState(() => _busy = false);
    if (r.ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    Widget body;
    if (_error == 'no_term') {
      body = AppEmpty(icon: Icons.event_busy_rounded, title: gs('acad_no_term'), message: gs('acad_no_term_sub'));
    } else if (_error != null && me == null) {
      body = AppEmpty(icon: Icons.cloud_off_rounded, title: gs('acad_error'), actionLabel: gs('acad_retry'), onAction: _load);
    } else if (me == null) {
      body = const AppListSkeleton();
    } else {
      body = GoRegBody(
        me: me,
        selected: _sel,
        validation: _v,
        counter: widget.studentId != null,
        busy: _busy,
        onToggle: (id, on) {
          setState(() => on ? _sel.add(id) : _sel.remove(id));
          _validate();
        },
        onSubmit: _submit,
      );
    }
    return OrgPushedPage(title: gs(widget.studentId == null ? 'acad_reg_title' : 'acad_counter_title'), width: AppWidth.reading, child: body);
  }
}

/// «شباك التسجيل»: pick a student, then the registration page for them.
Future<void> goOpenCounter(BuildContext context, int orgId) async {
  final p = await pickGovPerson(context, orgId, title: gs('sa_pick_student'), roles: const ['student']);
  if (p == null || !context.mounted) return;
  await goPush(context, GoRegPage(orgId: orgId, studentId: p.id));
}

// ═════ the advisor ═════

class GoAdvisorBody extends StatelessWidget {
  const GoAdvisorBody({super.key, required this.queue, this.onApproveClean, this.onOpen, this.onMessage});

  final GoAdvisorQueue queue;
  final VoidCallback? onApproveClean;
  final void Function(GoRegistration r)? onOpen;

  /// Writes to a student who has not registered.
  final void Function(int userId)? onMessage;

  @override
  Widget build(BuildContext context) {
    final q = queue;
    final waiting = [for (final r in q.rows) if (r.status == 'submitted') r];
    return ListView(padding: _pad, children: [
      GovTileGrid(children: [
        GovTile(icon: Icons.verified_rounded, title: gs('acad_tile_clean'), number: q.clean),
        GovTile(icon: Icons.manage_search_rounded, title: gs('acad_tile_review'), number: q.review),
        GovTile(icon: Icons.person_off_rounded, title: gs('acad_tile_unregistered'), number: q.unregistered),
      ]),
      _gap,
      AppButton(label: gs('acad_approve_clean'), icon: Icons.done_all_rounded, onPressed: q.clean == 0 ? null : onApproveClean),
      const SizedBox(height: AppSpace.md),
      if (q.isEmpty)
        AppEmpty(icon: Icons.groups_rounded, title: gs('acad_no_advisees'), message: gs('acad_no_advisees_sub'))
      else ...[
        if (waiting.isNotEmpty)
          GoSection(
            title: gs('acad_waiting'),
            child: Column(children: [
              for (final r in waiting)
                _card(context, [
                  Text(r.name, style: AppType.bodyStrong(context)),
                  _gap,
                  _chips([
                    GovStatusChip(label: gs(r.clean ? 'acad_clean' : 'acad_needs_look'), category: r.clean ? GovChipCategory.positive : GovChipCategory.withUnit),
                    if (r.load != null) AppStatusBadge(label: '${_hours(r.load!)} ${gs('acad_hours')}', dense: true),
                    if (r.origin == 'counter') AppStatusBadge(label: gs('acad_from_counter'), dense: true),
                  ]),
                ], onTap: onOpen == null ? null : () => onOpen!(r)),
            ]),
          ),
        if (q.notRegistered.isNotEmpty)
          GoSection(
            title: gs('acad_tile_unregistered'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final u in q.notRegistered)
                _card(context, [
                  Row(children: [
                    Expanded(child: Text(u.name, style: AppType.bodyStrong(context))),
                    if (onMessage != null) AppIconButton(icon: Icons.chat_bubble_outline_rounded, tooltip: t('مراسلة', 'Message'), onPressed: () => onMessage!(u.userId)),
                  ]),
                ]),
            ]),
          ),
      ],
    ]);
  }
}

class GoAdvisorPage extends StatelessWidget {
  const GoAdvisorPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_my_students'),
      child: GoLoader<(int?, GoAdvisorQueue)>(
        load: () async {
          final t = (await api.terms()).currentTerm?.id;
          return (t, t == null ? const GoAdvisorQueue() : await api.queue(t));
        },
        builder: (context, d, reload) => GoAdvisorBody(
          queue: d.$2,
          onApproveClean: d.$1 == null
              ? null
              : () async {
                  final r = await orgCall(() => api.approveClean(d.$1!));
                  if (r.ok) {
                    showAppNotice(gs('acad_approved_n').replaceAll('{n}', '${(r.data as Map)['approved']}'));
                    await reload();
                  }
                },
          onMessage: (id) => openChatWith(context, peerId: id, orgId: orgId),
          onOpen: (r) async {
            await goPush(context, GoRegDecidePage(orgId: orgId, regId: r.id));
            await reload();
          },
        ),
      ),
    );
  }
}

class GoRegDecideBody extends StatelessWidget {
  const GoRegDecideBody({super.key, required this.reg, this.onDecide});

  final GoRegistration reg;
  final void Function(String verdict)? onDecide;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      Text(reg.name, style: AppType.section(context)),
      _gap,
      GoRegStatusCard(reg: reg),
      if (reg.warnings.isNotEmpty) GoSection(title: gs('acad_warnings'), child: GoRuleList(items: reg.warnings, warning: true)),
      if (reg.canApprove && onDecide != null) ...[
        _gap,
        AppButton(label: gs('acad_approve'), icon: Icons.check_rounded, onPressed: () => onDecide!('approve')),
        _gap,
        AppButton(label: gs('acad_return'), variant: AppButtonVariant.secondary, onPressed: () => onDecide!('return')),
        _gap,
        AppButton(label: gs('acad_reject'), variant: AppButtonVariant.secondary, onPressed: () => onDecide!('reject')),
      ],
    ]);
  }
}

class GoRegDecidePage extends StatelessWidget {
  const GoRegDecidePage({super.key, required this.orgId, required this.regId});

  final int orgId;
  final int regId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_registration'),
      child: GoLoader<GoRegistration>(
        load: () => api.registration(regId),
        builder: (context, r, reload) => GoRegDecideBody(
          reg: r,
          onDecide: (v) async {
            String? reason;
            if (v != 'approve') {
              reason = await askText(context, title: gs('acad_reason_title'), hint: gs('acad_reason_hint'), multiline: true);
              if (reason == null || reason.isEmpty) return;
            }
            if ((await orgCall(() => api.decide(regId, v, reason: reason), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ distribution (the Advising Unit Head) ═════

class GoPoolBody extends StatelessWidget {
  const GoPoolBody({super.key, required this.preview, this.onFix, this.onConfirm, this.onAddAdvisor});

  final GoPoolPreview preview;
  final void Function(String key)? onFix;
  final VoidCallback? onConfirm;
  final VoidCallback? onAddAdvisor;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final c = context.colors;
    return ListView(padding: _pad, children: [
      _chips([
        AppStatusBadge(label: '${gs('acad_students')}: ${p.students}', dense: true),
        AppStatusBadge(label: '${gs('acad_cap')}: ${p.cap}', dense: true),
        GovStatusChip(label: gs('acad_pool_${p.status}') == 'gov.acad_pool_${p.status}' ? p.status : gs('acad_pool_${p.status}'), category: goAcadChip(p.status)),
      ]),
      _gap,
      if (p.unassigned > 0)
        GoNoticeLine(tone: AppTone.warning, icon: Icons.person_off_rounded, message: gs('acad_unassigned_n').replaceAll('{n}', '${p.unassigned}')),
      for (final f in p.fixes)
        if (f.cap != null && onFix != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: AppButton(label: gs('acad_fix_${f.key}').replaceAll('{n}', '${f.cap}'), variant: AppButtonVariant.secondary, onPressed: () => onFix!(f.key)),
          )
        else if (f.count != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(gs('acad_fix_add_advisors').replaceAll('{n}', '${f.count}'), style: AppType.meta(context)),
          ),
      GoSection(
        title: gs('acad_advisors'),
        trailing: onAddAdvisor == null ? null : IconButton(tooltip: gs('acad_add_advisor'), icon: const Icon(Icons.person_add_alt_rounded), onPressed: onAddAdvisor),
        child: p.bars.isEmpty
            ? AppEmpty(icon: Icons.groups_rounded, title: gs('acad_no_advisors'), message: gs('acad_no_advisors_sub'))
            : Column(children: [
                for (final b in p.bars)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(child: Text(b.name, style: AppType.body(context), overflow: TextOverflow.ellipsis)),
                        Text('${b.load} / ${b.cap}', style: AppType.bodyStrong(context)),
                      ]),
                      const SizedBox(height: AppSpace.xxs),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.chip),
                        child: LinearProgressIndicator(
                          value: b.cap == 0 ? 0 : (b.load / b.cap).clamp(0, 1).toDouble(),
                          color: b.load > b.cap ? c.danger : c.primary,
                          backgroundColor: c.primary.withValues(alpha: 0.12),
                        ),
                      ),
                    ]),
                  ),
              ]),
      ),
      _gap,
      AppButton(label: gs('acad_confirm_pool'), icon: Icons.task_alt_rounded, onPressed: p.canConfirm ? onConfirm : null),
      if (!p.canConfirm && p.unassigned > 0) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(gs('acad_confirm_disabled'), style: AppType.meta(context)),
      ],
    ]);
  }
}

class GoPoolPage extends StatelessWidget {
  const GoPoolPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_pool_title'),
      child: GoLoader<(String, GoPoolPreview)>(
        load: () async {
          final y = (await api.terms()).currentTerm?.year ?? '${DateTime.now().year}/${DateTime.now().year + 1}';
          return (y, await api.preview(y));
        },
        builder: (context, d, reload) => GoPoolBody(
          preview: d.$2,
          onFix: (k) async {
            if ((await orgCall(() => api.fix(d.$1, k))).ok) await reload();
          },
          onConfirm: () async {
            if ((await orgCall(() => api.confirmPool(d.$1), ok: gs('saved'))).ok) await reload();
          },
          onAddAdvisor: () async {
            final p = await pickGovPerson(context, orgId, title: gs('acad_add_advisor'), excludeIds: {for (final b in d.$2.bars) b.userId});
            if (p == null) return;
            final people = [for (final b in d.$2.bars) {'user_id': b.userId}, {'user_id': p.id, 'general': true}];
            if ((await orgCall(() => api.savePool(d.$1, people: people))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ a department's workspace ═════

class GoDeptBody extends StatelessWidget {
  const GoDeptBody({super.key, required this.home, this.offerings = const [], this.loads = const [], this.onOffer});

  final GoDeptHome home;
  final List<GoOfferingRow> offerings;
  final List<GoLoadPerson> loads;
  final void Function(GoOfferingRow row, String action)? onOffer;

  @override
  Widget build(BuildContext context) {
    final h = home;
    return ListView(padding: _pad, children: [
      Text(h.name, style: AppType.pageTitle(context)),
      _gap,
      _chips([
        AppStatusBadge(label: h.headTitle, icon: Icons.person_rounded, dense: true),
        if (h.programId == null) AppStatusBadge(label: gs('acad_no_program'), tone: AppTone.warning, dense: true),
      ]),
      _gap,
      Text(gs('acad_council_title_note').replaceAll('{t}', h.councilTitle), style: AppType.meta(context)),
      GoSection(
        title: gs('acad_offerings'),
        child: offerings.isEmpty
            ? AppEmpty(icon: Icons.menu_book_rounded, title: gs('acad_no_offerings'), message: gs('acad_no_offerings_sub'))
            : Column(children: [
                for (final o in offerings)
                  _card(context, [
                    Text([if (o.code.isNotEmpty) o.code, o.name].join(' · '), style: AppType.bodyStrong(context)),
                    _gap,
                    _chips([
                      AppStatusBadge(label: gs('acad_eligible_n').replaceAll('{n}', '${o.eligible}'), icon: Icons.groups_rounded, dense: true),
                      AppStatusBadge(label: gs('acad_sections_n').replaceAll('{n}', '${o.sections}'), dense: true),
                      if (o.status != null) GovStatusChip(label: gs('acad_offer_${o.status}'), category: goAcadChip(o.status!)),
                    ]),
                    if (h.isHead && o.nextAction != null && onOffer != null) ...[
                      _gap,
                      AppButton(label: gs('acad_offer_do_${o.nextAction}'), variant: AppButtonVariant.secondary, onPressed: () => onOffer!(o, o.nextAction!)),
                    ],
                  ]),
              ]),
      ),
      if (loads.isNotEmpty)
        GoSection(
          title: gs('acad_loads'),
          child: Column(children: [
            for (final p in loads)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(children: [
                  Expanded(child: Text(p.name, style: AppType.body(context), overflow: TextOverflow.ellipsis)),
                  Text(p.quota == null ? _hours(p.hours) : '${_hours(p.hours)} / ${p.quota}', style: AppType.bodyStrong(context)),
                  if (p.excess > 0) ...[
                    const SizedBox(width: AppSpace.xs),
                    AppStatusBadge(label: gs('acad_excess'), tone: AppTone.warning, dense: true),
                  ],
                ]),
              ),
          ]),
        ),
    ]);
  }
}

class GoDeptPage extends StatelessWidget {
  const GoDeptPage({super.key, required this.orgId, required this.deptId});

  final int orgId;
  final int deptId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_dept_title'),
      child: GoLoader<(GoDeptHome, int?, List<GoOfferingRow>, List<GoLoadPerson>)>(
        load: () async {
          final h = await api.dept(deptId);
          final t = (await api.terms()).currentTerm?.id;
          if (t == null) return (h, null, const <GoOfferingRow>[], const <GoLoadPerson>[]);
          return (h, t, await api.offerings(deptId, t), await api.loads(deptId, t));
        },
        builder: (context, d, reload) => GoDeptBody(
          home: d.$1,
          offerings: d.$3,
          loads: d.$4,
          onOffer: d.$2 == null
              ? null
              : (o, action) async {
                  String? ref;
                  if (action == 'council_approved') {
                    ref = await askText(context, title: gs('acad_council_ref'));
                    if (ref == null || ref.isEmpty) return;
                  }
                  if ((await orgCall(() => api.offer(deptId, d.$2!, o.courseId, action, ref: ref), ok: gs('saved'))).ok) await reload();
                },
        ),
      ),
    );
  }
}

// ═════ specialization rounds (the Vice Dean) ═════

class GoRoundsBody extends StatelessWidget {
  const GoRoundsBody({super.key, required this.rounds, this.onAction});

  final List<GoRound> rounds;
  final void Function(GoRound r, String action)? onAction;

  static String? _next(GoRound r) => switch (r.status) {
        'draft' => 'open',
        'open' => 'close',
        'closed' => 'compute',
        'computed' => r.canApprove ? 'approve' : null,
        'council_approved' => r.canPublish ? 'publish' : null,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) {
      return ListView(padding: _pad, children: [AppEmpty(icon: Icons.alt_route_rounded, title: gs('acad_no_rounds'), message: gs('acad_no_rounds_sub'))]);
    }
    return ListView(padding: _pad, children: [
      for (final r in rounds)
        _card(context, [
          Text('${gs('acad_round')} ${r.year}', style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            GovStatusChip(label: gs('acad_round_${r.status}'), category: goAcadChip(r.status)),
            AppStatusBadge(label: gs('acad_eligible_n').replaceAll('{n}', '${r.eligible}'), dense: true),
            AppStatusBadge(label: gs('acad_prefs_n').replaceAll('{n}', '${r.prefs}'), dense: true),
          ]),
          if (r.computed) ...[
            _gap,
            Text(gs('acad_placed_n').replaceAll('{n}', '${r.placed.length}'), style: AppType.body(context)),
            if (r.unplaced.isNotEmpty) ...[
              _gap,
              GoNoticeLine(tone: AppTone.warning, icon: Icons.person_off_rounded, message: '${gs('acad_unplaced')}: ${r.unplaced.join('، ')}'),
            ],
          ],
          if (_next(r) != null && onAction != null) ...[
            _gap,
            AppButton(label: gs('acad_round_do_${_next(r)}'), variant: AppButtonVariant.secondary, onPressed: () => onAction!(r, _next(r)!)),
          ],
        ]),
    ]);
  }
}

class GoRoundsPage extends StatelessWidget {
  const GoRoundsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_rounds_title'),
      child: GoLoader<List<GoRound>>(
        load: api.rounds,
        builder: (context, rs, reload) => GoRoundsBody(
          rounds: rs,
          onAction: (r, a) async {
            String? ref;
            if (a == 'approve') {
              ref = await askText(context, title: gs('acad_council_ref'));
              if (ref == null || ref.isEmpty) return;
            }
            if ((await orgCall(() => api.roundAction(r.id, a, councilRef: ref), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ specialization preferences (the student, REG-R14) ═════

/// The student's rounds: an open round shows the departments in the student's order with up / down moves and one
/// save; a closed round shows the saved order; a published round shows the placement. Plain values only.
class GoSpecPrefsBody extends StatelessWidget {
  const GoSpecPrefsBody({super.key, required this.rounds, required this.orders, this.onMove, this.onSave});

  final List<GoMyRound> rounds;
  final Map<int, List<int>> orders;
  final void Function(GoMyRound r, int from, int to)? onMove;
  final void Function(GoMyRound r)? onSave;

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) {
      return ListView(padding: _pad, children: [AppEmpty(icon: Icons.alt_route_rounded, title: gs('acad_spec_none'), message: gs('acad_spec_none_sub'))]);
    }
    return ListView(padding: _pad, children: [
      for (final r in rounds) _round(context, r, orders[r.id] ?? r.startOrder),
    ]);
  }

  Widget _round(BuildContext context, GoMyRound r, List<int> order) {
    final edit = r.canEdit && onMove != null;
    return _card(context, [
      Text('${gs('acad_round')} ${r.year}', style: AppType.bodyStrong(context)),
      _gap,
      _chips([GovStatusChip(label: gs('acad_round_${r.status}'), category: goAcadChip(r.status))]),
      _gap,
      if (r.placedDeptId != null)
        GoNoticeLine(tone: AppTone.success, icon: Icons.school_rounded, message: '${gs('acad_spec_placed')}: ${r.deptName(r.placedDeptId!)}')
      else ...[
        Text(gs(edit ? 'acad_spec_hint' : 'acad_spec_saved'), style: AppType.meta(context)),
        _gap,
        for (var i = 0; i < order.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: Row(children: [
              SizedBox(width: AppSpace.xl, child: Text('${i + 1}', style: AppType.bodyStrong(context))),
              Expanded(child: Text(r.deptName(order[i]), style: AppType.body(context))),
              if (edit) ...[
                IconButton(
                  tooltip: gs('acad_spec_up'),
                  icon: const Icon(Icons.arrow_upward_rounded),
                  onPressed: i == 0 ? null : () => onMove!(r, i, i - 1),
                ),
                IconButton(
                  tooltip: gs('acad_spec_down'),
                  icon: const Icon(Icons.arrow_downward_rounded),
                  onPressed: i == order.length - 1 ? null : () => onMove!(r, i, i + 1),
                ),
              ],
            ]),
          ),
        if (edit && onSave != null) ...[
          _gap,
          AppButton(label: gs('acad_spec_save'), onPressed: () => onSave!(r)),
        ],
      ],
    ]);
  }
}

class GoSpecPrefsPage extends StatefulWidget {
  const GoSpecPrefsPage({super.key, required this.orgId});

  final int orgId;

  @override
  State<GoSpecPrefsPage> createState() => _GoSpecPrefsPageState();
}

class _GoSpecPrefsPageState extends State<GoSpecPrefsPage> {
  final Map<int, List<int>> _orders = {};

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(widget.orgId);
    return OrgPushedPage(
      title: gs('acad_spec_title'),
      child: GoLoader<List<GoMyRound>>(
        load: api.myRounds,
        builder: (context, rs, reload) => GoSpecPrefsBody(
          rounds: rs,
          orders: _orders,
          onMove: (r, from, to) => setState(() {
            final o = [...(_orders[r.id] ?? r.startOrder)];
            o.insert(to, o.removeAt(from));
            _orders[r.id] = o;
          }),
          onSave: (r) async {
            if ((await orgCall(() => api.putPrefs(r.id, _orders[r.id] ?? r.startOrder), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ IT custody ═════

class GoVaultBody extends StatelessWidget {
  const GoVaultBody({super.key, required this.sets, this.onAction, this.onBrowse});

  final List<GoResultSet> sets;
  final void Function(GoResultSet s, String action)? onAction;
  final VoidCallback? onBrowse;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      if (onBrowse != null) ...[
        AppActionCard(icon: Icons.manage_search_rounded, title: gs('acad_it_browse'), subtitle: gs('acad_it_browse_sub'), onTap: onBrowse),
        const SizedBox(height: AppSpace.md),
      ],
      if (sets.isEmpty)
        AppEmpty(icon: Icons.inventory_2_rounded, title: gs('acad_vault_empty'), message: gs('acad_vault_empty_sub'))
      else
        for (final s in sets)
          _card(context, [
            Text('${s.scope} · ${gs('acad_version')} ${s.version}', style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              GovStatusChip(label: s.statusAr.isEmpty ? s.status : s.statusAr, category: goAcadChip(s.status)),
              AppStatusBadge(label: gs('acad_rows_n').replaceAll('{n}', '${s.rowCount}'), dense: true),
              if (s.approvalRef != null) AppStatusBadge(label: s.approvalRef!, icon: Icons.gavel_rounded, dense: true),
            ]),
            if (s.giver != null) ...[
              _gap,
              Text([gs('acad_handed_by'), s.giver!, if (s.receiver != null) '· ${gs('acad_received_by')} ${s.receiver}'].join(' '), style: AppType.meta(context)),
            ],
            if (s.nextAction != null && onAction != null) ...[
              _gap,
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                AppButton(label: gs('acad_custody_${s.nextAction}'), variant: AppButtonVariant.secondary, onPressed: () => onAction!(s, s.nextAction!)),
                if (s.status == 'handed') AppButton(label: gs('acad_custody_refuse'), variant: AppButtonVariant.secondary, onPressed: () => onAction!(s, 'refuse')),
              ]),
            ],
          ]),
    ]);
  }
}

class GoVaultPage extends StatelessWidget {
  const GoVaultPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return OrgPushedPage(
      title: gs('acad_vault_title'),
      child: GoLoader<List<GoResultSet>>(
        load: api.vault,
        builder: (context, sets, reload) => GoVaultBody(
          sets: sets,
          onBrowse: () async {
            final p = await pickGovPerson(context, orgId, title: gs('sa_pick_student'), roles: const ['student']);
            if (p != null && context.mounted) await goPush(context, GoItStudentPage(orgId: orgId, userId: p.id));
          },
          onAction: (s, a) async {
            String? reason;
            if (a == 'refuse') {
              reason = await askText(context, title: gs('acad_refuse_reason'), multiline: true);
              if (reason == null || reason.isEmpty) return;
            }
            if ((await orgCall(() => api.custody(s.id, a, reason: reason), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

/// The read-only data browser (REG-AC14): no control here changes a line or a grade.
class GoItStudentBody extends StatelessWidget {
  const GoItStudentBody({super.key, required this.student});

  final GoItStudent student;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: _pad, children: [
      Text(student.name, style: AppType.section(context)),
      _gap,
      GoNoticeLine(tone: AppTone.info, icon: Icons.visibility_rounded, message: gs('acad_read_only')),
      _gap,
      if (student.lines.isEmpty)
        AppEmpty(icon: Icons.menu_book_rounded, title: gs('acad_no_lines'))
      else
        for (final l in student.lines)
          _card(context, [
            Row(children: [
              Expanded(child: Text(l.course, style: AppType.body(context))),
              if (l.letter != null) Text(l.letter!, style: AppType.bodyStrong(context)),
            ]),
            Text(gs('acad_line_${l.status}') == 'gov.acad_line_${l.status}' ? l.status : gs('acad_line_${l.status}'), style: AppType.meta(context)),
          ]),
    ]);
  }
}

class GoItStudentPage extends StatelessWidget {
  const GoItStudentPage({super.key, required this.orgId, required this.userId});

  final int orgId;
  final int userId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('acad_it_browse'),
        child: GoLoader<GoItStudent>(load: () => GoAcadApi(orgId).itStudent(userId), builder: (context, s, _) => GoItStudentBody(student: s)),
      );
}

// ═════ entry points ═════

/// The cards a unit's Overview adds for B5 units (department, advising, IT, Student Affairs' counter).
List<Widget> goAcadUnitCards(BuildContext context, int orgId, GoUnit u) => [
      if (u.templateKeys.contains('academic_department'))
        AppActionCard(icon: Icons.school_rounded, title: gs('acad_dept_title'), subtitle: gs('acad_dept_sub'), onTap: () => goPush(context, GoDeptPage(orgId: orgId, deptId: u.id))),
      if (u.templateKeys.contains('academic_advising')) ...[
        AppActionCard(icon: Icons.diversity_3_rounded, title: gs('acad_pool_title'), subtitle: gs('acad_pool_sub'), onTap: () => goPush(context, GoPoolPage(orgId: orgId))),
        _gap,
        AppActionCard(icon: Icons.alt_route_rounded, title: gs('acad_rounds_title'), subtitle: gs('acad_rounds_sub'), onTap: () => goPush(context, GoRoundsPage(orgId: orgId))),
      ],
      if (u.templateKeys.contains('it_unit'))
        AppActionCard(icon: Icons.inventory_2_rounded, title: gs('acad_vault_title'), subtitle: gs('acad_vault_sub'), onTap: () => goPush(context, GoVaultPage(orgId: orgId))),
      if (u.templateKeys.contains('student_affairs'))
        AppActionCard(icon: Icons.point_of_sale_rounded, title: gs('acad_counter_title'), subtitle: gs('acad_counter_sub'), onTap: () => goOpenCounter(context, orgId)),
    ];

/// The home cards: «التسجيل» for a student (not [staff], no advisees), «طلابي» for an advisor; each hides itself
/// when it has nothing to show.
class GoAcadHomeCards extends StatelessWidget {
  const GoAcadHomeCards({super.key, required this.orgId, required this.staff});

  final int orgId;
  final bool staff;

  @override
  Widget build(BuildContext context) {
    final api = GoAcadApi(orgId);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!staff) _GoSpecCard(orgId: orgId),
      _regCards(api),
    ]);
  }

  Widget _regCards(GoAcadApi api) {
    return FutureBuilder<(GoTerm?, GoAdvisorQueue?)>(
      future: () async {
        try {
          final t = (await api.terms()).currentTerm;
          if (t == null) return (null, null);
          GoAdvisorQueue? q;
          try {
            q = await api.queue(t.id);          // an advisor is any member with advisees, staff or not
          } catch (_) {
            q = null;
          }
          return (t, q);
        } catch (_) {
          return (null, null);
        }
      }(),
      builder: (context, s) {
        final t = s.data?.$1;
        final q = s.data?.$2;
        if (t == null) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!staff && t.open && (q == null || q.isEmpty)) ...[
            AppActionCard(icon: Icons.app_registration_rounded, title: gs('acad_reg_title'), subtitle: '${gs('acad_term')} ${t.year}', onTap: () => goPush(context, GoRegPage(orgId: orgId))),
            _gap,
          ],
          if (q != null && !q.isEmpty) ...[
            AppActionCard(
              icon: Icons.groups_rounded,
              title: gs('acad_my_students'),
              subtitle: gs('acad_waiting_n').replaceAll('{n}', '${q.clean + q.review}'),
              onTap: () => goPush(context, GoAdvisorPage(orgId: orgId)),
            ),
            _gap,
          ],
        ]);
      },
    );
  }
}

/// «رغبات التخصص» on a student's home: shown only while the student has a round (open, closed or published).
class _GoSpecCard extends StatelessWidget {
  const _GoSpecCard({required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<GoMyRound>>(
        future: () async {
          try {
            return await GoAcadApi(orgId).myRounds();
          } catch (_) {
            return const <GoMyRound>[];
          }
        }(),
        builder: (context, s) {
          final rs = s.data ?? const <GoMyRound>[];
          if (rs.isEmpty) return const SizedBox.shrink();
          final r = rs.first;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppActionCard(
              icon: Icons.alt_route_rounded,
              title: gs('acad_spec_title'),
              subtitle: gs('acad_round_${r.status}'),
              onTap: () => goPush(context, GoSpecPrefsPage(orgId: orgId)),
            ),
          );
        },
      );
}
