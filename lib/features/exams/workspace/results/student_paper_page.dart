// «ورقة الطالب» (exams redesign P6, DESIGN T08): one student's paper, every answer NEXT TO the model answer.
//
//   StudentPaperView      plain values (test/ui/exam_ws_paper_layout_test.dart)
//   StudentPaperPage      reads `/attempts/{a}/review` + `/key-view`, steps to the previous / next student in the results
//                         table's order (PaperOrder), switches between the student's attempts, changes one mark
//                         (`POST /answers/{id}/mark`), sends or withdraws the model answer for this student, prints
//   openStudentPaper(…)   pushes it; true = something changed (the caller reads again)
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorText;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_dashboard_kit.dart' show AppBreadcrumb;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show runKeyWithdraw;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_review.dart' show ExamReviewApi;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show MarkEditor, loadExamStudentNames;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart' show resultErrorText;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show ProctorReportScreen;
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show p8SaveBytes;
import 'package:flutter_education_app/features/exams/workspace/sheets/key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/ws_sheet_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_view.dart' show WsNumberBadge;
import 'package:flutter_education_app/features/exams/workspace/tabs/results/student_paper_data.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/base_page.dart';

// ─────────────────────────────── plain ───────────────────────────────

class StudentPaperView extends StatefulWidget {
  const StudentPaperView({
    super.key,
    required this.paper,
    required this.name,
    this.attempts = const [],
    this.position,
    this.total,
    this.keyWhy,
    this.onAttempt,
    this.onPrevious,
    this.onNext,
    this.onSendKey,
    this.onWithdrawKey,
    this.onPrint,
    this.onProctor,
    this.onEdit,
    this.onFile,
    this.busy = false,
  });

  final StudentPaper paper;
  final String name;

  /// The student's attempts (the switcher shows from two).
  final List<PaperAttempt> attempts;

  /// «٧ من ٤٠» (1-based); null = the order is not known.
  final int? position, total;

  /// Why the model answer cannot go to this student now (drawn under the disabled button).
  final String? keyWhy;
  final ValueChanged<int>? onAttempt;
  final VoidCallback? onPrevious, onNext, onSendKey, onWithdrawKey, onPrint, onProctor;
  final ValueChanged<PaperAnswer>? onEdit, onFile;
  final bool busy;

  @override
  State<StudentPaperView> createState() => _StudentPaperViewState();
}

class _StudentPaperViewState extends State<StudentPaperView> {
  PaperFilter _filter = PaperFilter.all;
  AnswerPairView _view = AnswerPairView.both;

