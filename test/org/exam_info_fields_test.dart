// Information fields (back D-2730): the model, the student's checks, the start body, the result columns and exports,
// the live-settings body, and «إعادة فتح الاختبار» in the Exam Hub's ⋯ menu.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/exam_quick.dart' show ResultRow;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show examResultsExport;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_test/flutter_test.dart';

const _raw = [
  {'key': 'email', 'label': 'Academic e-mail', 'kind': 'email', 'required': true},
  {'key': 'f2', 'label': 'Student number', 'kind': 'number', 'required': false},
  {'key': 'x', 'label': '   '},
];

AllExam _e(String status, {bool manage = true}) => AllExam({
      'id': 3,
      'title': 'Exam',
      'status': status,
      'course_id': 10,
      'question_count': 4,
      'can_manage': manage,
      'attempts': {'total': 3},
      'grading': {'ended': true, 'state': 'waiting', 'has_degrees': false},
    });

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('fields read from the engine; blank labels dropped; round trip', () {
    final f = examInfoFieldsOf(_raw);
    expect(f.length, 2);
    expect(f[0].kind, InfoKind.email);
    expect(f[0].required, isTrue);
    expect(f[1].kind, InfoKind.number);
    expect(examInfoFieldsOf(examInfoFieldsJson(f)), f);
    expect(examInfoFieldsOf(null), isEmpty);
    expect(examInfoFieldsJson([const ExamInfoField(label: ''), const ExamInfoField(label: 'Section')]),
        [{'label': 'Section', 'kind': 'text', 'required': false}]);
  });

  test('the teacher list: at most five, every field named', () {
    expect(infoFieldsProblem(examInfoFieldsOf(_raw)), isNull);
    expect(infoFieldsProblem([const ExamInfoField(label: ' ')]), isNotNull);
    expect(infoFieldsProblem([for (var i = 0; i < 6; i++) ExamInfoField(label: 'f$i')]), isNotNull);
  });

  test('the student values: required only when strict, e-mail and digits checked', () {
    final f = examInfoFieldsOf(_raw);
    expect(infoValueProblem(f[0], ''), isNull);
    expect(infoValueProblem(f[0], '', strict: true), isNotNull);
    expect(infoValueProblem(f[0], 'nope'), isNotNull);
    expect(infoValueProblem(f[0], 'a@uni.edu'), isNull);
    expect(infoValueProblem(f[1], '12x'), isNotNull);
    expect(infoValueProblem(f[1], '2024-017'), isNull);
    expect(infoValuesReady(f, {}), isFalse);
    expect(infoValuesReady(f, {'email': 'a@uni.edu'}), isTrue);
    expect(infoValuesReady(f, {'email': 'a@uni.edu', 'f2': 'abc'}), isFalse);
    final n = infoRequiredCount(f, {'email': 'a@uni.edu'});
    expect((n.done, n.total), (1, 1));
  });

  test('the start body carries only filled values, nothing when empty', () {
    final f = examInfoFieldsOf(_raw);
    expect(infoStartBody(f, {'email': ' a@uni.edu ', 'f2': ''}), {'info': {'email': 'a@uni.edu'}});
    expect(infoStartBody(f, {}), isEmpty);
  });

  test('a refusal carries the fields; codes in words', () {
    expect(infoFieldsOfRefusal({'code': 'info_required', 'fields': _raw}).length, 2);
    expect(isInfoRefusal('info_required'), isTrue);
    expect(isInfoRefusal('info_invalid'), isTrue);
    expect(isInfoRefusal('consent_required'), isFalse);
    for (final c in ['info_required', 'info_invalid', 'bad_info_fields']) {
      expect(infoFieldsCodeText(c), isNotEmpty);
    }
  });

  test('result columns: the exam order, then keys only old attempts hold; summary line', () {
    final f = examInfoFieldsOf(_raw);
    final cols = infoColumnsOf(f, [
      {'email': 'a@uni.edu'},
      {'old': 'x'},
    ]);
    expect(cols.map((c) => c.key).toList(), ['email', 'f2', 'old']);
    expect(infoSummary(cols, {'email': 'a@uni.edu', 'old': 'x'}), 'Academic e-mail: a@uni.edu · old: x');
    expect(infoValuesOf({'email': ' a@uni.edu ', 'f2': '', 'n': null}), {'email': 'a@uni.edu'});
  });

  test('attempt rows carry info; both exports get a column per field', () {
    final rows = ResultRow.fromAttempts({
      'items': [
        {'id': 1, 'student_id': 5, 'state': 'graded', 'score': 3, 'max_score': 4, 'percentage': 75, 'info': {'email': 'a@uni.edu'}},
      ],
    }, {5: 'Mona'});
    expect(rows.single.info, {'email': 'a@uni.edu'});
    final cols = infoColumnsOf(examInfoFieldsOf(_raw), [rows.single.info]);
    final x = examResultsExport(title: 'T', rows: rows, infoColumns: cols);
    expect(x.columns.map((c) => c.id), containsAll(['info.email', 'info.f2']));
    expect(x.rows.single['info.email'], 'a@uni.edu');

    final board = ResultsBoard.fromSources(
      exam: {'id': 9, 'title': 'T', 'status': 'closed', 'settings': {'info_fields': _raw}, 'sections': []},
      attempts: {
        'items': [
          {'id': 1, 'student_id': 5, 'state': 'graded', 'score': 3, 'max_score': 4, 'percentage': 75, 'info': {'email': 'a@uni.edu'}},
        ],
      },
      names: {5: 'Mona'},
    );
    expect(board.infoColumns.map((c) => c.key).toList(), ['email', 'f2']);
    expect(board.stats.entries.single.info, {'email': 'a@uni.edu'});
    final hx = examHubResultsExport(board);
    expect(hx.columns.map((c) => c.id), contains('info.email'));
    expect(hx.rows.single['info.email'], 'a@uni.edu');
  });

  test('live settings: the list is read, sent only when changed and editable, checked before saving', () {
    final s = LiveSettings.fromJson({
      'exam_id': 7,
      'status': 'published',
      'version': 4,
      'editable': ['info_fields', 'duration_minutes'],
      'info_fields': _raw,
    });
    expect(s.infoFields.length, 2);
    final d = LiveSettingsDraft.from(s);
    expect(liveSettingsBody(s, d), isEmpty);
    d.infoFields = [...d.infoFields, const ExamInfoField(label: 'Section', required: true)];
    final body = liveSettingsBody(s, d);
    expect((body['info_fields'] as List).length, 3);
    expect(body['expected_version'], 4);
    d.infoFields = [...d.infoFields, const ExamInfoField(label: '')];
    expect(liveSettingsProblem(s, d), isNotNull);
    final closed = LiveSettings.fromJson({'exam_id': 7, 'status': 'closed', 'editable': ['results_view'], 'info_fields': _raw});
    final d2 = LiveSettingsDraft.from(closed)..infoFields = [];
    expect(liveSettingsBody(closed, d2), isEmpty);
    expect(liveSettingsCodeText('bad_info_fields'), isNotEmpty);
  });

  test('Reopen sits in the ⋯ menu of a closed exam the person manages, only there', () {
    expect(hubMenuActions(_e('closed')), contains(HubAction.reopen));
    expect(hubMenuActions(_e('published')), isNot(contains(HubAction.reopen)));
    expect(hubMenuActions(_e('draft')), isNot(contains(HubAction.reopen)));
    expect(hubMenuActions(_e('closed', manage: false)), isNot(contains(HubAction.reopen)));
    expect(hubActionLabel(HubAction.reopen), 'Reopen the exam');
  });
}
