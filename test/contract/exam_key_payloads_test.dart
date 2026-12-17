// The exam preview and the model answer (D-2780 – D-2787) parsed from the engine's REAL replies
// (test/fixtures/payloads/exam_key/, recorded by ../back/tests/exam_engine/e2e_exam_preview.py and
// e2e_exam_answer_key.py with EXAMKEY_DUMP=<this folder>).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_education_app/features/exams/guest/exam_guest_result_page.dart' show GuestResult;
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fx(String name) =>
    Map<String, dynamic>.from(jsonDecode(File('test/fixtures/payloads/exam_key/$name.json').readAsStringSync()) as Map);

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('preview: every question has its key beside the sitting paper', () {
    final p = PreviewPaper.fromJson(_fx('preview'));
    expect(p.exam.durationMinutes, 45);
    expect(p.exam.questionCount, 10);
    expect(p.exam.totalPoints, 20);
    expect(p.exam.canReshuffle, isTrue);
    expect(p.forms, isEmpty);
    expect(p.questions.length, 10);
    expect(p.pointsTotal, 20);
    expect(p.openCount, 3);
    final mcq = p.questions.values.firstWhere((q) => q.type == 'mcq_single');
    expect(mcq.correctIds, {'b'});
    expect(mcq.keyDisplay, isNotEmpty);
    expect(mcq.explanation, 'why');
    expect(mcq.teacherNotes, 'note');
    final multi = p.questions.values.firstWhere((q) => q.type == 'mcq_multi');
    expect(multi.correctIds, {'a', 'c'});
    final essay = p.questions.values.firstWhere((q) => q.type == 'essay');
    expect(essay.isOpen, isTrue);
    expect(essay.rubric.single.points, 3);
    final r = QuestionReveal.fromPreview(essay);
    expect(r.hasModel, isTrue);
  });

  test('result with the key: displays, scores and the reveal per answer', () {
    final j = _fx('result_with_key');
    expect(j['visible'], isTrue);
    expect(j['key_sent_at'], isNotNull);
    final answers = keyViewAnswers(j);
    expect(answers.length, 8);
    final mc = answers.firstWhere((a) => a.type == 'mcq_single');
    expect(mc.correctDisplay, 'B) 4');
    expect(mc.score, 2);
    expect(mc.max, 2);
    final rv = QuestionReveal.fromAnswer(mc, verdict: 'correct');
    expect(rv.correctIds, {'b'});
    expect(rv.studentPickIds, {'b'});
    final es = answers.firstWhere((a) => a.type == 'essay');
    expect(es.modelAnswer, isNotEmpty);
    expect(es.rubric.length, 2);
    expect(es.comment, 'well explained');
  });

  test('key-view is the student payload', () {
    final kv = _fx('key_view');
    expect(kv['key_sent_at'], isNotNull);
    expect(keyViewAnswers(kv).length, 8);
  });

  test('send and withdraw outcomes, exam_not_over', () {
    final w = KeySendOutcome.fromJson(_fx('send_waiting'));
    expect(w.sent, 0);
    expect(w.waiting, 1);
    expect(w.mailFailed, isFalse);
    final all = KeySendOutcome.fromJson(_fx('send_all_graded_only'));
    expect(all.sent, 1);
    expect(all.notified, 1);
    expect(_fx('withdraw')['withdrawn'], 1);
    final d = Map<String, dynamic>.from(_fx('send_exam_not_over')['detail'] as Map);
    final n = ExamNotOver.from(EngineResult.fail(409, '${d['code']}', '${d['message']}', d))!;
    expect(n.openAttempts, 1);
    expect(n.endsAt, isNotNull);
  });

  test('guest result page payload', () {
    final g = GuestResult.fromJson(_fx('guest_result'));
    expect(g.title, 'Guest exam');
    expect(g.attemptId, g.result['attempt_id']);
    final a = ResultAnswer.fromJson(Map<String, dynamic>.from((g.result['answers'] as List).first as Map));
    expect(a.correctDisplay, 'True');
  });
}
