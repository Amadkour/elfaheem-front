// lib/features/courses/projects/prj_student_page.dart — the student's project page (D-2760): hero (title, brief, state,
// deadline), the actions («افتح مساحة العمل» / «سلّم المشروع»), the description, attachments, the rubric, the team card,
// the submissions and, once published, the grade. A locked project shows ONLY [PrjLockedCardView].
//
// [PrjStudentBody] takes plain values (the layout test pumps it); [PrjStudentPage] loads `GET …/{pid}/me` through a
// [PrjApi] and runs the team / submit calls. The workspace is another package's page: «افتح مساحة العمل» calls
// [onOpenWorkspace]. The description is plain text until the integration passes [descriptionBuilder] (the markdown view).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_icons.dart' show DirIcons;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'prj_api.dart';
import 'prj_course_section.dart';
import 'prj_grade_card.dart';
import 'prj_locked_card.dart';
import 'prj_models.dart';
import 'prj_submit_sheet.dart';
import 'prj_team_join_sheet.dart';
import 'prj_texts.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// Draws the description (markdown) — F4's `prj_markdown_view` plugs in here.
typedef PrjDescriptionBuilder = Widget Function(BuildContext context, String markdown);

/// The page: loads, then [PrjStudentBody] (or the locked card).
class PrjStudentPage extends StatefulWidget {
  const PrjStudentPage({
    super.key,
    required this.courseId,
    required this.projectId,
    required this.api,
    this.onOpenWorkspace,
    this.onOpenTarget,
    this.descriptionBuilder,
  });

  final int courseId;
  final int projectId;
  final PrjApi api;

  /// «افتح مساحة العمل» (the workspace page).
  final void Function(PrjMeUnlocked me)? onOpenWorkspace;
  final void Function(PrjTarget target)? onOpenTarget;
  final PrjDescriptionBuilder? descriptionBuilder;

  @override
  State<PrjStudentPage> createState() => _PrjStudentPageState();
}

