// lib/features/courses/projects/prj_teams_page.dart — «الفرق» of one project (staff). ONE `GET …/{pid}/teams` on open;
// every change answers the new teams (random / lock) or reloads once (create / update / delete / unlock).
//
//   ┌ header: back · «فرق المشروع» · project title · primary «فريق جديد» (group projects)
//   ├ summary chips (teams · without a team) · «وزّع عشوائيًا» · «اقفل الفرق»
//   ├ «بلا فريق»: one row a student, «أضف إلى فريق» (or «افتح له المشروع» while it is still locked for them)
//   └ team cards (1 / 2 / 3 columns): name · status · lock · «٣ من ٤» · members (leader first) · own deadline
//
// [PrjTeamsView] is the plain-values body (what the layout test pumps); [PrjTeamsPage] loads and acts.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'prj_api.dart';
import 'prj_editor_form.dart' show pickPrjDateTime;
import 'prj_models.dart';
import 'prj_texts.dart';

/// Card columns by the body's width.
const double _kTwoColumns = 620;
const double _kThreeColumns = 980;

String prjTeamName(PrjTeam team) => team.displayName((n) => t('الفريق $n', 'Team $n'));

String prjMembersOf(int count, int max) => t('$count من $max', '$count of $max');

AppTone prjTeamStatusTone(PrjTeamStatus s) => switch (s) {
      PrjTeamStatus.notSubmitted => AppTone.neutral,
      PrjTeamStatus.submitted => AppTone.info,
      PrjTeamStatus.returned => AppTone.warning,
      PrjTeamStatus.graded => AppTone.brand,
      PrjTeamStatus.published => AppTone.success,
    };

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '؟';
  return parts.length == 1 ? parts.first.characters.first : '${parts.first.characters.first}${parts[1].characters.first}';
}

