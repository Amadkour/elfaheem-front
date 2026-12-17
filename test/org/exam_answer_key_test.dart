// The exam preview, the model answer and sending it (D-2780 – D-2789): payload parsing in the shapes the engine sends,
// the display fallback (never a raw option id, never a key's keywords), the send body and the code texts.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

const _b = '/api/v1/exam';

Map<String, dynamic> _preview() => {
      'exam': {
        'id': 7, 'title': 'Midterm', 'description': '', 'duration_minutes': 45, 'total_points': 5, 'question_count': 3,
        'delivery': 'online', 'shuffle_questions': true, 'shuffle_options': false, 'pooled': false, 'has_paper_file': false,
      },
      'seed': 7,
      'form': null,
      'forms': ['A', 'B'],
      'paper': {
        'sections': [
          {
            'section_id': 1, 'title': 'Part 1', 'mode': 'online', 'navigation': 'free',
            'questions': [
              {
                'question_id': 11, 'type': 'mcq_single', 'points': 2,
                'body': {'prompt': 'Pick', 'options': [{'id': 'o1', 'text': 'A'}, {'id': 'o2', 'text': 'B'}]},
                'key': {'correct': 'o2'}, 'key_display': 'B', 'model_answer': null, 'rubric': [], 'explanation': 'Because', 'teacher_notes': '',
              },
              {
                'question_id': 12, 'type': 'essay', 'points': 3, 'body': {'prompt': 'Explain'},
                'key': {'model': 'Model text', 'rubric': [{'criterion': 'Clarity', 'points': 3}]},
                'key_display': 'Model text', 'model_answer': 'Model text', 'rubric': [{'criterion': 'Clarity', 'points': 3}],
                'teacher_notes': 'Mark by hand',
              },
            ],
          },
        ],
      },
    };

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() => AppConfig.lang = 'en');

  group('preview payload', () {
    test('the paper is the sitting Paper and the key sits beside it by question id', () {
      final p = PreviewPaper.fromJson(_preview());
      expect(p.exam.title, 'Midterm');
      expect(p.exam.durationMinutes, 45);
      expect(p.exam.canReshuffle, isTrue);
      expect(p.forms, ['A', 'B']);
      expect(p.form, isNull);
      expect(p.paper.all.length, 2);
      expect(p.paper.all.first.options.length, 2);
      final mcq = p.questionOf(11)!;
      expect(mcq.correctIds, {'o2'});
      expect(mcq.explanation, 'Because');
      expect(mcq.teacherNotes, isNull);
      final essay = p.questionOf(12)!;
      expect(essay.isOpen, isTrue);
      expect(essay.correctIds, isEmpty);
      expect(essay.rubric.single.criterion, 'Clarity');
      expect(essay.rubric.single.points, 3);
      expect(p.openCount, 1);
      expect(p.pointsTotal, 5);
    });

    test('QuestionReveal.fromPreview carries the correct ids, model, rubric and display', () {
      final p = PreviewPaper.fromJson(_preview());
      final r = QuestionReveal.fromPreview(p.questionOf(11)!);
      expect(r.correctIds, {'o2'});
      expect(r.display, 'B');
      final e = QuestionReveal.fromPreview(p.questionOf(12)!);
      expect(e.hasModel, isTrue);
      expect(e.rubric.length, 1);
    });

    test('optionIdsOf reads the public key shapes and ignores non-id keys', () {
      expect(optionIdsOf({'correct': ['o1', 'o3']}), {'o1', 'o3'});
      expect(optionIdsOf({'correct': true}), isEmpty);
      expect(optionIdsOf({'correct': 'o1', 'accept_any': ['o2']}), {'o1', 'o2'});
      expect(optionIdsOf({'option': 'o2'}), {'o2'});
      expect(optionIdsOf({'blanks': [['x']]}), isEmpty);
      expect(optionIdsOf(null), isEmpty);
    });
  });

  group('ResultAnswer display', () {
    test('old payload: the key map is read by its public field, never joined (no keywords)', () {
      final a = ResultAnswer.fromJson({
        'question_id': 1, 'position': 1, 'type': 'essay', 'prompt': 'q', 'your_answer': {'text': 'mine'},
        'correct_answer': {'model': 'The model', 'keywords': ['k1', 'k2'], 'similarity': 0.8},
      });
      expect(a.correctText, 'The model');
      expect(a.yourAnswerText, 'mine');
      expect(a.rubric, isEmpty);
      expect(a.body, isNull);
    });

    test('new payload: the server display wins over raw ids', () {
      final a = ResultAnswer.fromJson({
        'question_id': 1, 'position': 2, 'type': 'mcq_single', 'prompt': 'Pick', 'your_answer': {'option': 'o2'},
        'your_answer_display': 'B', 'correct_answer': {'correct': 'o1'}, 'correct_display': 'A',
        'body': {'prompt': 'Pick', 'options': [{'id': 'o1', 'text': 'A'}]}, 'model_answer': '', 'comment': ' well done ',
        'rubric': [{'criterion': 'C', 'points': 1}], 'criteria': [{'criterion': 'C', 'score': 1}], 'score': 0, 'max': 2,
      });
      expect(a.yourAnswerText, 'B');
      expect(a.correctText, 'A');
      expect(a.body!['options'], isA<List>());
      expect(a.modelAnswer, isNull);
      expect(a.comment, 'well done');
      expect(a.criteria.length, 1);
      final r = QuestionReveal.fromAnswer(a, verdict: 'wrong');
      expect(r.correctIds, {'o1'});
      expect(r.studentPickIds, {'o2'});
      expect(r.verdict, 'wrong');
    });

    test('keyValueText per public key shape', () {
      expect(keyValueText({'correct': true}), 'True');
      expect(keyValueText({'blanks': [['paris', 'Paris'], 'rome']}), 'paris · rome');
      expect(keyValueText({'pairs': {'a': '1'}}), 'a ↔ 1');
      expect(keyValueText({'order': ['x', 'y']}), 'x · y');
      expect(keyValueText({'value': 3.5, 'tolerance': 0.1, 'unit': 'm'}), '3.5 m');
      expect(keyValueText({'keywords': ['k']}), '—');
      expect(keyValueText('o1'), 'o1');
    });
  });

  group('release state and outcome', () {
    test('status text from settings and from flags', () {
      expect(const KeyReleaseState().statusText, 'Not sent');
      expect(KeyReleaseState.fromSettings({'all': true, 'at': '2026-12-17T10:00:00', 'explain': true}).statusText, 'Sent to everyone');
      expect(KeyReleaseState.fromSettings(null, sentCount: 12, total: 30).statusText, 'Sent to 12 of 30');
      final f = KeyReleaseState.fromFlags({'key_sent': '2026-12-17T10:00:00', 'key_explain': '1', 'key_by': 'u1'});
      expect(f.any, isTrue);
      expect(f.explain, isTrue);
      expect(KeyReleaseState.fromFlags({}).any, isFalse);
    });

    test('send outcome parses counts, skipped and a failed mail', () {
      final o = KeySendOutcome.fromJson({
        'sent': 4, 'waiting': 2, 'already': 0, 'skipped': [{'attempt_id': 9, 'reason': 'no_answers'}], 'notified': 4,
        'mail': {'configured': true, 'delivered': false, 'guests': 1},
      });
      expect(o.sent, 4);
      expect(o.skipped.single.attemptId, 9);
      expect(o.mailFailed, isTrue);
      expect(o.text, contains('sent to 4'));
      expect(o.text, contains('2 wait'));
      expect(KeySendOutcome.skipReasonText('no_answers'), 'An imported mark with no answers');
      expect(KeySendOutcome.fromJson({'sent': 1, 'mail': {'configured': false, 'delivered': false}}).mailFailed, isFalse);
    });

    test('exam_not_over and key_released details', () {
      final r = EngineResult.fail(409, 'exam_not_over', 'm', {'ends_at': '2026-12-17T10:00:00', 'open_attempts': 2});
      final n = ExamNotOver.from(r)!;
      expect(n.openAttempts, 2);
      expect(n.endsAt!.isUtc, isTrue);
      expect(n.stillAnswering, '2 students are still answering');
      expect(ExamNotOver.from(EngineResult.fail(409, 'other', 'm')), isNull);
      expect(keyReleasedCount(EngineResult.fail(409, 'key_released', 'm', {'count': 3})), 3);
      expect(keyReleasedCount(EngineResult.ok({})), isNull);
    });

    test('code texts: ours, then general, then the message', () {
      for (final c in ['exam_not_over', 'attempt_open', 'attempt_void', 'key_released', 'no_answers', 'result_link_invalid', 'result_link_expired', 'guest_scope']) {
        expect(keyCodeText(EngineResult.fail(409, c, 'raw')), isNot(c), reason: c);
      }
      expect(keyCodeText(EngineResult.fail(403, 'feature_disabled', 'raw')), contains('switched off'));
      expect(keyCodeText(EngineResult.fail(400, 'weird', 'server words')), 'server words');
      expect(keyCodeText(EngineResult.fail(400, null, 'server words')), 'server words');
    });
  });

  group('api bodies', () {
    test('preview, send, withdraw, key-view and guest result hit the contract paths', () async {
      final fake = FakeApi({
        'GET $_b/exams/7/preview': (_) => _preview(),
        'POST $_b/exams/7/answer-key/send': (_) => {'sent': 1},
        'POST $_b/exams/7/answer-key/withdraw': (_) => {'withdrawn': 1},
        'GET $_b/attempts/5/key-view': (_) => {'answers': [{'question_id': 1, 'position': 1, 'type': 'essay', 'prompt': 'q'}]},
        'POST $_b/public/invites/result': (_) => {'attempt_id': 5, 'exam': {'title': 'x'}, 'result': {}},
      }, latency: const Duration(milliseconds: 1))
        ..install();
      addTearDown(fake.uninstall);
      final api = ExamAnswerKeyApi();

      expect((await api.preview(7, form: 'B', seed: 3, all: true)).ok, isTrue);
      expect(fake.calls.first.query, {'form': 'B', 'seed': '3', 'all': '1'});
      expect((await api.preview(7)).ok, isTrue);
      expect(fake.calls[1].query, isEmpty);

      expect((await api.send(7, all: true, gradedOnly: true, explain: false)).map['sent'], 1);
      expect((await api.withdraw(7, attemptIds: [5])).ok, isTrue);
      final kv = await api.keyView(5);
      expect(keyViewAnswers(kv.map).single.prompt, 'q');
      expect((await api.guestResult('tok')).map['attempt_id'], 5);
    });

    test('send body only carries what was asked', () {
      expect(ExamAnswerKeyApi.sendBody(attemptIds: [1, 2]), {'attempt_ids': [1, 2], 'explain': true});
      expect(ExamAnswerKeyApi.sendBody(all: true, gradedOnly: true, explain: false, notifyAgain: true),
          {'all': true, 'graded_only': true, 'explain': false, 'notify_again': true});
    });
  });
}
