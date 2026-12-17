// The answer key drawn on a sitting question (ExamQuestionCard.reveal, imageLoader, pointsBadge, read-only) never
// overflows at 320 x 640 / 1400 x 900, ar / en, text x 1.3, for every question type, with a wrong pick and a long model
// answer; the sitting without a reveal keeps its defaults.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show QuestionReveal;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultRubricRow;
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'Photosynthesis converts light energy into chemical energy stored in glucose, releasing oxygen as a by-product. ';

PaperQuestion _q(String type, Map<String, dynamic> body, {Map<String, dynamic>? answer, double points = 2}) => PaperQuestion(
    questionId: 7, type: type, points: points, body: {'prompt': '$_long$_long', ...body}, answer: answer, sectionIndex: 0, index: 2);

final _section = PaperSection(sectionId: 1, title: 'Section one: plants and light', mode: 'online', navigation: 'one_way', questions: const []);

final _opts = [
  for (final i in ['o1', 'o2', 'o3', 'o4']) {'id': i, 'text': 'Choice $i: $_long'},
];

class _Case {
  const _Case(this.q, this.reveal);
  final PaperQuestion q;
  final QuestionReveal reveal;
}

List<_Case> _cases() => [
      _Case(_q('mcq_single', {'options': _opts}, answer: {'option': 'o2'}),
          const QuestionReveal(correctIds: {'o1'}, studentPickIds: {'o2'}, display: 'أ', verdict: 'wrong')),
      _Case(_q('mcq_multi', {'options': _opts}, answer: {'options': ['o1', 'o3']}),
          const QuestionReveal(correctIds: {'o1', 'o2'}, studentPickIds: {'o1', 'o3'}, display: 'أ، ب', verdict: 'partial')),
      _Case(_q('true_false', {}, answer: {'value': false}), const QuestionReveal(display: 'صح', verdict: 'wrong')),
      _Case(_q('fill_blank', {'prompt': 'The ___ is the powerhouse of the ___.', 'blanks_count': 2}, answer: {'blanks': ['x', 'y']}),
          const QuestionReveal(display: 'mitochondrion، cell', verdict: 'wrong')),
      _Case(_q('matching', {'left': ['a', 'b'], 'right': ['1', '2']}, answer: {'pairs': {'a': '2'}}),
          const QuestionReveal(display: 'a ← 1، b ← 2', verdict: 'partial')),
      _Case(_q('ordering', {'items': ['one', 'two', 'three']}, answer: {'order': ['three', 'one', 'two']}),
          const QuestionReveal(display: 'one، two، three', verdict: 'wrong')),
      _Case(_q('numeric', {'units': ['m']}, answer: {'value': '3', 'unit': 'm'}), const QuestionReveal(display: '9.8 m', verdict: 'wrong')),
      _Case(_q('short_answer', {}, answer: {'text': 'Oxygen'}),
          QuestionReveal(modelText: _long * 2, rubric: [ResultRubricRow(criterion: _long, points: 1.5), ResultRubricRow(criterion: 'Names oxygen', points: 1)])),
      _Case(_q('essay', {}, answer: {'text': 'It makes food.'}),
          QuestionReveal(modelText: _long * 4, rubric: [ResultRubricRow(criterion: _long)], verdict: 'partial')),
      _Case(_q('file_upload', {}, answer: {'file': {'name': 'answer-sheet-with-a-very-long-file-name-photo.jpg'}}),
          QuestionReveal(modelText: _long, verdict: 'correct')),
    ];

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('every question type, revealed and read-only', (tester) async {
    for (final c in _cases()) {
      await expectNoLayoutErrors(tester, () => ExamQuestionCard(
          question: c.q, section: _section, enabled: false, onAnswer: (_) {}, number: 3, reveal: c.reveal, pointsBadge: 'Your mark 2 of 3'));
    }
  });

  testWidgets('a preview: key without a student pick, marks badge, no verdict', (tester) async {
    await expectNoLayoutErrors(tester, () => ExamQuestionCard(
        question: _cases().first.q, section: _section, enabled: false, onAnswer: (_) {}, pointsBadge: '2 marks',
        reveal: const QuestionReveal(correctIds: {'o3'}, display: 'ج')));
  });

  testWidgets('an image through imageLoader, while loading and when it fails', (tester) async {
    final q = _q('mcq_single', {'options': _opts, 'media': [{'id': 'm1', 'alt': 'A leaf under light'}]});
    // a 1x1 png
    final png = Uint8List.fromList(const [
      137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65,
      84, 120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
    ]);
    final calls = <String>[];
    await expectNoLayoutErrors(tester, () => ExamQuestionCard(
        question: q, section: _section, enabled: false, onAnswer: (_) {},
        imageLoader: (id) async { calls.add(id); return png; }));
    expect(calls, isNotEmpty);
    expect(calls.toSet(), {'m1'});
    final q2 = _q('mcq_single', {'options': _opts, 'media': [{'id': 'm2', 'alt': ''}]});
    await expectNoLayoutErrors(tester, () => ExamQuestionCard(
        question: q2, section: _section, enabled: false, onAnswer: (_) {}, imageLoader: (id) async => throw Exception('no')));
  });

  testWidgets('option tiles: correct, wrong pick, plain', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: Column(children: [
          ExamOptionTile(text: 'Oxygen, a gas ' * 8, mark: 'A', selected: false, reveal: ExamOptionReveal.correct),
          ExamOptionTile(text: 'Carbon dioxide ' * 8, mark: 'B', selected: true, picked: true, reveal: ExamOptionReveal.wrong),
          ExamOptionTile(text: 'Nitrogen', mark: 'C', selected: false),
        ])));
  });

  testWidgets('the sitting without a reveal draws no key', (tester) async {
    AppConfig.lang = 'en';
    final q = _cases().first.q;
    await tester.pumpWidget(layoutHost(ExamQuestionCard(question: q, section: _section, enabled: true, onAnswer: (_) {}, number: 1)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Correct answer'), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('a revealed card names the key and shows a check and a cross', (tester) async {
    AppConfig.lang = 'en';
    final c = _cases().first;
    await tester.pumpWidget(layoutHost(ExamQuestionCard(question: c.q, section: _section, enabled: false, onAnswer: (_) {}, reveal: c.reveal)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Correct answer'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    expect(find.byIcon(Icons.close_rounded), findsWidgets);
  });
}