/// A small initials disc (the payloads' avatars are optional; the initials always work offline).
class PrjInitials extends StatelessWidget {
  const PrjInitials({super.key, required this.name, this.muted = false});
  final String name;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        width: AppIconSize.xl,
        height: AppIconSize.xl,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: muted ? c.inputBg : c.primaryWash),
        child: Text(_initials(name), style: AppType.meta(context).copyWith(color: muted ? c.textMedium : c.primary, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// ── the body from plain values ───────────────────────────────────────────────

class PrjTeamsView extends StatelessWidget {
  const PrjTeamsView({
    super.key,
    required this.body,
    required this.isGroup,
    required this.teamMax,
    this.canManage = true,
    this.onNewTeam,
    this.onRandom,
    this.onLockAll,
    this.onTeam,
    this.onAssign,
    this.onUnlock,
  });

  final PrjTeamsBody body;
  final bool isGroup;
  final int teamMax;
  final bool canManage;
  final AppAsyncCallback? onNewTeam;
  final AppAsyncCallback? onRandom;
  final AppAsyncCallback? onLockAll;
  final ValueChanged<PrjTeam>? onTeam;
  final ValueChanged<PrjMember>? onAssign;
  final ValueChanged<PrjMember>? onUnlock;

  @override
  Widget build(BuildContext context) {
    final teams = body.teams;
    final waiting = body.unassigned;
    final unlockedWaiting = waiting.where((m) => m.unlocked).length;
    final allLocked = teams.isNotEmpty && teams.every((x) => x.locked);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        AppStatusBadge(
          label: isGroup
              ? countText(teams.length, ar1: 'فريق واحد', ar2: 'فريقان', arFew: 'فرق', arMany: 'فريقًا', en1: '1 team', en: 'teams')
              : countText(teams.length, ar1: 'طالب واحد', ar2: 'طالبان', arFew: 'طلاب', arMany: 'طالبًا', en1: '1 student', en: 'students'),
          tone: AppTone.info,
          icon: isGroup ? Icons.groups_2_outlined : Icons.person_outline_rounded,
        ),
        if (waiting.isNotEmpty)
          AppStatusBadge(
            label: isGroup ? t('${waiting.length} بدون فريق', '${waiting.length} without a team') : t('${waiting.length} ما بدأ', '${waiting.length} not started'),
            tone: AppTone.warning,
          ),
        if (allLocked) AppStatusBadge(label: t('الفرق مقفلة', 'Teams locked'), tone: AppTone.neutral, icon: Icons.lock_outline_rounded),
      ]),
      if (canManage && (isGroup || teams.isNotEmpty)) ...[
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (isGroup)
            AppButton.secondary(
              key: const ValueKey('prj.teams.random'),
              label: t('وزّع عشوائيًا', 'Split randomly'),
              icon: Icons.shuffle_rounded,
              onPressed: unlockedWaiting >= 2 ? onRandom : null,
            ),
          if (teams.isNotEmpty)
            AppButton.ghost(
              key: const ValueKey('prj.teams.lock'),
              label: t('اقفل الفرق', 'Lock the teams'),
              icon: Icons.lock_outline_rounded,
              onPressed: allLocked ? null : onLockAll,
            ),
        ]),
      ],
      if (waiting.isNotEmpty)
        AppSection(
          title: isGroup ? t('بدون فريق', 'Without a team') : t('للحين ما بدأ', 'Not started yet'),
          subtitle: isGroup
              ? t('الطلاب اللي انفتح لهم المشروع وما انضموا لفريق', 'Students the project is open to who are in no team')
              : t('يبدأ الطالب عند أول فتح للمشروع', 'A student starts when they first open the project'),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            child: Column(children: [
              for (var i = 0; i < waiting.length; i++) ...[
                if (i > 0) Divider(height: AppBorder.hairline, color: context.colors.divider),
                _WaitingRow(
                  member: waiting[i],
                  canManage: canManage,
                  isGroup: isGroup,
                  onAssign: onAssign == null ? null : () => onAssign!(waiting[i]),
                  onUnlock: onUnlock == null ? null : () => onUnlock!(waiting[i]),
                ),
              ],
            ]),
          ),
        ),
      AppSection(
        title: isGroup ? t('الفرق', 'Teams') : t('الطلاب', 'Students'),
        child: teams.isEmpty
            ? AppEmpty(
                icon: Icons.groups_2_outlined,
                tone: AppBlockTone.sky,
                title: isGroup ? t('للحين ما فيه فرق', 'No teams yet') : t('للحين ما بدأ أحد', 'Nobody has started yet'),
                message: isGroup
                    ? t('كوّن فريقًا، أو وزّع الطلاب عشوائيًا، أو اترك الطلاب يكوّنونها برمز', 'Form a team, split the students randomly, or let students form them with a code')
                    : t('يظهر الطالب هنا عند أول فتح للمشروع', 'A student shows here when they first open the project'),
                actionLabel: isGroup && canManage ? t('فريق جديد', 'New team') : null,
                onAction: isGroup && canManage && onNewTeam != null ? () => onNewTeam!() : null,
              )
            : LayoutBuilder(builder: (context, box) {
                final cols = box.maxWidth >= _kThreeColumns ? 3 : box.maxWidth >= _kTwoColumns ? 2 : 1;
                final w = (box.maxWidth - AppSpace.sm * (cols - 1)) / cols;
                return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                  for (final team in teams)
                    SizedBox(
                      width: w,
                      child: PrjTeamCard(team: team, teamMax: teamMax, isGroup: isGroup, onTap: canManage && onTeam != null ? () => onTeam!(team) : null),
                    ),
                ]);
              }),
      ),
    ]);
  }
}

