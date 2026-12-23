// lib/features/courses/projects/grading/prj_grading_page.dart — «التصحيح» of one course project (D-2768, D-2774):
// the queue's chips «بانتظار التصحيح · أُعيد للتعديل · صُحّح (غير منشور) · منشور · لم يُسلّم» with their counts,
// one card a team, «انشر كل الدرجات المصحّحة» (after a confirm) and «تصدير». ONE `GET …/grading` on open (50 a
// page, «عرض المزيد»); a team's review is its own GET.
//
//   Navigator.push(…, MaterialPageRoute(builder: (_) => PrjGradingPage(courseId: cid, projectId: pid, api: api)))
//   (F2's PrjStaffPanel.onGrading; F6 wires the route and passes `help: HelpInfoButton(pageId: kPrjHelpGrading)`)
//
// Layout (AppWidth.wide): from 1100 px the queue (360) stands beside the review (its files · rubric); under that the
// queue fills the page and a team opens [PrjTeamReviewPage] on top.
//
// Live: an EventOrPoll on `project_submission` / `project_updated` of this project reloads the queue (a slow poll
// only while the stream is down) and tells the open review, which reloads unless the grader has unsaved edits.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import '../prj_api.dart';
import '../prj_models.dart';
import '../prj_texts.dart';
import '../workspace/prj_runner.dart';
import 'prj_grades_export.dart';
import 'prj_team_review.dart';

/// The live events of a project the grading page reloads on (../back features/courses/projects/events.py; F6 adds
/// them to LiveEvents).
const kPrjSubmissionEvent = LiveEvents.projectSubmission;
const kPrjUpdatedEvent = LiveEvents.projectUpdated;

abstract final class PrjGradingLayout {
  static const double splitFrom = 1100;
  static const double queue = 360;
}

/// The chips of the queue, in the grader's order.
const prjQueueFilters = [
  PrjGradeState.awaiting,
  PrjGradeState.returned,
  PrjGradeState.graded,
  PrjGradeState.published,
  PrjGradeState.notSubmitted,
];

/// A chip's words: «صُحّح (غير منشور)» says what publishing still owes.
String prjQueueFilterLabel(PrjGradeState s) => s == PrjGradeState.graded ? t('صُحّح (غير منشور)', 'Graded (not published)') : prjGradeStateLabel(s);

AppTone prjGradeStateTone(PrjGradeState s) => switch (s) {
      PrjGradeState.awaiting => AppTone.info,
      PrjGradeState.returned => AppTone.warning,
      PrjGradeState.graded => AppTone.brand,
      PrjGradeState.published => AppTone.success,
      PrjGradeState.notSubmitted => AppTone.neutral,
    };

String _teams(int n) => countText(n, ar1: 'فريق واحد', ar2: 'فريقان', arFew: '{n} فرق', arMany: '{n} فريقًا', en1: '1 team', en: '{n} teams');

String _students(int n) =>
    countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

/// The queue from plain values: chips, cards and «عرض المزيد».
class PrjGradingQueue extends StatelessWidget {
  const PrjGradingQueue({
    super.key,
    required this.queue,
    this.filter,
    this.selectedTeamId,
    this.onFilter,
    this.onOpen,
    this.onMore,
    this.loadingMore = false,
  });

  final PrjQueue queue;
  final PrjGradeState? filter;
  final int? selectedTeamId;
  final ValueChanged<PrjGradeState?>? onFilter;
  final ValueChanged<PrjQueueItem>? onOpen;
  final AppAsyncCallback? onMore;
  final bool loadingMore;

  @override
  Widget build(BuildContext context) {
    final counts = queue.counts;
    final all = prjQueueFilters.fold<int>(0, (a, s) => a + counts.of(s));
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      AppChip(key: const ValueKey('prj.queue.all'), label: t('الكل', 'All'), count: all, selected: filter == null, onTap: () => onFilter?.call(null)),
      for (final s in prjQueueFilters)
        AppChip(
          key: ValueKey('prj.queue.${s.wire}'),
          label: prjQueueFilterLabel(s),
          count: counts.of(s),
          selected: filter == s,
          onTap: () => onFilter?.call(s),
        ),
    ]);
    final items = queue.items;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.xl),
      children: [
        chips,
        AppSpace.gapSm,
        if (items.isEmpty)
          AppEmpty(
            icon: Icons.inbox_outlined,
            title: filter == null ? t('للحين ما فيه فرق', 'No teams yet') : t('ما فيه شي هنا', 'Nothing here'),
            message: filter == null
                ? t('تظهر الفرق هنا عند فتح المشروع للطلاب', 'Teams show here once students unlock the project')
                : t('ما فيه فريق في «${prjQueueFilterLabel(filter!)}»', 'No team in “${prjQueueFilterLabel(filter!)}”'),
          )
        else
          for (final it in items) Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: PrjQueueCard(item: it, selected: it.team.id == selectedTeamId, onTap: onOpen == null ? null : () => onOpen!(it)),
          ),
        if (queue.nextCursor != null)
          AppButton.ghost(
            key: const ValueKey('prj.queue.more'),
            label: t('عرض المزيد', 'Show more'),
            icon: Icons.expand_more_rounded,
            busy: loadingMore,
            expand: true,
            onPressed: onMore,
          ),
      ],
    );
  }
}

