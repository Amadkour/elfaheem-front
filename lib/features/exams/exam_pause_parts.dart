// The student's side of an exam the teacher paused (E2 / F4, D-2801): plain values only, so the layout harness pumps it.
//   - ExamPausedOverlay: covers the paper while the attempt is frozen: the teacher's note and the time that is kept;
//   - the pure helpers the screen uses: what the clock shows while paused, whether a save is held back, and whether the
//     paper came back after the resume.
// The screen (exam_taking_screen.dart) owns the calls and the 30 s watch; nothing here talks to the server.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show PauseState;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show clockText;

/// What the timer chip shows: while paused the frozen `seconds_left` (null = untimed), else the running clock's value.
int? examShownLeft({required int? running, required bool paused, int? frozen}) => paused ? frozen : running;

/// The paper of an attempt reply: false while the server hides it (`paper: {sections: [], hidden: true}`) or it is empty.
bool examPaperVisible(Map<String, dynamic> attempt) {
  final p = attempt['paper'];
  if (p is! Map || p['hidden'] == true) return false;
  final s = p['sections'];
  return s is List && s.isNotEmpty;
}

/// The list item's `paused: {at, note}` (a student item), null when it runs or on an older server.
PauseState? examListPause(Map<String, dynamic> exam) => PauseState.maybe(exam['paused']);

/// The calm line on a paused exam's card: the state and the teacher's note.
String examPausedLine([PauseState? p]) {
  final note = (p?.note ?? '').trim();
  final base = t('أوقفه المعلم مؤقتًا', 'Paused by the teacher');
  return note.isEmpty ? base : '$base — $note';
}

/// A save the screen holds back (the queue stays, flushed after the resume): while the attempt is paused.
bool examHoldSaves({required bool paused}) => paused;

/// The submit waits for unsaved answers (the screen flushes first): except from the pause overlay once the server
/// refuses them with 423 `exam_paused` (its 15 s grace is over, they can never be saved before the hand-in).
bool examSubmitBlockedByQueue({required bool queueEmpty, required bool paused, String? lastSaveCode}) =>
    !queueEmpty && !(paused && lastSaveCode == 'exam_paused');

class ExamPausedOverlay extends StatelessWidget {
  const ExamPausedOverlay({super.key, this.note = '', this.secondsLeft, this.onSubmit});

  /// The teacher's note (≤ 140 characters, may be empty).
  final String note;

  /// The frozen time the student keeps; null = an untimed exam.
  final int? secondsLeft;

  /// Hand in while paused (the server allows it); null hides the button.
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final left = secondsLeft;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        key: const ValueKey('exam.paused'),
        color: c.background,
        child: ExamPageWidth(
          width: AppWidth.form,
          builder: (side) => Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: side, vertical: AppSpace.lg),
              child: AppCard(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: AppIconBox(icon: Icons.pause_circle_rounded, tone: k.warn, size: AppTouch.min * 1.5)),
                  AppSpace.gapMd,
                  Text(t('أوقف المعلم الاختبار مؤقتًا', 'The teacher paused the exam'), style: AppType.headline(context), textAlign: TextAlign.center),
                  if (note.trim().isNotEmpty) ...[
                    AppSpace.gapSm,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                      decoration: BoxDecoration(color: k.warn.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
                      child: Text(note.trim(), key: const ValueKey('exam.paused.note'), style: AppType.bodyStrong(context).copyWith(color: k.warn.ink), textAlign: TextAlign.center),
                    ),
                  ],
                  AppSpace.gapSm,
                  Text(
                    left == null
                        ? t('لا وقت محدد لهذا الاختبار. سيعود تلقائيًا حين يستأنفه المعلم.', 'This exam has no time limit. It returns by itself when the teacher resumes it.')
                        : t('وقتك محفوظ ولا يجري الآن. سيعود الاختبار تلقائيًا حين يستأنفه المعلم.', 'Your time is kept and is not running. The exam returns by itself when the teacher resumes it.'),
                    style: AppType.body(context).copyWith(color: c.textMedium, height: 1.6),
                    textAlign: TextAlign.center,
                  ),
                  if (left != null) ...[
                    AppSpace.gapMd,
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                        decoration: BoxDecoration(color: k.well, borderRadius: BorderRadius.circular(AppRadius.control)),
                        child: Text(t('الوقت المتبقي ${appDigits(clockText(left))}', 'Time left ${appDigits(clockText(left))}'),
                            key: const ValueKey('exam.paused.left'), style: AppType.bodyStrong(context)),
                      ),
                    ),
                  ],
                  if (onSubmit != null) ...[
                    AppSpace.gapMd,
                    AppButton.secondary(key: const ValueKey('exam.paused.submit'), label: t('تسليم الاختبار الآن', 'Hand in now'), onPressed: onSubmit),
                  ],
                  AppSpace.gapSm,
                  Text(t('إجاباتك المحفوظة باقية، ويمكنك التسليم إن أردت.', 'Your saved answers stay, and you can still hand in.'),
                      style: AppType.meta(context).copyWith(color: c.textMedium), textAlign: TextAlign.center),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