class _WaitingRow extends StatelessWidget {
  const _WaitingRow({required this.member, required this.canManage, required this.isGroup, this.onAssign, this.onUnlock});
  final PrjMember member;
  final bool canManage;
  final bool isGroup;
  final VoidCallback? onAssign;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = member.name.trim().isEmpty ? '#${member.id}' : member.name.trim();
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xxs,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              PrjInitials(name: name, muted: !member.unlocked),
              AppSpace.gapSm,
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (!member.unlocked)
                    Text(t('المشروع مقفل عليه: ما خلّص المتطلبات', 'Still locked for them: requirements not met'),
                        style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
              ),
            ]),
            if (canManage)
              member.unlocked
                  ? (isGroup
                      ? AppButton.tonal(
                          key: ValueKey('prj.teams.assign.${member.id}'),
                          label: t('أضف إلى فريق', 'Add to a team'),
                          icon: Icons.group_add_outlined,
                          size: AppButtonSize.sm,
                          onPressed: onAssign,
                        )
                      : const SizedBox.shrink())
                  : AppButton.ghost(
                      key: ValueKey('prj.teams.unlock.${member.id}'),
                      label: t('افتح له المشروع', 'Open it for them'),
                      icon: Icons.lock_open_rounded,
                      size: AppButtonSize.sm,
                      onPressed: onUnlock,
                    ),
          ],
        ),
      ),
    );
  }
}

/// One team: name, status, lock, size, members (leader first), its own deadline. Tappable for the staff who manage.
class PrjTeamCard extends StatelessWidget {
  const PrjTeamCard({super.key, required this.team, required this.teamMax, this.isGroup = true, this.onTap});
  final PrjTeam team;
  final int teamMax;
  final bool isGroup;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final members = [...team.members]..sort((a, b) => (b.isLeader ? 1 : 0) - (a.isLeader ? 1 : 0));
    final title = isGroup ? prjTeamName(team) : (members.isEmpty ? prjTeamName(team) : members.first.name);
    return AppCard(
      key: ValueKey('prj.team.${team.id}'),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(title, style: AppType.section(context), maxLines: 2, overflow: TextOverflow.ellipsis)),
          if (team.locked) ...[
            AppSpace.gapXs,
            Tooltip(
              message: t('الفريق مقفل', 'The team is locked'),
              child: Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
            ),
          ],
        ]),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          AppStatusBadge(label: prjTeamStatusLabel(team.status), tone: prjTeamStatusTone(team.status), dense: true),
          if (isGroup)
            AppStatusBadge(
              label: prjMembersOf(team.members.length, teamMax),
              tone: team.members.length >= teamMax ? AppTone.success : AppTone.neutral,
              icon: Icons.people_outline_rounded,
              dense: true,
            ),
        ]),
        if (isGroup && members.isNotEmpty) ...[
          AppSpace.gapSm,
          for (final m in members)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xxs),
              child: Row(children: [
                PrjInitials(name: m.name),
                AppSpace.gapXs,
                Expanded(child: Text(m.name, style: AppType.body(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (m.isLeader) ...[
                  AppSpace.gapXs,
                  Text(t('القائد', 'Leader'), style: AppType.meta(context).copyWith(color: c.textMedium)),
                ],
              ]),
            ),
        ],
        if (team.dueOverrideAt != null) ...[
          AppSpace.gapXs,
          Row(children: [
            Icon(Icons.event_outlined, size: AppIconSize.sm, color: c.textMedium),
            AppSpace.gapXs,
            Expanded(
              child: Text(t('موعده الخاص: ${AppTime.dateTime(team.dueOverrideAt!)}', 'Own deadline: ${AppTime.dateTime(team.dueOverrideAt!)}'),
                  style: AppType.meta(context)),
            ),
          ]),
        ],
      ]),
    );
  }
}

// ── the page ─────────────────────────────────────────────────────────────────

class PrjTeamsPage extends StatefulWidget {
  const PrjTeamsPage({
    super.key,
    required this.courseId,
    required this.projectId,
    required this.api,
    this.title = '',
    this.isGroup = true,
    this.teamMin = 2,
    this.teamMax = 4,
    this.canManage = true,
  });

