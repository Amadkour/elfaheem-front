// «إعدادات الاختبار» (D-2480): the model, the PUT body (only what changed and may change), the sentences, the codes,
// the hub's entry.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_test/flutter_test.dart';

const _all = ['ends_at', 'duration_minutes', 'max_attempts', 'results_policy', 'results_view', 'show_explanations', 'shuffle_questions',
  'shuffle_options', 'passcode', 'extra_minutes'];

Map<String, dynamic> _json({String status = 'published', int sitting = 2, List<String> editable = _all, bool code = false}) => {
      'exam_id': 7,
      'status': status,
      'version': 4,
      'starts_at': '2026-12-17T08:00:00',
      'ends_at': '2026-12-17T10:00:00',
      'duration_minutes': 30,
      'max_attempts': 1,
      'has_passcode': code,
      'results_policy': 'when_published',
      'results_view': 'score',
      'show_explanations': false,
      'results_published_at': null,
      'shuffle_questions': false,
      'shuffle_options': false,
      'has_online_sections': true,
      'sitting': sitting,
      'started': true,
      'editable': editable,
    };

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('fromJson reads the engine reply', () {
    final s = LiveSettings.fromJson(_json(code: true));
    expect(s.examId, 7);
    expect(s.durationMinutes, 30);
    expect(s.hasPasscode, isTrue);
    expect(s.sitting, 2);
    expect(s.can('ends_at'), isTrue);
    expect(s.can('starts_at'), isFalse);
    expect(s.endsAt!.isUtc, isTrue);
  });

  test('body: nothing changed → empty; a change → only that field + expected_version', () {
    final s = LiveSettings.fromJson(_json());
    final d = LiveSettingsDraft.from(s);
    expect(liveSettingsBody(s, d), isEmpty);
    d.durationMinutes = 45;
    d.extraMinutes = 10;
    expect(liveSettingsBody(s, d), {'duration_minutes': 45, 'extra_minutes': 10, 'expected_version': 4});
  });

  test('body: a field the exam no longer allows is never sent (the start once begun)', () {
    final s = LiveSettings.fromJson(_json());
    final d = LiveSettingsDraft.from(s)..startsAt = DateTime.utc(2026, 12, 18, 8);
    expect(liveSettingsBody(s, d), isEmpty);
  });

  test('body: the access code is set, removed, or left alone', () {
    final s = LiveSettings.fromJson(_json(code: true));
    final d = LiveSettingsDraft.from(s)
      ..code = CodeChange.set
      ..newCode = ' 4242 ';
    expect(liveSettingsBody(s, d)['passcode'], '4242');
    d.code = CodeChange.remove;
    expect(liveSettingsBody(s, d)['passcode'], '');
    d.code = CodeChange.keep;
    expect(liveSettingsBody(s, d).containsKey('passcode'), isFalse);
  });

  test('problems: a short code, an end before the start, a published exam with no time', () {
    final s = LiveSettings.fromJson(_json());
    final d = LiveSettingsDraft.from(s)
      ..code = CodeChange.set
      ..newCode = '1';
    expect(liveSettingsProblem(s, d), contains('3 to 32'));
    d.code = CodeChange.keep;
    d.endsAt = DateTime.utc(2026, 12, 17, 7);
    expect(liveSettingsProblem(s, d), contains('after the start'));
    d
      ..endsAt = null
      ..durationMinutes = null;
    expect(liveSettingsProblem(s, d), contains('duration or an end time'));
  });

  test('apply lines: students sitting now are told they are never cut short / get the time at once', () {
    final s = LiveSettings.fromJson(_json());
    final shorter = LiveSettingsDraft.from(s)..durationMinutes = 10;
    expect(liveApplyLines(s, shorter, liveSettingsBody(s, shorter)).join(' '), contains('never cut short'));
    final longer = LiveSettingsDraft.from(s)..extraMinutes = 15;
    expect(liveApplyLines(s, longer, liveSettingsBody(s, longer)).join(' '), contains('at once'));
    final code = LiveSettingsDraft.from(s)
      ..code = CodeChange.set
      ..newCode = 'abcd';
    expect(liveApplyLines(s, code, liveSettingsBody(s, code)).join(' '), contains('does not stop anyone'));
    expect(liveApplyLines(s, LiveSettingsDraft.from(s), const {}), isEmpty);
  });

  test('codes in words, both languages', () {
    expect(liveSettingsCodeText('exam_started'), contains('start'));
    AppConfig.lang = 'ar';
    expect(liveSettingsCodeText('exam_closed'), contains('مغلق'));
    expect(liveSettingsCodeText('something_else'), isNull);
    expect(liveSettingsCodeText(null), isNull);
  });

  test('the sitting matches its own event only', () {
    expect(isExamSettingsEventFor({'kind': 'exam_settings', 'id': '12'}, 12), isTrue);
    expect(isExamSettingsEventFor({'kind': 'exam_settings', 'id': '13'}, 12), isFalse);
    expect(isExamSettingsEventFor({'kind': 'grading', 'id': '12'}, 12), isFalse);
  });

  test('hub: «إعدادات الاختبار» for every managed exam but the archive', () {
    AllExam e(String status, {bool manage = true}) =>
        AllExam({'id': 1, 'title': 'T', 'status': status, 'can_manage': manage, 'question_count': 1});
    expect(hubCanSettings(e('draft')), isTrue);
    expect(hubCanSettings(e('published')), isTrue);
    expect(hubCanSettings(e('closed')), isTrue);
    expect(hubCanSettings(e('archived')), isFalse);
    expect(hubActionLabel(HubAction.settings), 'Exam settings');
    expect(hubStepOfAction(HubAction.settings), HubStep.send);
  });
}
