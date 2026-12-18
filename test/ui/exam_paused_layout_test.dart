// ExamPausedOverlay (E2 / F4): no overflow at 320 and 1400 wide, Arabic and English, text at 130 %, timed and untimed,
// with and without a note, with a long note.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  final notes = {'none': '', 'short': 'Fire drill', 'long': 'استراحة قصيرة وسنعود بعد قليل بإذن الله، يرجى عدم مغادرة الصفحة ' * 2};
  for (final e in notes.entries) {
    for (final left in <int?>[1500, 3725, 0, null]) {
      testWidgets('paused overlay: note ${e.key}, left $left', (tester) async {
        await expectNoLayoutErrors(tester, () => ExamPausedOverlay(note: e.value, secondsLeft: left, onSubmit: () {}));
      });
    }
  }
  testWidgets('paused overlay: no hand-in button', (tester) async {
    await expectNoLayoutErrors(tester, () => const ExamPausedOverlay(note: 'x', secondsLeft: 60));
  });
}