  final int courseId;
  final int projectId;
  final PrjApi api;
  final String title;
  final bool isGroup;
  final int teamMin;
  final int teamMax;
  final bool canManage;

  @override
  State<PrjTeamsPage> createState() => _PrjTeamsPageState();
}

class _PrjTeamsPageState extends State<PrjTeamsPage> {
  PrjTeamsBody? _body;
  Object? _error;
  bool _loading = true;

  int get _cid => widget.courseId;
  int get _pid => widget.projectId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final b = await widget.api.teams(_cid, _pid);
      if (!mounted) return;
      setState(() {
        _body = b;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Runs [call]; a failure is a toast with the project's sentence. True on success.
  Future<bool> _act(Future<void> Function() call, {String? done}) async {
    try {
      await call();
      if (done != null) showAppNotice(done);
      return true;
    } catch (e) {
      showAppNotice(e is ApiException ? prjErrorMessage(e) : appErrorMessage(e), error: true);
      return false;
    }
  }

  Future<void> _saveTeam(PrjTeam team, {String? name, List<int>? ids, bool? locked, DateTime? due, bool clearDue = false}) async {
    await _act(() async {
      final r = await widget.api.updateTeam(_cid, _pid, team.id,
          name: name ?? team.name,
          studentIds: ids ?? [for (final m in team.members) m.id],
          locked: locked ?? team.locked,
          dueOverrideAt: clearDue ? null : (due ?? team.dueOverrideAt));
      final w = prjTeamWarningText(r.warning);
      if (w != null) showAppNotice(w);
    });
    await _load();
  }

  Future<void> _assign(PrjMember m) async {
    final body = _body;
    if (body == null) return;
    final open = [for (final x in body.teams) if (x.members.length < widget.teamMax) x];
    const newTeam = -1;
    final picked = await showAppPickSheet<int>(context,
        title: t('أضف «${m.name}» إلى', 'Add “${m.name}” to'),
        options: {
          for (final x in open) x.id: '${prjTeamName(x)} · ${prjMembersOf(x.members.length, widget.teamMax)}',
          newTeam: t('فريق جديد', 'A new team'),
        });
    if (picked == null || !mounted) return;
    if (picked == newTeam) {
      await _act(() => widget.api.createTeam(_cid, _pid, name: '', studentIds: [m.id]), done: t('كُوِّن فريق جديد', 'A new team was formed'));
      await _load();
      return;
    }
    final team = open.firstWhere((x) => x.id == picked);
    await _saveTeam(team, ids: [for (final x in team.members) x.id, m.id]);
  }

  Future<void> _newTeam() async {
    final body = _body;
    if (body == null) return;
    final r = await showAppSheet<(String, List<int>)>(
        context, (_) => PrjNewTeamSheet(students: [for (final m in body.unassigned) if (m.unlocked) m], teamMax: widget.teamMax));
    if (r == null || !mounted) return;
    await _act(() => widget.api.createTeam(_cid, _pid, name: r.$1, studentIds: r.$2), done: t('كُوِّن الفريق', 'The team was formed'));
    await _load();
  }

  Future<void> _random() async {
    final body = _body;
    if (body == null) return;
    final n = body.unassigned.where((m) => m.unlocked).length;
    final size = await showAppSheet<int>(context, (_) => PrjRandomSheet(students: n, teamMin: widget.teamMin, teamMax: widget.teamMax));
    if (size == null || !mounted) return;
    await _act(() async {
      final b = await widget.api.randomTeams(_cid, _pid, size);
      if (mounted) setState(() => _body = b);
    }, done: t('وُزّع الطلاب على الفرق', 'The students were split into teams'));
  }

  Future<void> _lockAll() async {
    final ok = await appConfirm(context,
        message: t('تقفل كل الفرق؟ الطلاب ما بيقدرون ينضمون أو يطلعون، وتقدر للحين تنقل الطلاب.',
            'Lock every team? Students can no longer join or leave; you can still move students.'),
        confirmLabel: t('اقفل الفرق', 'Lock the teams'));
    if (!ok || !mounted) return;
    await _act(() async {
      final b = await widget.api.lockTeams(_cid, _pid);
      if (mounted) setState(() => _body = b);
    }, done: t('قُفلت الفرق', 'The teams are locked'));
  }

  Future<void> _unlock(PrjMember m) async {
    final ok = await appConfirm(context,
        message: t('افتح المشروع لـ«${m.name}» قبل أن يُنجز المتطلبات؟ يُسجَّل ذلك باسمك.',
            'Open the project for “${m.name}” before they meet the requirements? This is recorded under your name.'),
        confirmLabel: t('افتح له', 'Open it'));
    if (!ok || !mounted) return;
    await _act(() => widget.api.unlock(_cid, _pid, m.id), done: t('فُتح المشروع للطالب', 'The project is open for the student'));
    await _load();
  }

  Future<void> _team(PrjTeam team) async {
    final r = await showAppSheet<PrjTeamEdit>(context, (_) => PrjTeamSheet(team: team, isGroup: widget.isGroup));
    if (r == null || !mounted) return;
    if (r.delete) {
      final ok = await appConfirm(context,
          danger: true,
          message: t('تحذف «${prjTeamName(team)}»؟ أعضاؤه بيرجعون بدون فريق.', 'Delete “${prjTeamName(team)}”? Its members go back to no team.'),
          confirmLabel: t('احذف', 'Delete'));
      if (!ok || !mounted) return;
      await _act(() => widget.api.deleteTeam(_cid, _pid, team.id), done: t('حُذف الفريق', 'The team was deleted'));
      await _load();
      return;
    }
    await _saveTeam(team, name: r.name, ids: r.studentIds, locked: r.locked, due: r.dueOverrideAt, clearDue: r.dueOverrideAt == null);
  }

  @override
  Widget build(BuildContext context) {
    final body = _body;
    return BasePage(
      useWebCard: true,
      width: AppWidth.wide,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppPageHeader(
            title: widget.isGroup ? t('فرق المشروع', 'Project teams') : t('طلاب المشروع', 'Project students'),
            subtitle: widget.title.trim().isEmpty ? null : widget.title.trim(),
            icon: Icons.groups_2_outlined,
            onBack: () => Navigator.maybePop(context),
            onRefresh: _load,
            primaryAction: widget.isGroup && widget.canManage && body != null
                ? AppButton.primary(key: const ValueKey('prj.teams.new'), label: t('فريق جديد', 'New team'), icon: Icons.add_rounded, onPressed: _newTeam)
                : null,
          ),
          Expanded(
            child: body == null
                ? (_error != null && !_loading
                    ? AppErrorState(message: _error is ApiException ? prjErrorMessage(_error as ApiException) : null, onRetry: _load)
                    : const AppListSkeleton(items: 4))
                : AppRefresh(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
                      children: [
                        PrjTeamsView(
                          body: body,
                          isGroup: widget.isGroup,
                          teamMax: widget.teamMax,
                          canManage: widget.canManage,
                          onNewTeam: _newTeam,
                          onRandom: _random,
                          onLockAll: _lockAll,
                          onTeam: _team,
                          onAssign: _assign,
                          onUnlock: _unlock,
                        ),
                      ],
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}

// ── sheets ───────────────────────────────────────────────────────────────────

/// «فريق جديد»: a name (optional: «الفريق ٣») and who is in it, from the students without a team.
class PrjNewTeamSheet extends StatefulWidget {
  const PrjNewTeamSheet({super.key, required this.students, required this.teamMax});
  final List<PrjMember> students;
  final int teamMax;

  @override
  State<PrjNewTeamSheet> createState() => _PrjNewTeamSheetState();
}

class _PrjNewTeamSheetState extends State<PrjNewTeamSheet> {
  final _name = TextEditingController();
  final _picked = <int>{};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = _picked.length >= widget.teamMax;
    return AppSheetContent(
      title: t('فريق جديد', 'New team'),
      icon: Icons.group_add_outlined,
      footer: AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('prj.teams.new.save'),
          label: t('كوّن الفريق', 'Form the team'),
          onPressed: () => Navigator.of(context).pop((_name.text.trim(), _picked.toList())),
        ),
        secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
      ),
      children: [
        AppField(
          controller: _name,
          label: t('اسم الفريق (اختياري)', 'Team name (optional)'),
          hint: t('يُرقَّم تلقائيًا إن تركته فارغًا', 'Numbered for you when left empty'),
          maxLength: 80,
        ),
        Text(t('الأعضاء · ${prjMembersOf(_picked.length, widget.teamMax)}', 'Members · ${prjMembersOf(_picked.length, widget.teamMax)}'),
            style: AppType.label(context)),
        AppSpace.gapXs,
        if (widget.students.isEmpty)
          Text(t('ما فيه طلاب بدون فريق الحين، وتقدر تضيفهم بعدين', 'No students without a team right now; you can add them later'),
              style: AppType.body(context).copyWith(color: context.colors.textMedium))
        else
          for (final m in widget.students)
            CheckboxListTile(
              key: ValueKey('prj.teams.new.${m.id}'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _picked.contains(m.id),
              title: Text(m.name, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis),
              onChanged: !_picked.contains(m.id) && full
                  ? null
                  : (v) => setState(() => v == true ? _picked.add(m.id) : _picked.remove(m.id)),
            ),
      ],
    );
  }
}

/// «وزّع عشوائيًا»: the team size, and how many teams that makes.
class PrjRandomSheet extends StatefulWidget {
  const PrjRandomSheet({super.key, required this.students, required this.teamMin, required this.teamMax});
  final int students;
  final int teamMin;
  final int teamMax;

  @override
  State<PrjRandomSheet> createState() => _PrjRandomSheetState();
}

class _PrjRandomSheetState extends State<PrjRandomSheet> {
  late int _size = widget.teamMax.clamp(2, 10);

  @override
  Widget build(BuildContext context) {
    final teams = _size <= 0 ? 0 : (widget.students / _size).ceil();
    return AppSheetContent(
      title: t('وزّع عشوائيًا', 'Split randomly'),
      icon: Icons.shuffle_rounded,
      subtitle: t('${widget.students} طالب انفتح لهم المشروع بدون فريق', '${widget.students} students the project is open to, in no team'),
      footer: AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('prj.teams.random.go'),
          label: t('وزّع', 'Split'),
          onPressed: widget.students < 1 ? null : () => Navigator.of(context).pop(_size),
        ),
        secondary: [AppButton.ghost(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.of(context).pop())],
      ),
      children: [
        AppNumberField(
          key: const ValueKey('prj.teams.random.size'),
          initialValue: _size,
          label: t('عدد أعضاء الفريق', 'Students per team'),
          min: widget.teamMin.clamp(1, 10),
          max: widget.teamMax.clamp(1, 10),
          onChanged: (v) => setState(() => _size = (v ?? _size).toInt()),
        ),
        Text(
          t('يصير نحو $teams ${teams == 1 ? 'فريق' : 'فرق'}، ولا يُمسّ الطلاب الذين في فرق', 'About $teams teams; students already in a team stay where they are'),
          style: AppType.body(context).copyWith(color: context.colors.textMedium),
        ),
      ],
    );
  }
}

/// What the team sheet asks for.
class PrjTeamEdit {
  const PrjTeamEdit({required this.name, required this.studentIds, required this.locked, this.dueOverrideAt, this.delete = false});
  final String name;
  final List<int> studentIds;
  final bool locked;
  final DateTime? dueOverrideAt;
  final bool delete;
}

/// One team: rename, lock, its own deadline, remove members, delete. Pops a [PrjTeamEdit].
class PrjTeamSheet extends StatefulWidget {
  const PrjTeamSheet({super.key, required this.team, this.isGroup = true});
  final PrjTeam team;
  final bool isGroup;

  @override
  State<PrjTeamSheet> createState() => _PrjTeamSheetState();
}

class _PrjTeamSheetState extends State<PrjTeamSheet> {
  late final _name = TextEditingController(text: widget.team.name);
  late bool _locked = widget.team.locked;
  late DateTime? _due = widget.team.dueOverrideAt;
  late final List<PrjMember> _members = [...widget.team.members];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pop({bool delete = false}) => Navigator.of(context).pop(PrjTeamEdit(
        name: _name.text.trim(),
        studentIds: [for (final m in _members) m.id],
        locked: _locked,
        dueOverrideAt: _due,
        delete: delete,
      ));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: widget.isGroup ? prjTeamName(widget.team) : (widget.team.members.isEmpty ? prjTeamName(widget.team) : widget.team.members.first.name),
      icon: Icons.groups_2_outlined,
      footer: AppButtonRow(
        primary: AppButton.primary(key: const ValueKey('prj.team.save'), label: t('احفظ', 'Save'), onPressed: () => _pop()),
        secondary: [
          if (widget.isGroup)
            AppButton.danger(key: const ValueKey('prj.team.delete'), label: t('احذف الفريق', 'Delete team'), onPressed: () => _pop(delete: true)),
        ],
      ),
      children: [
        if (widget.isGroup)
          AppField(controller: _name, label: t('اسم الفريق', 'Team name'), hint: prjTeamName(widget.team), maxLength: 80),
        AppSwitchTile(
          key: const ValueKey('prj.team.locked'),
          title: t('الفريق مقفل', 'Team locked'),
          subtitle: t('ما أحد ينضم له ولا يطلع منه', 'Nobody joins or leaves it'),
          icon: Icons.lock_outline_rounded,
          value: _locked,
          onChanged: (v) => setState(() => _locked = v),
        ),
        AppSpace.gapXs,
        Text(t('موعد تسليم خاص', 'Own deadline'), style: AppType.label(context)),
        const SizedBox(height: AppSpace.xxs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppButton.secondary(
            key: const ValueKey('prj.team.due'),
            label: _due == null ? t('كموعد المشروع', 'As the project') : AppTime.dateTime(_due!),
            icon: Icons.event_outlined,
            onPressed: () async {
              final d = await pickPrjDateTime(context, _due);
              if (d != null && mounted) setState(() => _due = d);
            },
          ),
          if (_due != null) AppButton.ghost(label: t('ألغِ الموعد الخاص', 'Clear'), onPressed: () => setState(() => _due = null)),
        ]),
        if (widget.isGroup) ...[
          AppSpace.gapMd,
          Text(t('الأعضاء', 'Members'), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xxs),
          if (_members.isEmpty)
            Text(t('ما فيه أعضاء', 'No members'), style: AppType.body(context).copyWith(color: c.textMedium))
          else
            for (final m in _members)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Row(children: [
                  PrjInitials(name: m.name),
                  AppSpace.gapSm,
                  Expanded(child: Text(m.name, style: AppType.row(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  AppIconButton(
                    key: ValueKey('prj.team.remove.${m.id}'),
                    icon: Icons.person_remove_outlined,
                    tooltip: t('أخرجه من الفريق', 'Remove from the team'),
                    danger: true,
                    onPressed: () => setState(() => _members.removeWhere((x) => x.id == m.id)),
                  ),
                ]),
              ),
          if (widget.team.status != PrjTeamStatus.notSubmitted)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Text(t('هذا الفريق سلّم: تغيير الأعضاء الحين يبي له مراجعة الدرجات', 'This team submitted: changing members now needs a grade review'),
                  style: AppType.meta(context).copyWith(color: c.warning)),
            ),
        ],
      ],
    );
  }
}