  @override
  Widget build(BuildContext context) {
    final p = widget.paper;
    final shown = p.of(_filter);
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < kWsPhoneBelow;
      final filters = AppTabs(
        key: const ValueKey('xw.paper.filter'),
        hug: true,
        items: [
          AppTabItem(xwFill(phone ? 'xw_p6_paper_all_short' : 'xw_p6_paper_all', {'n': appNumber(p.answers.length)})),
          AppTabItem(xwFill('xw_p6_paper_wrong', {'n': appNumber(p.of(PaperFilter.wrong).length)})),
          AppTabItem(xwFill('xw_p6_paper_partial', {'n': appNumber(p.of(PaperFilter.partial).length)})),
        ],
        index: _filter.index,
        onChanged: (i) => setState(() => _filter = PaperFilter.values[i]),
      );
      final key = _keyButton(phone);
      final print = widget.onPrint == null
          ? null
          : AppButton.secondary(
              key: const ValueKey('xw.paper.print'),
              label: xw('xw_p6_paper_print'),
              icon: Icons.print_outlined,
              expand: phone,
              size: AppButtonSize.sm,
              onPressed: widget.onPrint);
      final gap = SizedBox(height: phone ? AppSpace.sm : AppSpace.md);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _head(context, phone),
        gap,
        if (phone) ...[
          ?key,
          if (key != null) gap,
          Align(alignment: AlignmentDirectional.centerStart, child: filters),
          AppSpace.gapXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppTabs(
              key: const ValueKey('xw.paper.view'),
              hug: true,
              items: [AppTabItem(xw('xw_pair_answer')), AppTabItem(xw('xw_pair_model')), AppTabItem(xw('xw_pair_both'))],
              index: _view.index,
              onChanged: (i) => setState(() => _view = AnswerPairView.values[i]),
            ),
          ),
        ] else
          Row(children: [
            Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: filters)),
            AppSpace.gapSm,
            ?print,
            if (print != null && key != null) AppSpace.gapXs,
            ?key,
          ]),
        if (widget.keyWhy != null && widget.onSendKey == null && widget.onWithdrawKey == null) ...[
          AppSpace.gapXs,
          Text(widget.keyWhy!, textAlign: phone ? TextAlign.start : TextAlign.end, style: AppType.meta(context)),
        ],
        gap,
        if (shown.isEmpty)
          AppEmpty(
              icon: Icons.check_circle_outline_rounded,
              title: xw(p.answers.isEmpty ? 'xw_p6_paper_empty' : (_filter == PaperFilter.wrong ? 'xw_p6_paper_no_wrong' : 'xw_p6_paper_no_partial'))),
        for (final (i, a) in shown.indexed) ...[if (i > 0) gap, _AnswerCard(answer: a, phone: phone, view: _view, onEdit: widget.onEdit, onFile: widget.onFile)],
        if (phone) ...[
          if (print != null) ...[gap, print],
          if (widget.total != null) ...[gap, _steps(context, true)],
        ],
      ]);
    });
  }

  Widget? _keyButton(bool phone) {
    if (widget.onWithdrawKey != null) {
      return AppButton.secondary(
          key: const ValueKey('xw.paper.withdraw'),
          label: xw('xw_p6_paper_withdraw'),
          icon: Icons.key_off_rounded,
          expand: phone,
          size: phone ? AppButtonSize.md : AppButtonSize.sm,
          onPressed: widget.busy ? null : widget.onWithdrawKey);
    }
    if (widget.onSendKey == null && widget.keyWhy == null) return null;
    return AppButton.tonal(
        key: const ValueKey('xw.paper.sendKey'),
        label: xw('xw_p6_paper_send'),
        icon: Icons.key_rounded,
        expand: phone,
        size: phone ? AppButtonSize.md : AppButtonSize.sm,
        onPressed: widget.busy ? null : widget.onSendKey);
  }

  Widget _steps(BuildContext context, bool phone) {
    final count = widget.position == null
        ? const SizedBox.shrink()
        : Text(xwFill('xw_p6_paper_of', {'i': appNumber(widget.position!), 'n': appNumber(widget.total!)}), style: AppType.meta(context));
    final prev = AppButton.secondary(
        key: const ValueKey('xw.paper.prev'),
        label: xw('xw_p6_previous'),
        icon: Icons.chevron_left_rounded,
        size: phone ? AppButtonSize.md : AppButtonSize.sm,
        expand: phone,
        onPressed: widget.onPrevious);
    final next = AppButton.secondary(
        key: const ValueKey('xw.paper.next'),
        label: xw('xw_p6_next'),
        icon: Icons.chevron_right_rounded,
        size: phone ? AppButtonSize.md : AppButtonSize.sm,
        expand: phone,
        onPressed: widget.onNext);
    return Row(mainAxisSize: phone ? MainAxisSize.max : MainAxisSize.min, children: [
      phone ? Expanded(child: prev) : prev,
      AppSpace.gapXs,
      count,
      AppSpace.gapXs,
      phone ? Expanded(child: next) : next,
    ]);
  }

  Widget _head(BuildContext context, bool phone) {
    final c = context.colors;
    final p = widget.paper;
    final when = [
      if (p.submittedAt != null) xwFill('xw_p6_paper_handed', {'when': '${AppTime.date(p.submittedAt!, pattern: 'EEEE')} ${AppTime.time(p.submittedAt!)}'}),
      if (p.minutes != null) xwCount(p.minutes!, 'xw_n_minutes'),
    ].join(' · ');
    final current = widget.attempts.indexWhere((a) => a.id == p.attemptId);
    final chips = Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      if (widget.attempts.length > 1)
        PopupMenuButton<int>(
          key: const ValueKey('xw.paper.attempt'),
          tooltip: xw('xw_p6_paper_attempts'),
          position: PopupMenuPosition.under,
          initialValue: p.attemptId,
          onSelected: widget.onAttempt,
          itemBuilder: (_) => [
            for (final (i, a) in widget.attempts.indexed)
              PopupMenuItem(value: a.id, child: Text(xwFill('xw_p6_paper_attempt', {'i': appNumber(i + 1), 'n': appNumber(widget.attempts.length)}), style: AppType.row(context))),
          ],
          child: _PaperChip(
              icon: Icons.expand_more_rounded, label: xwFill('xw_p6_paper_attempt', {'i': appNumber(current + 1), 'n': appNumber(widget.attempts.length)})),
        ),
      _PaperChip(
          key: const ValueKey('xw.paper.proctor'),
          icon: p.flagged ? Icons.gpp_maybe_outlined : Icons.verified_user_outlined,
          label: xw(p.flagged ? 'xw_p6_paper_flagged' : 'xw_p6_paper_clean'),
          tone: p.flagged ? c.kit.warn : null,
          onTap: widget.onProctor),
      _PaperChip(
          icon: Icons.key_rounded,
          label: p.keySentAt == null ? xw('xw_p6_paper_key_no') : xwFill('xw_p6_paper_key_yes', {'when': AppTime.date(p.keySentAt!, pattern: 'd MMMM')}),
          tone: p.keySentAt == null ? null : c.kit.ok),
    ]);
    final who = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)),
      if (when.isNotEmpty) Text(when, style: AppType.meta(context)),
      if (p.info.isNotEmpty) Text([for (final v in p.info.values) if (v.trim().isNotEmpty) v.trim()].join(' · '), style: AppType.meta(context)),
      AppSpace.gapXs,
      chips,
    ]);
    final mark = Column(crossAxisAlignment: phone ? CrossAxisAlignment.start : CrossAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
      Text.rich(TextSpan(children: [
        TextSpan(text: paperNum(p.score), style: AppType.figureLarge(context)),
        TextSpan(text: ' ${xwFill('xw_p6_paper_out_of', {'max': paperNum(p.max)})}', style: AppType.meta(context)),
      ])),
      AppStatusBadge(
          label: xw(!p.marked ? 'xw_p6_waiting' : (p.passed == null ? 'xw_p6_graded' : (p.passed! ? 'xw_p6_pass' : 'xw_p6_fail'))),
          tone: !p.marked ? AppTone.warning : (p.passed == null ? AppTone.info : (p.passed! ? AppTone.success : AppTone.danger))),
    ]);
    final avatar = AppAvatar(name: widget.name, size: AppSpace.xxl + AppSpace.xxs);
    return AppCard(
      key: const ValueKey('xw.paper.head'),
      child: phone
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [avatar, AppSpace.gapSm, Expanded(child: who)]),
              AppSpace.gapSm,
              mark,
            ])
          : Row(children: [
              avatar,
              AppSpace.gapMd,
              Expanded(child: who),
              AppSpace.gapMd,
              mark,
              if (widget.total != null) ...[AppSpace.gapLg, _steps(context, false)],
            ]),
    );
  }
}

