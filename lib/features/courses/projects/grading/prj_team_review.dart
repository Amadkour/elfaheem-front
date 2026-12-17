// lib/features/courses/projects/grading/prj_team_review.dart — one team's review (D-2768): ONE
// `GET …/teams/{tid}/review` on open (and when another submission is picked), the submission's frozen files
// read-only (code in the workspace's editor, the document as markdown, an upload as a link) with «تشغيل» on the
// server's sandbox (exactly those files), «المساهمة», and the rubric panel; saving answers the new review.
//
//   PrjTeamReview(api: api, courseId: cid, projectId: pid, teamId: tid, onGraded: reloadQueue)
//
// From 900 px the files (and the contribution) stand beside the rubric (400); under that one of «الملفات ·
// التقييم · المساهمة» at a time. [PrjTeamReviewPage] is the pushed page a phone opens from the queue.
//
// A live event for this team (a new submission) reloads the review unless the grader has unsaved edits
// ([refreshTick], from the grading page's EventOrPoll).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';
import '../workspace/prj_code_editor.dart';
import '../workspace/prj_markdown_view.dart';
import '../workspace/prj_run_panel.dart';
import '../workspace/prj_runner.dart';
import 'prj_contribution.dart';
import 'prj_rubric_panel.dart';

/// The widths the review switches at.
abstract final class PrjReviewLayout {
  static const double sideFrom = 900;
  static const double rubric = 400;
  static const double output = 260;
}

/// A team's name for the grader: the student's name for an individual project, else its name or «الفريق ٢».
String prjGradingTeamName(PrjTeam team) {
  if (team.solo && team.members.isNotEmpty) return team.members.first.name;
  return team.displayName((n) => t('الفريق $n', 'Team $n'));
}

/// «التسليم ٢ · 17 Dec · 10:00 · متأخر يومين».
String prjSubmissionLine(PrjSubmission s) => [
      t('التسليم ${s.number}', 'Submission ${s.number}'),
      if (s.submittedAt != null) AppTime.dateTime(s.submittedAt!),
      if (s.isLate) prjLateDaysLabel(s.lateDays),
    ].join(' · ');

/// Whether a review file is the document (markdown) rather than code.
bool _isDoc(PrjReviewFile f) => f.kind == 'doc' || f.kind == 'document' || f.language == 'markdown' || f.path.toLowerCase().endsWith('.md');

/// «أعِد للتعديل»: the note (required) and how many days the team may edit again.
Future<(String, int)?> showPrjReturnDialog(BuildContext context) => showAppDialog<(String, int)>(
      context,
      title: t('أعِد للتعديل', 'Send back for edits'),
      icon: Icons.undo_rounded,
      closeButton: true,
      body: const PrjReturnForm(),
    );

/// The body of the return dialog (public so the layout test pumps it).
class PrjReturnForm extends StatefulWidget {
  const PrjReturnForm({super.key});

  static const days = [3, 7, 14];

  @override
  State<PrjReturnForm> createState() => _PrjReturnFormState();
}

class _PrjReturnFormState extends State<PrjReturnForm> {
  final _note = TextEditingController();
  int _days = 7;
  bool _tried = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _note.text.trim().isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppField(
        key: const ValueKey('prj.return.note'),
        controller: _note,
        label: t('ما المطلوب تعديله؟', 'What should change?'),
        hint: t('يراها الفريق مع التسليم', 'The team sees it with the submission'),
        maxLines: 4,
        required: true,
        autofocus: true,
        errorText: _tried && empty ? t('اكتب ملاحظة للطالب', 'Write a note for the student') : null,
        onChanged: (_) => setState(() {}),
      ),
      AppSpace.gapSm,
      Text(t('يُفتح التسليم لمدة', 'Open for edits for'), style: AppType.meta(context)),
      const SizedBox(height: AppSpace.xxs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in PrjReturnForm.days)
          AppChip(
            key: ValueKey('prj.return.days.$d'),
            label: daysText(d),
            selected: _days == d,
            onTap: () => setState(() => _days = d),
          ),
      ]),
      AppSpace.gapMd,
      AppButton.primary(
        key: const ValueKey('prj.return.send'),
        label: t('أعِد للتعديل', 'Send back'),
        icon: Icons.undo_rounded,
        expand: true,
        onPressed: () {
          if (empty) {
            setState(() => _tried = true);
            return;
          }
          Navigator.pop(context, (_note.text.trim(), _days));
        },
      ),
    ]);
  }
}

