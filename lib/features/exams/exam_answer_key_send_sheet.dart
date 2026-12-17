// Sending the model answer to students (D-2782 – D-2787; plan D:/platform/EXAMKEY_PLAN.md, F4): the status card of
// "Get result", the confirm sheet, the "exam not over" sheet and the one flow that runs a send / withdraw with its 409s.
// The widgets are plain values (test/ui/exam_key_send_layout_test.dart); the flow functions call the server.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAction, ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer, ReviewPending;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examParseUtc;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show PublishBlockedSheet, PublishChoice;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaBanner;

/// The teacher preview the «معاينة نموذج الإجابة» buttons open: F3's `openExamPreview` (exam_preview_screen.dart). Kept
/// as a settable hook so a test can swap or clear it; while it is null those buttons are not drawn.
typedef ExamPreviewOpener = Future<void> Function(BuildContext context, {required int examId, required String title, bool initialKey});
ExamPreviewOpener? examPreviewOpener = openExamPreview;

/// What the confirm sheet answers: send, with or without the explanations.
class KeySendChoice {
  const KeySendChoice({required this.explain});
  final bool explain;
}

String _studentsText(int n) =>
    countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

/// The confirm before sending: what the student will see, who gets it, who waits for their marking.
class KeySendSheet extends StatefulWidget {
  const KeySendSheet({super.key, required this.title, required this.count, this.waiting = 0, this.single = false, this.explain = true, this.onPreview});

  /// The person (single) or the exam.
  final String title;

  /// Students who get it now; those whose marking is not complete wait ([waiting]).
  final int count, waiting;
  final bool single, explain;

  /// «معاينة نموذج الإجابة»; null hides it.
  final VoidCallback? onPreview;

  @override
  State<KeySendSheet> createState() => _KeySendSheetState();
}

class _KeySendSheetState extends State<KeySendSheet> {
  late bool _explain = widget.explain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final who = widget.single ? widget.title : _studentsText(widget.count);
    return AppSheetContent(icon: Icons.key_rounded, title: t('إرسال نموذج الإجابة', 'Send the model answer'), children: [
      Text(
          t('سيرى الطالب كل سؤال كما ظهر له، وإجابته، والإجابة الصحيحة، ودرجة السؤال ودرجته فيه.',
              'The student sees each question as it appeared to them, their answer, the right answer, the question\'s mark and their mark.'),
          style: AppType.body(context).copyWith(height: 1.5)),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppStatusBadge(key: const ValueKey('keysend.who'), label: t('يصل إلى $who', 'Goes to $who'), tone: AppTone.success, icon: Icons.send_rounded, dense: true),
        if (widget.waiting > 0)
          AppStatusBadge(
              key: const ValueKey('keysend.waiting'),
              label: t('${_studentsText(widget.waiting)} بعد اكتمال تصحيحهم', '${_studentsText(widget.waiting)} once marked'),
              tone: AppTone.warning,
              icon: Icons.hourglass_empty_rounded,
              dense: true),
      ]),
      AppSwitchTile(key: const ValueKey('keysend.explain'), title: t('مع شرح الإجابات', 'With the explanations'), value: _explain, onChanged: (v) => setState(() => _explain = v)),
      Text(t('يصل الطالب إشعار، ويمكنك سحب النموذج لاحقًا.', 'The student is notified, and you can withdraw it later.'), style: AppType.meta(context).copyWith(color: c.textLight)),
      AppSpace.gapMd,
      AppButton.primary(
          key: const ValueKey('keysend.confirm'),
          label: widget.single ? t('إرسال إلى ${widget.title}', 'Send to ${widget.title}') : t('إرسال', 'Send'),
          icon: Icons.send_rounded,
          expand: true,
          onPressed: () => Navigator.of(context).pop(KeySendChoice(explain: _explain))),
      if (widget.onPreview != null) ...[
        AppSpace.gapXs,
        AppButton.secondary(key: const ValueKey('keysend.preview'), label: t('معاينة نموذج الإجابة', 'Preview the model answer'), icon: Icons.visibility_outlined, expand: true, onPressed: widget.onPreview),
      ],
    ]);
  }
}