/// One team in the queue: name, members, the latest submission and the state.
class PrjQueueCard extends StatelessWidget {
  const PrjQueueCard({super.key, required this.item, this.selected = false, this.onTap});
  final PrjQueueItem item;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final team = item.team;
    final s = item.latest;
    final members = team.solo ? '' : team.members.map((m) => m.name).join(t('، ', ', '));
    return AppCard(
      key: ValueKey('prj.queue.team.${team.id}'),
      highlight: selected,
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        StudentTap(
          id: team.solo && team.members.isNotEmpty ? team.members.first.id : null,
          name: prjGradingTeamName(team),
          child: AppAvatar(name: prjGradingTeamName(team), url: team.solo && team.members.isNotEmpty ? team.members.first.avatar : null, size: AppIconSize.xl),
        ),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(prjGradingTeamName(team), style: AppType.label(context), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (members.isNotEmpty) Text(members, style: AppType.meta(context), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(s == null ? t('للحين ما سلّم', 'Not submitted yet') : prjSubmissionLine(s), style: AppType.meta(context), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.xxs),
            AppStatusBadge(label: prjQueueFilterLabel(item.state), tone: prjGradeStateTone(item.state), dense: true),
          ]),
        ),
      ]),
    );
  }
}

class PrjGradingPage extends StatefulWidget {
  const PrjGradingPage({
    super.key,
    required this.courseId,
    required this.projectId,
    required this.api,
    this.title,
    this.help,
    this.runner,
    this.listenLive = true,
    this.liveBus,
    this.liveStream,
  });

  final int courseId;
  final int projectId;
  final PrjApi api;

  /// The project's title (the header's subtitle and the export's title).
  final String? title;

  /// A help button (F6 passes `HelpInfoButton(pageId: kPrjHelpGrading)`).
  final Widget? help;
  final PrjRunner? runner;
  final bool listenLive;

  /// Injectable for tests (default: the app's bus and stream).
  final LiveEvents? liveBus;
  final LiveStreamHandle? liveStream;

  @override
  State<PrjGradingPage> createState() => _PrjGradingPageState();
}

class _PrjGradingPageState extends State<PrjGradingPage> {
  PrjQueue? _queue;
  Object? _error;
  PrjGradeState? _filter;
  bool _more = false;
  bool _publishing = false;
  PrjTeam? _open;
  bool _dirty = false;
  final ValueNotifier<int> _tick = ValueNotifier(0);
  EventOrPoll? _poller;