class PrjTeamReview extends StatefulWidget {
  const PrjTeamReview({
    super.key,
    required this.api,
    required this.courseId,
    required this.projectId,
    required this.teamId,
    this.runner,
    this.refreshTick = 0,
    this.onGraded,
    this.onDirty,
  });

  final PrjApi api;
  final int courseId;
  final int projectId;
  final int teamId;
  final PrjRunner? runner;

  /// Bumped by the grading page when a live event names this team.
  final int refreshTick;

  /// After a save, a return or a publish (the queue reloads its counts).
  final VoidCallback? onGraded;

  /// The draft's unsaved state (the page asks before leaving the team).
  final ValueChanged<bool>? onDirty;

  @override
  State<PrjTeamReview> createState() => _PrjTeamReviewState();
}

class _PrjTeamReviewState extends State<PrjTeamReview> {
  late final PrjRunner _runner =
      widget.runner ?? PrjServerRunner(widget.api, courseId: widget.courseId, projectId: widget.projectId, teamId: widget.teamId);
  PrjReview? _review;
  PrjGradeDraft? _draft;
  Object? _error;
  int? _submissionId;
  int _file = 0;
  int _tab = 0;
  int _sideTab = 0;
  bool _saving = false;
  final _stdin = TextEditingController();
  PrjRunView _run = const PrjRunView.idle();