/// What the "exam not over" sheet answers.
enum KeyNotOverChoice { closeNow, later }

/// 409 `exam_not_over`: the exam must end, and nobody still answering, before the model answer goes out.
class KeyNotOverSheet extends StatelessWidget {
  const KeyNotOverSheet({super.key, required this.notOver, this.canClose = true});
  final ExamNotOver notOver;

  /// false after the exam was closed already: the people still answering are what is left.
  final bool canClose;

  @override
  Widget build(BuildContext context) {
    final answering = notOver.stillAnswering;
    return AppSheetContent(icon: Icons.hourglass_top_rounded, title: t('الاختبار لم ينتهِ بعد', 'The exam is not over yet'), children: [
      Text(
          canClose
              ? t('يُرسل نموذج الإجابة بعد انتهاء الاختبار حتى لا يصل إلى من لم يُنهِ إجابته.', 'The model answer goes out after the exam, so nobody who is still answering sees it.')
              : t('أُغلق الاختبار، لكن بعض الطلاب ما زالوا يجيبون.', 'The exam is closed, but some students are still answering.'),
          style: AppType.body(context).copyWith(height: 1.5)),
      if (answering.isNotEmpty) ...[
        AppSpace.gapSm,
        TeaBanner(key: const ValueKey('keynotover.answering'), icon: Icons.edit_note_rounded, text: answering),
      ],
      AppSpace.gapMd,
      if (canClose)
        AppButton.primary(
            key: const ValueKey('keynotover.close'), label: t('إنهاء الاختبار الآن', 'End the exam now'), icon: Icons.stop_circle_outlined, expand: true, onPressed: () => Navigator.of(context).pop(KeyNotOverChoice.closeNow)),
      if (canClose) AppSpace.gapXs,
      AppButton.secondary(key: const ValueKey('keynotover.later'), label: t('إرسال لاحقًا', 'Send later'), expand: true, onPressed: () => Navigator.of(context).pop(KeyNotOverChoice.later)),
    ]);
  }
}

/// The "model answer" card of Get Result: where it stands and the next step (plain values).
class KeyStatusCard extends StatelessWidget {
  const KeyStatusCard({
    super.key,
    required this.state,
    this.examOver = true,
    this.canSend = true,
    this.waiting = 0,
    this.busy = false,
    this.mailFailed = false,
    this.onSendAll,
    this.onWithdraw,
    this.onPreview,
    this.onCloseNow,
    this.onResend,
  });
  final KeyReleaseState state;

  /// false: the exam has not ended; sending is refused by the server, so the card says so and offers «إنهاء الاختبار الآن».
  final bool examOver;

  /// Somebody graded to send to.
  final bool canSend;

