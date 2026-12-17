// The teacher's exam preview page (ExamPreviewBody) never overflows at 320 x 640 / 1400 x 900, ar / en, text x 1.3,
// in both modes, with every question type, long text, versions, one-way and paper sections, an image and notes.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _long = 'Photosynthesis converts light energy into chemical energy stored in glucose, releasing oxygen as a by-product. ';

Map<String, dynamic> _q(int id, String type, Map<String, dynamic> body, Map<String, dynamic> key, {Object? display, Object? model, List<Map<String, dynamic>> rubric = const []}) => {
      'question_id': id, 'type': type, 'points': 2.5,
      'body': {'prompt': '$_long$_long', ...body},
      'key': key, 'key_display': display, 'model_answer': model, 'rubric': rubric,
      'explanation': id == 1 ? _long : null, 'teacher_notes': id == 2 ? _long : '',
    };

PreviewPaper _paper({bool image = false}) => PreviewPaper.fromJson({
      'exam': {
        'id': 7, 'title': 'Midterm $_long', 'duration_minutes': 45, 'total_points': 25, 'question_count': 10, 'delivery': 'paper',
        'shuffle_questions': true, 'shuffle_options': true, 'pooled': false, 'has_paper_file': true,
      },
      'seed': 7,
      'forms': ['A', 'B'],
      'paper': {
        'sections': [
          {
            'section_id': 1, 'title': 'Part one: $_long', 'instructions': _long, 'mode': 'online', 'navigation': 'one_way',
            'questions': [
              _q(1, 'mcq_single', {'options': [for (final i in ['o1', 'o2', 'o3']) {'id': i, 'text': 'Choice $i $_long'}], if (image) 'media': [{'id': 'm1', 'alt': 'A leaf'}]}, {'correct': 'o2'}, display: 'ب'),
              _q(2, 'mcq_multi', {'options': [for (final i in ['o1', 'o2', 'o3']) {'id': i, 'text': 'Choice $i'}]}, {'correct': ['o1', 'o3']}, display: 'أ، ج'),
              _q(3, 'true_false', {}, {'correct': true}, display: 'صح'),
              _q(4, 'fill_blank', {'prompt': 'The ___ is the ___.', 'blanks_count': 2}, {'blanks': [['mitochondrion', 'mitochondria'], 'cell']}),
              _q(5, 'matching', {'left': ['a', 'b'], 'right': ['1', '2']}, {'pairs': [[0, 1], [1, 0]]}),
              _q(6, 'ordering', {'items': ['one', 'two', 'three']}, {'order': [2, 0, 1]}),
              _q(7, 'numeric', {'units': ['m']}, {'value': 9.8, 'tolerance': 0.1, 'unit': 'm'}),
            ],
          },
          {
            'section_id': 2, 'title': '', 'mode': 'paper', 'navigation': 'free',
            'questions': [
              _q(8, 'short_answer', {}, {}, display: _long, model: _long, rubric: [{'criterion': _long, 'points': 1.5}]),
              _q(9, 'essay', {}, {}, model: _long * 3, rubric: [{'criterion': 'Clarity', 'points': 3}]),
              _q(10, 'file_upload', {}, {}, model: _long),
            ],
          },
        ],
      },
    });
Widget _body(PreviewPaper p, {required bool key, Future<Uint8List> Function(int, String)? load, int index = 0}) => ExamPreviewBody(
      paper: p,
      keyMode: key,
      onKeyMode: (_) {},
      form: 'A',
      onForm: (_) {},
      onReshuffle: () {},
      onPrintKey: () {},
      onPaperPreview: () {},
      loadImage: load,
      initialIndex: index,
    );

Future<void> _tools(WidgetTester t) async => t.tap(find.byKey(const ValueKey('exam.preview.tools')));

void main() {
  setUp(() => AppConfig.lang = 'en');

  testWidgets('as the student sees it, every type, one question at a time', (tester) async {
    for (var i = 0; i < 10; i++) {
      await expectNoLayoutErrors(tester, () => _body(_paper(), key: false, index: i));
    }
  });

  testWidgets('the model answer, every type, with notes', (tester) async {
    for (var i = 0; i < 10; i++) {
      await expectNoLayoutErrors(tester, () => _body(_paper(), key: true, index: i));
    }
  });

  testWidgets('the details panel open, both modes', (tester) async {
    for (final k in [false, true]) {
      await expectNoLayoutErrors(tester, () => _body(_paper(), key: k), act: _tools);
    }
  });

  testWidgets('an image through the loader, both modes', (tester) async {
    final png = Uint8List.fromList(const [
      137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65,
      84, 120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130
    ]);
    for (final k in [false, true]) {
      await expectNoLayoutErrors(tester, () => _body(_paper(image: true), key: k, load: (q, m) async => png));
    }
  });

  testWidgets('an empty paper', (tester) async {
    final p = PreviewPaper.fromJson({'exam': {'id': 1, 'title': 'Empty'}, 'seed': 1, 'paper': {'sections': []}});
    await expectNoLayoutErrors(tester, () => _body(p, key: true));
  });
}