  int get _cid => widget.courseId;
  int get _pid => widget.projectId;
  int get _tid => widget.teamId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PrjTeamReview old) {
    super.didUpdateWidget(old);
    if (old.refreshTick != widget.refreshTick && !(_draft?.dirty ?? false)) _load(silent: true);
  }

  @override
  void dispose() {
    _stdin.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      final r = await widget.api.review(_cid, _pid, _tid, submissionId: _submissionId);
      if (!mounted) return;
      _take(r);
    } catch (e) {
      if (!mounted) return;
      if (silent && _review != null) return;
      setState(() => _error = e);
    }
  }

  void _take(PrjReview r) {
    setState(() {
      _review = r;
      _draft = PrjGradeDraft.of(r);
      _error = null;
      if (_file >= r.files.length) _file = 0;
    });
    widget.onDirty?.call(false);
  }

  Future<bool> _save({bool quiet = false}) async {
    final r = _review, d = _draft;
    if (r == null || d == null) return false;
    setState(() => _saving = true);
    try {
      final next = await widget.api.saveGrade(_cid, _pid, _tid,
          same: d.same, teamScores: d.teamScores, members: d.toMembers(), feedback: d.feedback.trim(), version: r.version);
      if (!mounted) return false;
      _take(next);
      if (!quiet) showAppNotice(t('حُفظت الدرجة', 'The grade was saved'));
      widget.onGraded?.call();
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      if (e.code == 'stale_version') {
        showAppNotice(t('مصحّح ثاني عدّل هذي الدرجة: الصفحة تحدّثت', 'Another grader changed this grade: the page was refreshed'), error: true);
        await _load(silent: true);
      } else {
        showAppNotice(prjErrorMessage(e), error: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publish() async {
    final r = _review, d = _draft;
    if (r == null || d == null) return;
    final n = r.team.members.length;
    final ok = await appConfirm(context,
        message: d.dirty
            ? t('الدرجة بتنحفظ وبعدين تنتشر، ويشوفها ${_students(n)} الحين. تكمّل؟', 'The grade is saved and published: ${_students(n)} see it now. Go on?')
            : t('الدرجة بتنتشر ويشوفها ${_students(n)} الحين. تكمّل؟', 'The grade is published: ${_students(n)} see it now. Go on?'),
        confirmLabel: t('انشر', 'Publish'));
    if (!ok || !mounted) return;
    if (d.dirty && !await _save(quiet: true)) return;
    setState(() => _saving = true);
    try {
      final res = await widget.api.publishGrades(_cid, _pid, teamIds: [_tid]);
      if (!mounted) return;
      showAppNotice(t('نُشرت درجة ${_students(res.students)}', 'Published for ${_students(res.students)}'));
      widget.onGraded?.call();
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) showAppNotice(prjErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _return() async {
    final got = await showPrjReturnDialog(context);
    if (got == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final next = await widget.api.returnForEdit(_cid, _pid, _tid,
          note: got.$1, reopenUntil: DateTime.now().toUtc().add(Duration(days: got.$2)));
      if (!mounted) return;
      _take(next);
      showAppNotice(t('أُعيد التسليم للتعديل', 'The submission was sent back'));
      widget.onGraded?.call();
    } on ApiException catch (e) {
      if (mounted) showAppNotice(prjErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickSubmission(int? id) async {
    if (id == null || id == (_review?.submission?.id)) return;
    if ((_draft?.dirty ?? false) && !await appConfirmDiscard(context)) return;
    _submissionId = id;
    _run = const PrjRunView.idle();
    await _load();
  }

  Future<void> _doRun() async {
    final r = _review;
    if (r == null || r.files.isEmpty) return;
    final f = r.files[_file];
    final lang = PrjRunLanguage.forPath(f.path, const ['python', 'cpp']);
    if (lang == null) return;
    setState(() => _run = const PrjRunView.running());
    final out = await _runner.run(PrjRunRequest(
      language: lang,
      entry: lang == PrjRunLanguage.python ? f.path : null,
      stdin: _stdin.text,
      overrides: [for (final x in r.files) if (x.content != null) PrjRunFile(x.path, x.content!)],
      onlyOverrides: true,
    ));
    if (mounted) setState(() => _run = PrjRunView.of(out));
  }

  void _edited() {
    setState(() {});
    widget.onDirty?.call(_draft?.dirty ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final r = _review, d = _draft;
    if (_error != null && r == null) {
      final e = _error;
      return Center(child: AppErrorState(message: e is ApiException ? prjErrorMessage(e) : null, onRetry: _load));
    }
    if (r == null || d == null) return const AppListSkeleton(items: 4, withAvatar: false);
    final graded = r.grades.isNotEmpty;
    final published = graded && r.grades.every((g) => g.published) && r.grades.length >= r.team.members.length;
    final rubric = PrjRubricPanel(
      draft: d,
      rubric: r.rubric,
      lateDays: r.submission?.lateDays ?? 0,
      canGrade: r.submission != null,
      graded: graded,
      published: published,
      saving: _saving,
      onChanged: _edited,
      onSave: () => _save(),
      onReturn: _return,
      onPublish: _publish,
    );
    final header = PrjReviewHeader(review: r, published: published, onSubmission: _pickSubmission);
    final files = PrjReviewFiles(
      files: r.files,
      selected: _file,
      onSelect: (i) => setState(() {
        _file = i;
        _run = const PrjRunView.idle();
      }),
      run: _run,
      stdin: _stdin,
      onRun: _doRun,
    );
    final contribution = ListView(padding: const EdgeInsets.all(AppSpace.sm), children: [PrjContributionView(items: r.contribution)]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= PrjReviewLayout.sideFrom) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              header,
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, 0),
                child: AppTabs(
                  narrow: true,
                  index: _sideTab,
                  onChanged: (i) => setState(() => _sideTab = i),
                  items: [AppTabItem(t('الملفات', 'Files'), count: r.files.length), AppTabItem(t('المساهمة', 'Contribution'))],
                ),
              ),
              Expanded(child: _sideTab == 0 ? files : contribution),
            ]),
          ),
          VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider),
          SizedBox(
            width: PrjReviewLayout.rubric,
            child: ListView(padding: const EdgeInsets.all(AppSpace.md), children: [rubric]),
          ),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, 0),
          child: AppTabs(
            expand: true,
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
            items: [AppTabItem(t('الملفات', 'Files')), AppTabItem(t('التقييم', 'Grade')), AppTabItem(t('المساهمة', 'Contribution'))],
          ),
        ),
        Expanded(
          child: switch (_tab) {
            0 => files,
            2 => contribution,
            _ => ListView(padding: const EdgeInsets.all(AppSpace.sm), children: [rubric]),
          },
        ),
      ]);
    });
  }
}