  int get _cid => widget.courseId;
  int get _pid => widget.projectId;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.listenLive) {
      _poller = EventOrPoll(
        names: const {kPrjSubmissionEvent, kPrjUpdatedEvent},
        match: (e) => '${e.data['project_id'] ?? ''}' == '$_pid',
        every: const Duration(seconds: 30),
        fallbackEvery: const Duration(minutes: 3),
        poll: () => _load(silent: true),
        onEvent: _onEvent,
        bus: widget.liveBus,
        stream: widget.liveStream,
      )..start();
    }
  }

  @override
  void dispose() {
    _poller?.dispose();
    _tick.dispose();
    super.dispose();
  }

  void _onEvent(LiveEvent e) {
    final team = '${e.data['team_id'] ?? ''}';
    if (team.isEmpty || team == '${_open?.id}') _tick.value++;
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _error = null);
    try {
      final q = await widget.api.grading(_cid, _pid, state: _filter);
      if (!mounted) return;
      setState(() {
        _queue = q;
        _error = null;
      });
    } catch (e) {
      if (!mounted || (silent && _queue != null)) return;
      setState(() => _error = e);
    }
  }

  Future<void> _loadMore() async {
    final q = _queue;
    if (q == null || q.nextCursor == null || _more) return;
    setState(() => _more = true);
    try {
      final next = await widget.api.grading(_cid, _pid, state: _filter, cursor: q.nextCursor);
      if (!mounted) return;
      setState(() => _queue = PrjQueue(counts: next.counts, items: [...q.items, ...next.items], nextCursor: next.nextCursor));
    } on ApiException catch (e) {
      if (mounted) showAppNotice(prjErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _more = false);
    }
  }

  void _setFilter(PrjGradeState? s) {
    if (s == _filter) return;
    setState(() {
      _filter = s;
      _queue = _queue == null ? null : PrjQueue(counts: _queue!.counts);
    });
    _load();
  }

  Future<void> _openTeam(PrjQueueItem it, {required bool split}) async {
    if (split) {
      if (it.team.id == _open?.id) return;
      if (_dirty && !await appConfirmDiscard(context)) return;
      if (!mounted) return;
      setState(() {
        _open = it.team;
        _dirty = false;
      });
      return;
    }
    _open = it.team;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PrjTeamReviewPage(
        api: widget.api,
        courseId: _cid,
        projectId: _pid,
        team: it.team,
        runner: widget.runner,
        refreshTick: _tick,
        onGraded: () => _load(silent: true),
      ),
    ));
    if (mounted) setState(() => _open = null);
  }

  Future<void> _publishAll() async {
    final n = _queue?.counts.graded ?? 0;
    if (n == 0) return;
    final ok = await appConfirm(context,
        message: t('تُنشر درجات ${_teams(n)} مصحّحة ويراها الطلاب الآن. متابعة؟', 'The grades of ${_teams(n)} are published and the students see them now. Go on?'),
        confirmLabel: t('انشر', 'Publish'));
    if (!ok || !mounted) return;
    setState(() => _publishing = true);
    try {
      final r = await widget.api.publishGrades(_cid, _pid);
      if (!mounted) return;
      showAppNotice(t('نُشرت درجات ${_students(r.students)}', 'Published for ${_students(r.students)}'));
      _tick.value++;
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) showAppNotice(prjErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _export() => showPrjGradesExport(context, widget.api,
      courseId: _cid, projectId: _pid, first: _queue?.nextCursor == null ? _queue : null, state: _filter, title: widget.title);

  @override
  Widget build(BuildContext context) {
    final q = _queue;
    final graded = q?.counts.graded ?? 0;
    final header = AppPageHeader(
      title: t('التصحيح', 'Grading'),
      subtitle: (widget.title ?? '').trim().isEmpty ? null : widget.title!.trim(),
      icon: Icons.fact_check_outlined,
      onBack: () => Navigator.maybePop(context),
      onRefresh: _load,
      primaryAction: graded > 0
          ? AppButton.primary(
              key: const ValueKey('prj.grading.publishAll'),
              label: t('انشر كل الدرجات المصحّحة', 'Publish every graded team'),
              icon: Icons.campaign_outlined,
              busy: _publishing,
              onPressed: _publishAll,
            )
          : null,
      actions: [
        AppIconButton(key: const ValueKey('prj.grading.export'), icon: Icons.file_download_outlined, tooltip: t('تصدير', 'Export'), onPressed: q == null ? null : _export),
        ?widget.help,
      ],
    );
    final Widget body;
    if (q == null) {
      final e = _error;
      body = e != null
          ? Center(child: AppErrorState(message: e is ApiException ? prjErrorMessage(e) : null, onRetry: _load))
          : const AppListSkeleton(items: 5);
    } else {
      body = LayoutBuilder(builder: (context, box) {
        final split = box.maxWidth >= PrjGradingLayout.splitFrom;
        final queue = PrjGradingQueue(
          queue: q,
          filter: _filter,
          selectedTeamId: split ? _open?.id : null,
          onFilter: _setFilter,
          onOpen: (it) => _openTeam(it, split: split),
          onMore: _loadMore,
          loadingMore: _more,
        );
        if (!split) return queue;
        final open = _open;
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: PrjGradingLayout.queue, child: queue),
          VerticalDivider(width: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.divider),
          Expanded(
            child: open == null
                ? Center(
                    child: AppEmpty(
                      icon: Icons.rate_review_outlined,
                      title: t('اختر فريقًا', 'Pick a team'),
                      message: t('تظهر ملفات الفريق ومعايير التقييم هنا', 'The team\'s files and the rubric show here'),
                    ),
                  )
                : ValueListenableBuilder<int>(
                    valueListenable: _tick,
                    builder: (context, n, _) => PrjTeamReview(
                      key: ValueKey('prj.review.${open.id}'),
                      api: widget.api,
                      courseId: _cid,
                      projectId: _pid,
                      teamId: open.id,
                      runner: widget.runner,
                      refreshTick: n,
                      onGraded: () => _load(silent: true),
                      onDirty: (v) {
                        if (v != _dirty) setState(() => _dirty = v);
                      },
                    ),
                  ),
          ),
        ]);
      });
    }
    return AppUnsavedGuard(
      dirty: _dirty,
      child: BasePage(
        useWebCard: true,
        width: AppWidth.wide,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            header,
            Expanded(child: body),
          ]),
        ),
      ),
    );
  }
}