class _PrjStudentPageState extends State<PrjStudentPage> {
  PrjMe? _me;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _me == null;
      _error = null;
    });
    try {
      final m = await widget.api.me(widget.courseId, widget.projectId);
      if (mounted) {
        setState(() {
          _me = m;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  /// A call that answers the refreshed `/me`; a failure is a toast in its own sentence.
  Future<void> _act(Future<PrjMe> Function() call) async {
    try {
      final m = await call();
      if (mounted) setState(() => _me = m);
    } catch (e) {
      showAppNotice(prjFailText(e), error: true);
    }
  }

  Future<void> _openAttachment(PrjAttachment a) async {
    try {
      final l = await widget.api.attachmentLink(widget.courseId, widget.projectId, a.id);
      await openExternalLink(l.url);
    } catch (e) {
      showAppNotice(prjFailText(e), error: true);
    }
  }

  Future<void> _submit(PrjMeUnlocked me) async {
    final ok = await showPrjSubmitSheet(context, me: me, submit: (note) async {
      final r = await widget.api.submit(widget.courseId, widget.projectId, note: note);
      if (mounted) setState(() => _me = r.me);
    });
    if (ok == true) showAppNotice(_t('تم تسليم المشروع', 'Project submitted'));
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final title = switch (me) {
      PrjMeUnlocked m => m.project.title,
      PrjMeLocked m => prjLockedTitle(m.card.position),
      null => _t('مشروع الدورة', 'Course project'),
    };
    Widget body;
    if (_loading) {
      body = const AppListSkeleton(items: 3, withAvatar: false);
    } else if (me == null) {
      body = AppErrorState(message: _error is Object ? prjFailText(_error!) : null, onRetry: _load);
    } else {
      body = switch (me) {
        PrjMeLocked m => PrjLockedCardView(card: m.card, onOpenTarget: widget.onOpenTarget),
        PrjMeUnlocked m => PrjStudentBody(
            me: m,
            descriptionBuilder: widget.descriptionBuilder,
            onOpenWorkspace: widget.onOpenWorkspace == null ? null : () => widget.onOpenWorkspace!(m),
            onSubmit: () => _submit(m),
            onOpenAttachment: _openAttachment,
            onCreateTeam: () => showPrjTeamCreateSheet(context, create: (n) async {
                  final r = await widget.api.createMyTeam(widget.courseId, widget.projectId, n);
                  if (mounted) setState(() => _me = r);
                }),
            onJoinTeam: () => showPrjTeamJoinSheet(context, join: (code) async {
                  final r = await widget.api.joinTeam(widget.courseId, widget.projectId, code);
                  if (mounted) setState(() => _me = r);
                }),
            onLeaveTeam: () async {
              if (await appConfirm(context, message: _t('تغادر هذا الفريق؟', 'Leave this team?'), danger: true)) {
                await _act(() => widget.api.leaveTeam(widget.courseId, widget.projectId));
              }
            },
          ),
      };
    }
    return BasePage(
      appBar: ScreenAppBar(onRefresh: _load, title: title),
      child: AppRefresh(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: AppSpace.gutter(MediaQuery.sizeOf(context).width)),
          children: [AppWidthBox(width: AppWidth.content, gutters: false, child: body)],
        ),
      ),
    );
  }
}

/// The unlocked page from plain values.
class PrjStudentBody extends StatelessWidget {
  const PrjStudentBody({
    super.key,
    required this.me,
    this.descriptionBuilder,
    this.onOpenWorkspace,
    this.onSubmit,
    this.onOpenAttachment,
    this.onCreateTeam,
    this.onJoinTeam,
    this.onLeaveTeam,
    this.now,
  });

  final PrjMeUnlocked me;
  final PrjDescriptionBuilder? descriptionBuilder;
  final VoidCallback? onOpenWorkspace;
  final VoidCallback? onSubmit;
  final void Function(PrjAttachment a)? onOpenAttachment;
  final VoidCallback? onCreateTeam;
  final VoidCallback? onJoinTeam;
  final VoidCallback? onLeaveTeam;
  final DateTime? now;

  static const double _twoColumns = 900;

  @override
  Widget build(BuildContext context) {
    final p = me.project;
    final clock = now ?? DateTime.now().toUtc();
    final due = me.dueEffective ?? p.dueAt;
    final lastDay = due != null && due.isAfter(clock) && due.difference(clock).inHours < 24;
    final needsTeam = p.mode == PrjMode.group && me.team == null;
    final canWork = p.status == PrjStatus.published && !needsTeam && onOpenWorkspace != null;
    final canSubmit = p.status == PrjStatus.published && !needsTeam && onSubmit != null;
    final again = me.submissions.isNotEmpty;
    final workBtn = AppButton(
      label: _t('افتح مساحة العمل', 'Open the workspace'),
      icon: Icons.code_rounded,
      variant: lastDay && canSubmit ? AppButtonVariant.secondary : AppButtonVariant.primary,
      onPressed: canWork ? () async => onOpenWorkspace!() : null,
    );
    final submitBtn = AppButton(
      label: again ? _t('أعِد التسليم', 'Submit again') : _t('سلّم المشروع', 'Submit the project'),
      icon: Icons.upload_file_rounded,
      variant: lastDay && canSubmit ? AppButtonVariant.primary : AppButtonVariant.secondary,
      onPressed: canSubmit ? () async => onSubmit!() : null,
    );

    final head = AppBlock(
      tone: AppBlockTone.identity,
      hero: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p.title, style: AppType.headline(context), maxLines: 4, overflow: TextOverflow.ellipsis),
        if (p.brief.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Text(p.brief.trim(), style: AppType.body(context).copyWith(color: context.colors.textDark)),
        ],
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          PrjStatePill(state: me.state, grade: me.grade == null ? null : PrjCardGrade(finalPoints: me.grade!.finalPoints, maxPoints: me.grade!.maxPoints)),
          if (due != null) PrjDeadlineChip(dueAt: due, now: now),
          AppStatusBadge(label: prjModeLabel(p.mode), icon: p.mode == PrjMode.group ? Icons.groups_rounded : Icons.person_outline_rounded, tone: AppTone.brand),
          if (p.status == PrjStatus.closed) AppStatusBadge(label: prjStatusLabel(PrjStatus.closed), icon: Icons.lock_clock_rounded),
        ]),
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [workBtn, submitBtn]),
        if (!me.canSubmit && prjSubmitBlockText(me.submitBlock) != null && p.status == PrjStatus.published) ...[
          const SizedBox(height: AppSpace.xs),
          Text(prjSubmitBlockText(me.submitBlock)!, style: AppType.label(context)),
        ],
      ]),
    );

    final description = p.description.trim().isEmpty
        ? null
        : _Section(
            title: _t('نبذة عن المشروع', 'About the project'),
            child: descriptionBuilder != null
                ? descriptionBuilder!(context, p.description)
                : SelectableText(p.description.trim(), style: AppType.body(context).copyWith(color: context.colors.textDark)),
          );
    final attachments = p.attachments.isEmpty
        ? null
        : _Section(
            title: _t('المرفقات', 'Attachments'),
            child: Column(children: [for (final a in p.attachments) _AttachmentRow(a: a, onTap: onOpenAttachment)]),
          );
    final rubric = (!p.showRubric || p.criteria.isEmpty)
        ? null
        : _Section(
            title: _t('معايير التقييم', 'Grading criteria'),
            child: Column(children: [
              for (final k in p.criteria) _CriterionRow(k: k),
              const SizedBox(height: AppSpace.xxs),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(appDigits(_t('المجموع ${prjNum(p.maxPoints)}', 'Total ${prjNum(p.maxPoints)}')), style: AppType.bodyStrong(context)),
              ),
            ]),
          );

    final grade = me.grade == null
        ? null
        : PrjGradeCard(grade: me.grade!, criteria: p.showRubric ? p.criteria : const [], lateDays: me.latest?.lateDays ?? 0);
    final team = p.mode == PrjMode.individual
        ? null
        : _TeamCard(
            team: me.team,
            project: p,
            canLeave: me.submissions.isEmpty && onLeaveTeam != null,
            onCreate: onCreateTeam,
            onJoin: onJoinTeam,
            onLeave: onLeaveTeam);
    final dates = _Section(title: _t('الموعد والتسليم', 'Deadline and submission'), child: _Dates(me: me));
    final subs = me.submissions.isEmpty ? null : _Section(title: _t('تسليماتك', 'Your submissions'), child: Column(children: [for (final s in me.submissions) _SubmissionRow(s: s)]));

    final mainCol = <Widget>[?description, ?attachments, ?rubric];
    final sideCol = <Widget>[?grade, ?team, dates, ?subs];
    Widget stack(List<Widget> xs) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < xs.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), xs[i]],
        ]);

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= _twoColumns;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        const SizedBox(height: AppSpace.md),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: stack(mainCol)),
            const SizedBox(width: AppSpace.md),
            Expanded(flex: 2, child: stack(sideCol)),
          ])
        else
          stack([...sideCol.take(me.grade != null ? 1 : 0), ...mainCol, ...sideCol.skip(me.grade != null ? 1 : 0)]),
      ]);
    });
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppType.section(context)),
          const SizedBox(height: AppSpace.sm),
          child,
        ]),
      );
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.a, this.onTap});
  final PrjAttachment a;
  final void Function(PrjAttachment a)? onTap;

  static String _size(int b) => b >= 1 << 20 ? '${(b / (1 << 20)).toStringAsFixed(1)} MB' : '${(b / 1024).ceil()} KB';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: onTap != null,
      label: a.name,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onTap == null ? null : () => onTap!(a),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Row(children: [
            Icon(Icons.attach_file_rounded, size: AppIconSize.md, color: c.primary),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(a.name, style: AppType.body(context).copyWith(color: c.textDark), maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: AppSpace.xs),
            Text(appDigits(_size(a.size)), style: AppType.label(context)),
          ]),
        ),
      ),
    );
  }
}