String _students(int n) =>
    countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

/// The review's head: the team, its members, the shown submission (another one from the history) and its state.
class PrjReviewHeader extends StatelessWidget {
  const PrjReviewHeader({super.key, required this.review, this.published = false, this.onSubmission});
  final PrjReview review;
  final bool published;
  final ValueChanged<int?>? onSubmission;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = review;
    final s = r.submission;
    final status = published ? PrjTeamStatus.published : r.team.status;
    final members = r.team.solo ? '' : r.team.members.map((m) => m.name).join(t('، ', ', '));
    return DecoratedBox(
      decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(prjGradingTeamName(r.team), style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (members.isNotEmpty) Text(members, style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(
                  s == null ? t('للحين ما سلّم — الملفات الحالية', 'Not submitted yet — the current files') : prjSubmissionLine(s),
                  style: AppType.meta(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ]),
            ),
            AppSpace.gapXs,
            Flexible(child: AppStatusBadge(label: prjTeamStatusLabel(status), tone: prjGradingTone(status), dense: true)),
          ]),
          if (r.history.length > 1) ...[
            AppSpace.gapXs,
            AppDropdown<int>(
              key: const ValueKey('prj.review.history'),
              value: s?.id,
              onChanged: onSubmission,
              items: [
                for (final h in r.history) DropdownMenuItem(value: h.id, child: Text(prjSubmissionLine(h), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ],
          if ((s?.note ?? '').trim().isNotEmpty) ...[
            AppSpace.gapXs,
            Text(t('ملاحظة الفريق: ${s!.note!.trim()}', 'The team\'s note: ${s.note!.trim()}'), style: AppType.meta(context), maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ]),
      ),
    );
  }
}

AppTone prjGradingTone(PrjTeamStatus s) => switch (s) {
      PrjTeamStatus.notSubmitted => AppTone.neutral,
      PrjTeamStatus.submitted => AppTone.info,
      PrjTeamStatus.returned => AppTone.warning,
      PrjTeamStatus.graded => AppTone.brand,
      PrjTeamStatus.published => AppTone.success,
    };

/// The submission's files, one at a time, read-only, with «تشغيل» for a Python / C++ file.
class PrjReviewFiles extends StatelessWidget {
  const PrjReviewFiles({
    super.key,
    required this.files,
    required this.selected,
    required this.onSelect,
    this.run = const PrjRunView.idle(),
    required this.stdin,
    this.onRun,
  });