class _PaperChip extends StatelessWidget {
  const _PaperChip({super.key, required this.icon, required this.label, this.tone, this.onTap});
  final IconData icon;
  final String label;
  final KitTone? tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = tone?.tint ?? c.cardBg;
    final ink = tone == null ? c.textMedium : appInkOn(context, tone!.ink, bg);
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: tone == null ? c.divider : bg, width: AppBorder.hairline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: onTap == null ? AppSpace.xxs : AppSpace.xs),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: AppIconSize.sm, color: ink),
            const SizedBox(width: AppSpace.xxs),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink))),
          ]),
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer, required this.phone, required this.view, this.onEdit, this.onFile});
  final PaperAnswer answer;
  final bool phone;
  final AnswerPairView view;
  final ValueChanged<PaperAnswer>? onEdit, onFile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = answer;
    final ink = switch (a.tone) {
      AnswerTone.wrong || AnswerTone.unanswered => c.kit.error.ink,
      AnswerTone.partial => c.kit.warn.ink,
      _ => c.textDark,
    };
    return AppCard(
      key: ValueKey('xw.paper.q.${a.n}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          WsNumberBadge(a.n),
          AppSpace.gapXs,
          Expanded(
              child: Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text(a.prompt.isEmpty ? '—' : a.prompt, style: AppType.bodyStrong(context)))),
          AppSpace.gapXs,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
            decoration: BoxDecoration(borderRadius: AppRadius.chipAll, border: Border.all(color: c.divider, width: AppBorder.hairline)),
            child: Text('${paperNum(a.score ?? a.proposed)} / ${paperNum(a.max)}',
                textDirection: TextDirection.ltr, style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, ink, c.cardBg))),
          ),
          if (onEdit != null && a.answerId != null)
            AppIconButton(
                key: ValueKey('xw.paper.edit.${a.n}'), icon: Icons.edit_outlined, tooltip: xw('xw_p6_paper_edit_mark'), onPressed: () => onEdit!(a)),
        ]),
        if (a.voided) ...[AppSpace.gapXs, Text(xw('xw_p6_paper_voided'), style: AppType.meta(context))],
        AppSpace.gapSm,
        AnswerPair(answer: a.answer, model: a.model, tone: a.tone, view: phone ? view : null),
        if (a.file != null && onFile != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(label: xw('xw_p6_paper_file'), icon: Icons.download_rounded, onPressed: () => onFile!(a)),
          ),
        if ((a.comment ?? '').trim().isNotEmpty) ...[
          AppSpace.gapXs,
          WsNote(icon: Icons.chat_bubble_outline_rounded, text: xwFill('xw_p6_paper_note', {'note': a.comment!.trim()}), tone: c.kit.primaryTone),
        ],
      ]),
    );
  }
}