class _CriterionRow extends StatelessWidget {
  const _CriterionRow({required this.k});
  final PrjCriterion k;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(k.title, style: AppType.bodyStrong(context), maxLines: 3, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: AppSpace.xs),
            Text(appDigits(prjNum(k.points)), style: AppType.bodyStrong(context)),
          ]),
          if ((k.description ?? '').trim().isNotEmpty) Text(k.description!.trim(), style: AppType.label(context)),
        ]),
      );
}

class _Dates extends StatelessWidget {
  const _Dates({required this.me});
  final PrjMeUnlocked me;

  @override
  Widget build(BuildContext context) {
    final p = me.project;
    final due = me.dueEffective ?? p.dueAt;
    final lines = <(IconData, String)>[
      if (due != null) (Icons.event_rounded, _t('الموعد: ${AppTime.dateTime(due)}', 'Due: ${AppTime.dateTime(due)}')),
      (Icons.timer_outlined, prjLatePolicyLabel(p.latePolicy) + (p.latePolicy == PrjLatePolicy.penalty && p.latePenaltyPct != null ? appDigits(' (${prjNum(p.latePenaltyPct!)}٪ / ${_t('يوم', 'day')})') : '')),
      if (p.latePolicy != PrjLatePolicy.none && p.lateCutoffAt != null)
        (Icons.block_rounded, _t('آخر قبول: ${AppTime.dateTime(p.lateCutoffAt!)}', 'Last accepted: ${AppTime.dateTime(p.lateCutoffAt!)}')),
      if (me.latest?.reopenUntil != null) (Icons.edit_calendar_rounded, _t('مفتوح للتعديل حتى ${AppTime.dateTime(me.latest!.reopenUntil!)}', 'Open for edits until ${AppTime.dateTime(me.latest!.reopenUntil!)}')),
    ];
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(l.$1, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(l.$2, style: AppType.body(context))),
          ]),
        ),
    ]);
  }
}

