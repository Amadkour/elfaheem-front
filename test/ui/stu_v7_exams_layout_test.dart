// v7 student exams (Stu2Exams take): the new sitting pieces never overflow (320x640 and 1400x900, ar / en, text 1.3).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamSubmitSheet;
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  testWidgets('sitting pieces: flag, match board, upload, paper note, grid panel, submit sheet', (tester) async {
    final ids = List.generate(20, (i) => i + 1);
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          Row(children: [
            const Expanded(child: Text('Choose, 2 marks')),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: ExamFlagPill(flagged: true, onTap: () {})),
          ]),
          ExamMatchBoard(
            left: const ['2 to the power 0', '2 to the power 3', '3 squared'],
            right: const ['100', '1', '9', '8'],
            pairs: const {'2 to the power 0': '1'},
            onChanged: (_) {},
          ),
          ExamUploadZone(fileName: 'a-very-long-answer-photo-name-from-the-phone-camera.jpg', onPick: () {}),
          const ExamPaperNote(),
          const ExamWordCount(text: 'one two three', saved: true),
          ExamQuestionPanel(answered: {for (final i in ids) i: i != 19}, questionIds: ids, current: 0, onJump: (_) {}, flagged: const {4, 15}, onSubmit: () {}),
          const ExamSubmitSheet(answered: 18, left: 1, firstLeft: 19, remainingSeconds: 1934, saved: 2),
        ]),
      ),
    );
  });
}