  /// Attempts whose marking is not complete (they receive it when it is).
  final int waiting;
  final bool busy, mailFailed;
  final VoidCallback? onSendAll, onWithdraw, onPreview, onCloseNow, onResend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sentAt = state.sentAt == null ? null : examParseUtc(state.sentAt);
    final status = state.all && sentAt != null ? t('أُرسل للجميع منذ ${AppTime.dateTime(sentAt)}', 'Sent to everyone ${AppTime.dateTime(sentAt)}') : state.statusText;
    return AppCard(
      key: const ValueKey('result.key.card'),
      padding: AppSpace.block,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.key_rounded, size: AppIconSize.md, color: c.textDark),
          AppSpace.gapSm,
          Expanded(child: Text(t('نموذج الإجابة', 'Model answer'), style: AppType.section(context))),
        ]),
        AppSpace.gapXs,
        Text(status, key: const ValueKey('result.key.status'), style: AppType.body(context).copyWith(color: state.any ? c.success : c.textMedium, fontWeight: FontWeight.w600)),
        if (waiting > 0) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(t('${_studentsText(waiting)} ينتظرون اكتمال التصحيح', '${_studentsText(waiting)} wait for their marking to finish'), key: const ValueKey('result.key.waiting'), style: AppType.meta(context)),
        ],
        if (!examOver) ...[
          AppSpace.gapSm,
          TeaBanner(
              key: const ValueKey('result.key.notOver'),
              icon: Icons.hourglass_top_rounded,
              color: c.warning,
              text: t('الاختبار لم ينتهِ، ويُرسل النموذج بعد انتهائه.', 'The exam is not over; the model answer can go out after it ends.'),
              action: onCloseNow == null ? null : AppButton.link(key: const ValueKey('result.key.closeNow'), label: t('إنهاء الاختبار الآن', 'End the exam now'), onPressed: busy ? null : onCloseNow)),
        ],
        if (mailFailed) ...[
          AppSpace.gapSm,
          TeaBanner(
              key: const ValueKey('result.key.mailFailed'),
              icon: Icons.mail_outline_rounded,
              color: c.danger,
              text: t('لم تُرسل الرسائل البريدية', 'The e-mails were not sent'),
              action: onResend == null ? null : AppButton.link(key: const ValueKey('result.key.resend'), label: t('أعد الإرسال', 'Send again'), onPressed: busy ? null : onResend)),
        ],
        AppSpace.gapMd,
        if (!state.all && canSend)
          AppButton.primary(key: const ValueKey('result.key.send'), label: t('إرسال للجميع', 'Send to everyone'), icon: Icons.send_rounded, expand: true, busy: busy, onPressed: busy || onSendAll == null ? null : onSendAll),
        if (state.any) ...[
          if (!state.all && canSend) AppSpace.gapXs,
          AppButton.secondary(key: const ValueKey('result.key.withdraw'), label: t('سحب', 'Withdraw'), icon: Icons.undo_rounded, expand: true, onPressed: busy ? null : onWithdraw),
        ],
        if (onPreview != null) ...[
          AppSpace.gapXs,
          AppButton.link(key: const ValueKey('result.key.preview'), label: t('معاينة نموذج الإجابة', 'Preview the model answer'), icon: Icons.visibility_outlined, onPressed: onPreview),
        ],
      ]),
    );
  }
}

/// How a send ended, for the caller.
enum KeyFlowEnd { sent, cancelled, failed, goToReview }

class KeyFlowResult {
  const KeyFlowResult(this.end, [this.outcome]);
  final KeyFlowEnd end;
  final KeySendOutcome? outcome;
  bool get sent => end == KeyFlowEnd.sent;
}

/// One send with its 409s: `exam_not_over` → «إنهاء الاختبار الآن» then once more; `review_pending` (to everyone) →
/// [PublishBlockedSheet] and, if chosen, again with `graded_only`. Everything else is a notice with its text.
Future<KeyFlowResult> runKeySend(
  BuildContext context, {
  required int examId,
  required ExamAnswerKeyApi api,
  required ExamAuthoringApi authoring,
  List<int>? attemptIds,
  bool all = false,
  bool gradedOnly = false,
  bool explain = true,
  bool notifyAgain = false,
  bool examClosed = false,
}) async {
  final r = await api.send(examId, attemptIds: attemptIds, all: all, gradedOnly: gradedOnly, explain: explain, notifyAgain: notifyAgain);
  if (!context.mounted) return const KeyFlowResult(KeyFlowEnd.cancelled);
  if (r.ok) {
    final o = KeySendOutcome.fromJson(r.map);
    showAppNotice(o.text, error: o.mailFailed);
    return KeyFlowResult(KeyFlowEnd.sent, o);
  }
  Future<KeyFlowResult> again({bool? graded, bool closed = false}) => runKeySend(context,
      examId: examId, api: api, authoring: authoring, attemptIds: attemptIds, all: all, gradedOnly: graded ?? gradedOnly, explain: explain, notifyAgain: notifyAgain, examClosed: closed || examClosed);

  final notOver = ExamNotOver.from(r);
  if (notOver != null) {
    final pick = await showAppSheet<KeyNotOverChoice>(context, (_) => KeyNotOverSheet(notOver: notOver, canClose: !examClosed));
    if (!context.mounted || pick != KeyNotOverChoice.closeNow) return const KeyFlowResult(KeyFlowEnd.cancelled);
    final c = await authoring.lifecycle(examId, ExamAction.close);
    if (!context.mounted) return const KeyFlowResult(KeyFlowEnd.cancelled);
    if (!c.ok) {
      showAppNotice(keyCodeText(c), error: true);
      return const KeyFlowResult(KeyFlowEnd.failed);
    }
    return again(closed: true);
  }
  final pending = all && !gradedOnly ? ReviewPending.from(r) : null;
  if (pending != null) {
    final pick = await showAppSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
    if (!context.mounted || pick == null) return const KeyFlowResult(KeyFlowEnd.cancelled);
    return pick == PublishChoice.publishReviewed ? again(graded: true) : const KeyFlowResult(KeyFlowEnd.goToReview);
  }
  showAppNotice(keyCodeText(r), error: true);
  return const KeyFlowResult(KeyFlowEnd.failed);
}