// ─────────────────────────────── the page ───────────────────────────────

Future<bool> openStudentPaper(BuildContext context, {required ExamWsFacts facts, required int attemptId, VoidCallback? onChanged}) async =>
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => StudentPaperPage(facts: facts, attemptId: attemptId, onChanged: onChanged))) ?? false;

class StudentPaperPage extends StatefulWidget {
  const StudentPaperPage({super.key, required this.facts, required this.attemptId, this.onChanged, this.authoring, this.keys, this.review, this.now});
  final ExamWsFacts facts;
  final int attemptId;

  /// A mark, or the model answer, changed.
  final VoidCallback? onChanged;
  final ExamAuthoringApi? authoring;
  final ExamAnswerKeyApi? keys;
  final ExamReviewApi? review;
  final DateTime? now;

  @override
  State<StudentPaperPage> createState() => _StudentPaperPageState();
}

class _StudentPaperPageState extends State<StudentPaperPage> {
  late final ExamAuthoringApi _api = widget.authoring ?? ExamAuthoringApi();
  late final ExamAnswerKeyApi _keys = widget.keys ?? ExamAnswerKeyApi();
  late final ExamReviewApi _review = widget.review ?? ExamReviewApi();
  late int _id = widget.attemptId;
  late PaperOrder _order = PaperOrder.of(widget.facts.id) ?? const PaperOrder();
  final _names = <int, String>{};
  StudentPaper? _paper;
  String? _error;
  bool _busy = false, _changed = false;

  ExamWsFacts get f => widget.facts;