  final List<PrjReviewFile> files;
  final int selected;
  final ValueChanged<int> onSelect;
  final PrjRunView run;
  final TextEditingController stdin;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) {
      return Center(
        child: AppEmpty(icon: Icons.folder_off_outlined, title: t('ما فيه ملفات', 'No files'), message: t('الفريق للحين ما أضاف ملفات', 'The team has not added files yet')),
      );
    }
    final f = files[selected.clamp(0, files.length - 1)];
    final runnable = f.content != null && PrjRunLanguage.forPath(f.path, const ['python', 'cpp']) != null;
    final Widget viewer;
    if (f.content == null) {
      viewer = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.insert_drive_file_outlined, size: AppIconSize.hero, color: context.colors.textMedium),
            AppSpace.gapSm,
            Text(f.path, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: AppType.label(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (f.size > 0) Text(fileSizeLabel(f.size), style: AppType.meta(context)),
            AppSpace.gapMd,
            AppButton.secondary(
              key: const ValueKey('prj.review.open'),
              label: t('افتح الملف', 'Open the file'),
              icon: Icons.open_in_new_rounded,
              onPressed: f.link == null ? null : () => openExternalLink(f.link),
            ),
          ]),
        ),
      );
    } else if (_isDoc(f)) {
      viewer = SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.md),
        child: PrjMarkdownView(data: f.content!, emptyText: t('المستند فارغ', 'The document is empty')),
      );
    } else {
      viewer = PrjCodeView(key: ValueKey('prj.review.code.${f.path}'), code: f.content!, language: f.language.isEmpty ? prjLanguageOf(f.path) : f.language);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        child: Row(children: [
          for (var i = 0; i < files.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
              child: AppChip(
                key: ValueKey('prj.review.file.$i'),
                label: files[i].path,
                icon: _isDoc(files[i]) ? Icons.description_outlined : files[i].content == null ? Icons.attach_file_rounded : Icons.code_rounded,
                selected: i == selected,
                onTap: () => onSelect(i),
              ),
            ),
        ]),
      ),
      if (runnable)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.xs),
          child: Row(children: [
            Expanded(
              child: Text(t('يعمل بملفات هذا التسليم كما هي', 'Runs this submission\'s files as they are'),
                  style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            AppSpace.gapXs,
            AppButton.primary(
              key: const ValueKey('prj.review.run'),
              label: t('تشغيل', 'Run'),
              icon: Icons.play_arrow_rounded,
              size: AppButtonSize.sm,
              busy: run.phase == PrjRunPhase.running,
              onPressed: onRun,
            ),
          ]),
        ),
      Expanded(child: viewer),
      if (runnable && run.phase != PrjRunPhase.idle)
        SizedBox(
          height: PrjReviewLayout.output,
          child: PrjRunPanel(view: run, stdin: stdin, onRun: onRun, showRunButton: false),
        ),
    ]);
  }
}

/// The review pushed over the queue (phones and narrow windows).
class PrjTeamReviewPage extends StatefulWidget {
  const PrjTeamReviewPage({
    super.key,
    required this.api,
    required this.courseId,
    required this.projectId,
    required this.team,
    this.runner,
    this.onGraded,
    this.refreshTick,
  });

  final PrjApi api;
  final int courseId;
  final int projectId;
  final PrjTeam team;
  final PrjRunner? runner;
  final VoidCallback? onGraded;

  /// The grading page's tick (live events), listened to while this page is open.
  final ValueNotifier<int>? refreshTick;

  @override
  State<PrjTeamReviewPage> createState() => _PrjTeamReviewPageState();
}

class _PrjTeamReviewPageState extends State<PrjTeamReviewPage> {
  bool _dirty = false;

  @override
  Widget build(BuildContext context) {
    Widget review(int n) => PrjTeamReview(
          api: widget.api,
          courseId: widget.courseId,
          projectId: widget.projectId,
          teamId: widget.team.id,
          runner: widget.runner,
          refreshTick: n,
          onGraded: widget.onGraded,
          onDirty: (v) {
            if (v != _dirty) setState(() => _dirty = v);
          },
        );
    final tick = widget.refreshTick;
    return AppUnsavedGuard(
      dirty: _dirty,
      child: BasePage(
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppPageHeader(
              title: t('تصحيح ${prjGradingTeamName(widget.team)}', 'Grading ${prjGradingTeamName(widget.team)}'),
              icon: Icons.rate_review_outlined,
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: tick == null
                  ? review(0)
                  : ValueListenableBuilder<int>(valueListenable: tick, builder: (context, n, _) => review(n)),
            ),
          ]),
        ),
      ),
    );
  }
}
