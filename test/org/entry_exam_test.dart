import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList.clear();
  });

  EntryExam exam(String state, {int? max = 3, int used = 0}) => EntryExam.tryParse({
        'exam_id': 7,
        'title': 'Placement',
        'passing_percent': 60,
        'max_attempts': max,
        'state': state,
        'attempts_used': used,
      })!;

  test('parse the entry_exam block', () {
    final e = exam('failed', used: 1);
    expect(e.examId, 7);
    expect(e.state, EntryState.failed);
    expect(e.attemptsLeft, 2);
    expect(EntryExam.tryParse(null), isNull);
    expect(EntryExam.tryParse({'title': 'x'}), isNull);
    expect(exam('not_taken', max: null).attemptsLeft, isNull);
    expect(exam('nonsense').state, EntryState.notTaken);
  });

  test('every state decides one action', () {
    expect(exam('not_taken').action, EntryAction.take);
    expect(exam('pending', used: 1).action, EntryAction.wait);
    expect(exam('failed', used: 1).action, EntryAction.retry);
    expect(exam('failed', used: 3).action, EntryAction.blocked);
    expect(exam('passed', used: 1).action, EntryAction.enroll);
    expect(entryCta(EntryState.notTaken, canStart: false), EntryAction.blocked);
  });

  test('texts in English and Arabic', () {
    expect(entryCtaLabel(EntryAction.take), 'Take the entry exam');
    expect(entryCtaLabel(EntryAction.wait), 'Your result is being reviewed');
    expect(entryCtaLabel(EntryAction.retry), 'Try again');
    expect(entryCtaLabel(EntryAction.blocked), 'Not qualified — ask the teacher');
    expect(entryCtaLabel(EntryAction.enroll), contains('enroll now'));
    expect(entryFacts(exam('failed', used: 1)), contains('Attempts left: 2'));
    AppConfig.lang = 'ar';
    expect(entryCtaLabel(EntryAction.take), 'ابدأ اختبار القبول');
    expect(entryCtaLabel(EntryAction.blocked), contains('اسأل المعلم'));
    expect(entryStateText(exam('pending')), contains('المراجعة'));
    expect(entryStateText(exam('failed', used: 3)), contains('استنفدت'));
  });

  test('the gate blocks Enroll until passed, and obeys enrolled and the kill switch', () {
    expect(entryGate(exam('not_taken'), enrolled: false), isNotNull);
    expect(entryGate(exam('passed'), enrolled: false), isNull);
    expect(entryGate(exam('failed'), enrolled: true), isNull);
    expect(entryGate(null, enrolled: false), isNull);
    AppConfig.disableList.add('course.entry_exam');
    expect(entryGate(exam('not_taken'), enrolled: false), isNull);
  });

  test('entry_exam_required body', () {
    final e = ApiException(statusCode: 403, message: 'x', code: 'entry_exam_required', body: {'detail': {'code': 'entry_exam_required', 'exam_id': 9, 'state': 'pending'}});
    final r = EntryRequired.from(e)!;
    expect(r.examId, 9);
    expect(r.state, EntryState.pending);
    expect(EntryRequired.from(ApiException(statusCode: 403, message: 'x', code: 'other', body: {'detail': {'code': 'other'}})), isNull);
  });

  test('result extras: certificate card and qualified card only on a visible pass', () {
    final base = {'visible': true, 'passed': true, 'certificate': {'id': 4, 'title': 'Algebra'}, 'role': 'entry', 'course_id': 12};
    expect(ResultExtras.showCertificate(base), isTrue);
    expect(ResultExtras.showQualified(base), isTrue);
    expect(ResultExtras.of(base).courseId, 12);
    expect(ResultExtras.of(base).certificateTitle, 'Algebra');
    expect(ResultExtras.showCertificate({...base, 'visible': false}), isFalse);
    expect(ResultExtras.showCertificate({...base, 'passed': false}), isFalse);
    expect(ResultExtras.showCertificate({...base, 'needs_review': true}), isFalse);
    expect(ResultExtras.showCertificate({'visible': true, 'passed': true}), isFalse);
    expect(ResultExtras.showQualified({'visible': true, 'passed': true}), isFalse);
    expect(ResultExtras.showCertificate({'visible': true, 'passed': true, 'certificate_id': 3}), isTrue);
  });
}