  @override
  void initState() {
    super.initState();
    _load();
    // opened from a link or a push: the order is read once, after the paper
    if (_order.indexOf(_id) < 0) _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final s = await ResultsLoader(f.id).load();
      if (!mounted) return;
      setState(() => _order = PaperOrder.fromBoard(s.board().stats.entries, s.siblings));
      PaperOrder.remember(f.id, _order);
    } on ResultsFailure {
      // the paper stands on its own: no previous / next
    }
  }

  Future<void> _load() async {
    final id = _id;
    final res = await Future.wait<EngineResult>([_api.attemptReview(id), _keys.keyView(id)]);
    if (!mounted || id != _id) return;
    if (!res[0].ok) return setState(() => _error = resultErrorText(res[0]));
    final p = StudentPaper.fromJson(res[0].map, res[1].ok ? res[1].map : null);
    setState(() {
      _paper = p;
      _error = null;
    });
    final sid = p.studentId;
    if (sid != null && _name == null) {
      await loadExamStudentNames(f.id, {sid}, _names, audience: false, roster: false);
      if (mounted) setState(() {});
    }
  }

  void _go(int id) {
    if (id == _id) return;
    setState(() {
      _id = id;
      _paper = null;
      _error = null;
    });
    _load();
  }

  int get _at => _order.indexOf(_id);
  String? get _name => _at >= 0 ? _order.stops[_at].name : _names[_paper?.studentId];
  String get _shownName => _name ?? xwFill('xw_p6_paper_nameless', {'n': appDigits('${_paper?.studentId ?? _id}')});

  void _touched() {
    _changed = true;
    widget.onChanged?.call();
  }

  Future<void> _edit(PaperAnswer a) async {
    final saved = await showAppSheet<bool>(
        context,
        (_) => MarkEditor(
            item: a.reviewItem(_id),
            onSave: ({double? score, Map<String, double>? criteria, String? comment}) async {
              final r = await _review.mark(a.answerId!, score: score, criteria: criteria, comment: comment);
              if (!r.ok) showAppNotice(resultErrorText(r), error: true);
              return r.ok;
            }));
    if (saved == true && mounted) {
      _touched();
      await _load();
    }
  }

  Future<void> _file(PaperAnswer a) async {
    final meta = asMap(asMap(a.raw['answer'])['file']);
    try {
      await p8SaveBytes(await _api.answerFile(_id, a.questionId), a.file ?? 'answer', mime: '${meta['content_type'] ?? 'application/octet-stream'}');
    } catch (e) {
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
  }

  Future<void> _sendKey() async {
    final end = await openKeySend(context,
        examId: f.id, title: f.title, onlyOne: KeyPerson(attemptId: _id, name: _shownName), published: f.resultsVisible, examClosed: f.closed || f.ended(now: widget.now), api: _keys);
    if (end == KeySendEnd.sent && mounted) {
      _touched();
      await _load();
    }
  }

  Future<void> _withdraw() async {
    setState(() => _busy = true);
    final done = await runKeyWithdraw(context, examId: f.id, api: _keys, attemptIds: [_id]);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      _touched();
      await _load();
    }
  }

  void _print() {
    final p = _paper;
    if (p == null) return;
    showAppExportSheet(context, bilingualExport(() => studentPaperExport(p, student: _shownName, exam: f.title)), formats: const [AppExportFormat.pdf, AppExportFormat.docx]);
  }

  @override
  Widget build(BuildContext context) {
    final p = _paper;
    final at = _at;
    final stops = _order.stops;
    final keyOn = f.keyApplies && p != null;
    final Guard guard = !keyOn
        ? const Guard.ok()
        : (p.marked ? ExamWsGuards(f, now: widget.now).canSendKey(toOne: true) : const Guard.no('review_pending', 'xw_why_review_pending'));
    final sent = p?.keySentAt != null;
    final log = AppIconButton(
        key: const ValueKey('xw.paper.log'),
        icon: Icons.history_rounded,
        tooltip: xw('xw_p6_tool_log'),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => ExamGradeLogScreen(examId: f.id, examTitle: f.title, attemptId: _id, attemptNames: {_id: _shownName}))));
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) Navigator.of(context).pop(_changed);
      },
      child: T2Scope(
        child: BasePage(
          key: const ValueKey('xw.paper'),
          width: AppWidth.content,
          useWebCard: false,
          enableFooterWidget: false,
          appBar: AppHeader(title: p == null && _name == null ? xw('xw_p6_paper_title_short') : xwFill('xw_p6_paper_title', {'name': _shownName}), actions: [log]),
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.gutter(MediaQuery.sizeOf(context).width), vertical: AppSpace.md),
            children: [
              AppWidthBox(
                width: AppWidth.content,
                gutters: false,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (wide && p != null) ...[
                    AppBreadcrumb(parts: [xw('xw_p6_exams'), f.title, xw('xw_tab_results'), _shownName]),
                    AppSpace.gapSm,
                  ],
                  if (_error != null)
                    AppErrorState(message: _error!, onRetry: _load)
                  else if (p == null)
                    const AppListSkeleton(items: 5, padding: EdgeInsets.zero)
                  else
                    StudentPaperView(
                      key: ValueKey(_id),
                      paper: p,
                      name: _shownName,
                      attempts: _order.attemptsOf(_id),
                      position: at < 0 ? null : at + 1,
                      total: at < 0 ? null : stops.length,
                      keyWhy: !keyOn || guard.allowed ? null : guard.reason,
                      busy: _busy,
                      onAttempt: _go,
                      onPrevious: at > 0 ? () => _go(stops[at - 1].attemptId) : null,
                      onNext: at >= 0 && at < stops.length - 1 ? () => _go(stops[at + 1].attemptId) : null,
                      onSendKey: keyOn && !sent && guard.allowed ? _sendKey : null,
                      onWithdrawKey: keyOn && sent ? _withdraw : null,
                      onPrint: _print,
                      onProctor: AppConfig.disableList.contains('exam.proctor.report') || f.paper
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProctorReportScreen(attemptId: _id, studentName: _shownName))),
                      onEdit: f.exam.canManage ? _edit : null,
                      onFile: _file,
                    ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