/// Withdraw after a confirm; true = done. Delivered notices are not recalled, and the question says so.
Future<bool> runKeyWithdraw(BuildContext context, {required int examId, required ExamAnswerKeyApi api, List<int>? attemptIds, bool all = false}) async {
  final ok = await appConfirm(context,
      danger: true,
      message: t('يختفي نموذج الإجابة عن الطلاب فورًا. الإشعارات التي وصلتهم لا تُسترد. متابعة؟', 'Students stop seeing the model answer at once. Notices already delivered are not recalled. Continue?'),
      confirmLabel: t('سحب', 'Withdraw'));
  if (!ok || !context.mounted) return false;
  final r = await api.withdraw(examId, attemptIds: attemptIds, all: all);
  if (!context.mounted) return false;
  if (!r.ok) {
    showAppNotice(keyCodeText(r), error: true);
    return false;
  }
  showAppNotice(t('سُحب نموذج الإجابة', 'The model answer was withdrawn'));
  return true;
}

/// «معاينة ما سيصل للطالب»: exactly the answers the student would get (`GET /attempts/{id}/key-view`), plain values.
class KeyViewSheet extends StatelessWidget {
  const KeyViewSheet({super.key, required this.title, required this.answers});
  final String title;
  final List<ResultAnswer> answers;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String mark(ResultAnswer a) => a.max == null ? '' : t('${_n(a.score ?? 0)} من ${_n(a.max!)}', '${_n(a.score ?? 0)} / ${_n(a.max!)}');
    return AppSheetContent(icon: Icons.visibility_outlined, title: t('ما سيصل إلى $title', 'What $title will get'), children: [
      if (answers.isEmpty) AppEmpty(icon: Icons.inbox_outlined, title: t('لا توجد إجابات', 'No answers')),
      for (final a in answers)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppCard(
            key: ValueKey('keyview.${a.questionId}'),
            padding: AppSpace.block,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(a.prompt, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
              AppSpace.gapXs,
              _line(context, t('إجابته', 'Their answer'), a.yourAnswerText.isEmpty ? t('لم يُجب', 'No answer') : a.yourAnswerText),
              if (a.correctText.isNotEmpty) _line(context, t('الإجابة الصحيحة', 'The right answer'), a.correctText, ok: true),
              if (a.modelAnswer != null) _line(context, t('الإجابة النموذجية', 'Model answer'), a.modelAnswer!, ok: true),
              if (a.explanation != null) _line(context, t('الشرح', 'Explanation'), a.explanation!),
              if (a.comment != null) _line(context, t('ملاحظة المعلم', 'Teacher\'s note'), a.comment!),
              if (mark(a).isNotEmpty) ...[
                AppSpace.gapXs,
                Text(mark(a), style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
              ],
            ]),
          ),
        ),
    ]);
  }

  static String _n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  Widget _line(BuildContext context, String label, String text, {bool ok = false}) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '$label: ', style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700, color: ok ? context.colors.success : null)),
            TextSpan(text: text, style: AppType.body(context)),
          ]),
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
        ),
      );
}