class _SubmissionRow extends StatelessWidget {
  const _SubmissionRow({required this.s});
  final PrjSubmission s;

  @override
  Widget build(BuildContext context) {
    final returned = s.status == 'returned';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(appDigits(_t('التسليم رقم ${s.number}', 'Submission ${s.number}')), style: AppType.bodyStrong(context)),
          if (s.submittedAt != null) Text(AppTime.dateTime(s.submittedAt!), style: AppType.label(context)),
          if (s.isLate) AppStatusBadge(label: prjLateDaysLabel(s.lateDays), tone: AppTone.danger, dense: true),
          if (returned) AppStatusBadge(label: prjStateLabel(PrjState.returned), tone: AppTone.warning, dense: true),
        ]),
        if (returned && (s.returnNote ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          AppBanner(icon: Icons.reply_rounded, text: s.returnNote!.trim()),
        ],
        if ((s.note ?? '').trim().isNotEmpty) Text(s.note!.trim(), style: AppType.label(context), maxLines: 3, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.team, required this.project, required this.canLeave, this.onCreate, this.onJoin, this.onLeave});
  final PrjTeam? team;
  final PrjProject project;
  final bool canLeave;
  final VoidCallback? onCreate;
  final VoidCallback? onJoin;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tm = team;
    final range = project.teamMin == project.teamMax
        ? appDigits(_t('${project.teamMax} أعضاء', '${project.teamMax} members'))
        : appDigits(_t('من ${project.teamMin} إلى ${project.teamMax} أعضاء', '${project.teamMin} to ${project.teamMax} members'));
    if (tm == null) {
      final self = project.teamFormation == PrjTeamFormation.self;
      return _Section(
        title: _t('الفريق', 'Team'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              self
                  ? _t('هذا مشروع جماعي ($range). أنشئ فريقًا أو انضم إلى فريق زميل برمزه.', 'This is a group project ($range). Create a team or join a classmate\'s with its code.')
                  : _t('هذا مشروع جماعي ($range). سيضمّك المعلم إلى فريق، وتصلك رسالة عند ذلك.', 'This is a group project ($range). The teacher will put you in a team and you will be told.'),
              style: AppType.body(context)),
          if (self) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
              AppButton.primary(label: _t('أنشئ فريقًا', 'Create a team'), icon: Icons.groups_rounded, onPressed: onCreate == null ? null : () async => onCreate!()),
              AppButton(label: _t('انضم بالرمز', 'Join with a code'), icon: DirIcons.login, variant: AppButtonVariant.secondary, onPressed: onJoin == null ? null : () async => onJoin!()),
            ]),
          ],
        ]),
      );
    }
    final code = tm.joinCode;
    return _Section(
      title: tm.displayName((n) => _t('فريق ${appDigits('$n')}', 'Team $n')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final m in tm.members)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.sm),
            child: Row(children: [
              Icon(m.role == 'leader' ? Icons.star_rounded : Icons.person_outline_rounded, size: AppIconSize.md, color: c.textMedium),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(m.name, style: AppType.body(context).copyWith(color: c.textDark), maxLines: 2, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        Text(range, style: AppType.label(context)),
        if (code != null && code.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Row(children: [
            Expanded(
              child: Text(_t('رمز الانضمام: ', 'Join code: ') + code,
                  textDirection: TextDirection.ltr, style: AppType.bodyStrong(context), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            AppIconButton(
              icon: Icons.copy_rounded,
              tooltip: _t('انسخ الرمز', 'Copy the code'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                showAppNotice(_t('نُسخ الرمز', 'Code copied'));
              },
            ),
          ]),
        ],
        if (tm.locked) ...[const SizedBox(height: AppSpace.xs), Text(_t('الفريق مغلق', 'The team is locked'), style: AppType.label(context))],
        if (canLeave && !tm.locked && !tm.solo && project.teamFormation == PrjTeamFormation.self) ...[
          const SizedBox(height: AppSpace.xs),
          AppButton(label: _t('غادر الفريق', 'Leave the team'), icon: DirIcons.logout, variant: AppButtonVariant.ghost, size: AppButtonSize.sm, onPressed: onLeave == null ? null : () async => onLeave!()),
        ],
      ]),
    );
  }
}
