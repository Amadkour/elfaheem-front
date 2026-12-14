// PROCTOR_PLAN A5: where an exam belongs (scope), the entry role and the certificate link: the settings round trip,
// the legacy lesson link, what an entry exam forces, the lists the pickers read and the engine's codes as text.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('scope round trip', () {
    for (final s in [
      const ExamScopeRef.course(),
      const ExamScopeRef.session(7),
      const ExamScopeRef.session(7, gatesNext: false),
      const ExamScopeRef(ExamScopeKind.live, sessionId: 9),
      const ExamScopeRef(ExamScopeKind.material, sessionId: 4, materialId: 12),
      const ExamScopeRef(ExamScopeKind.material, materialId: 12),
    ]) {
      test('${s.kind.name} ${s.toJson()}', () {
        expect(ExamScopeRef.fromSettings({'scope': s.toJson()}), s);
      });
    }

    test('only a lesson may lock what follows', () {
      expect(const ExamScopeRef(ExamScopeKind.live, sessionId: 9, gatesNext: true).gatesNext, isFalse);
      expect(const ExamScopeRef(ExamScopeKind.material, materialId: 1, gatesNext: true).toJson()['gates_next'], isFalse);
      expect(const ExamScopeRef.session(3).gatesNext, isTrue);
    });

    test('the ids a kind needs', () {
      expect(const ExamScopeRef.course().isValid, isTrue);
      expect(const ExamScopeRef(ExamScopeKind.session).isValid, isFalse);
      expect(const ExamScopeRef(ExamScopeKind.live).isValid, isFalse);
      expect(const ExamScopeRef(ExamScopeKind.material, sessionId: 1).isValid, isFalse);
      expect(const ExamScopeRef(ExamScopeKind.material, materialId: 1).isValid, isTrue);
    });

    test('a course scope carries no ids', () {
      expect(const ExamScopeRef.course().toJson(), {'kind': 'course', 'gates_next': false});
    });
  });

  group('legacy session_id', () {
    test('a settings with only session_id is a lesson that locks what follows', () {
      final s = ExamScopeRef.fromSettings({'session_id': 5});
      expect(s, const ExamScopeRef.session(5));
      expect(s.gatesNext, isTrue);
    });

    test('nothing at all is the whole course', () {
      expect(ExamScopeRef.fromSettings({}), const ExamScopeRef.course());
      expect(ExamScopeRef.fromSettings({'scope': 'junk'}), const ExamScopeRef.course());
    });

    test('the new scope wins over the legacy key', () {
      final s = ExamScopeRef.fromSettings({'session_id': 5, 'scope': {'kind': 'live', 'session_id': 8}});
      expect(s.kind, ExamScopeKind.live);
      expect(s.sessionId, 8);
    });

    test('QuickExam keeps its lesson link on top of the scope', () {
      final q = QuickExam(kind: QuickKind.quiz, courseId: 1, sessionId: 6);
      expect(q.scope, const ExamScopeRef.session(6));
      expect(q.sessionId, 6);
      q.sessionId = null;
      expect(q.scope, const ExamScopeRef.course());
      q.scope = const ExamScopeRef(ExamScopeKind.live, sessionId: 2);
      expect(q.sessionId, isNull);   // a live session locks nothing
      q.scope = const ExamScopeRef.session(4, gatesNext: false);
      expect(q.sessionId, isNull);
    });
  });

  group('the exam body', () {
    test('every kind is said in the settings', () {
      final q = QuickExam(kind: QuickKind.quiz, courseId: 1)..mode = QuickMode.online;
      q.scope = const ExamScopeRef(ExamScopeKind.material, sessionId: 3, materialId: 8);
      q.certificateId = 21;
      final s = q.toExamDraft().toBody()['settings'] as Map;
      expect(s['scope'], {'kind': 'material', 'session_id': 3, 'material_id': 8, 'gates_next': false});
      expect(s['role'], 'regular');
      expect(s['certificate_id'], 21);
      expect(ExamScopeRef.fromSettings(Map<String, dynamic>.from(s)), q.scope);
    });

    test('a lesson keeps the legacy session_id for old readers', () {
      final q = QuickExam(kind: QuickKind.quiz, courseId: 1, sessionId: 6)..mode = QuickMode.online;
      final b = q.toExamDraft().toBody();
      expect((b['settings'] as Map)['session_id'], 6);
      expect(((b['settings'] as Map)['scope'] as Map)['kind'], 'session');
    });

    test('a scope moved back to the whole course says so', () {
      final q = QuickExam(kind: QuickKind.quiz, courseId: 1, sessionId: 6)..mode = QuickMode.online;
      q.scope = const ExamScopeRef.course();
      final s = q.toExamDraft().toBody()['settings'] as Map;
      expect((s['scope'] as Map)['kind'], 'course');
      expect(s['session_id'], isNull);
    });
  });

  group('entry exam', () {
    test('forces the whole course, whatever was chosen', () {
      final q = QuickExam(kind: QuickKind.quiz, courseId: 1)..mode = QuickMode.online;
      q.scope = const ExamScopeRef(ExamScopeKind.live, sessionId: 2);
      q.setEntry(true);
      expect(q.isEntry, isTrue);
      expect(q.scope, const ExamScopeRef.course());
      final s = q.toExamDraft().toBody()['settings'] as Map;
      expect(s['role'], 'entry');
      expect((s['scope'] as Map)['kind'], 'course');
      q.setEntry(false);
      expect(q.role, ExamRole.regular);
    });

    test('scopeForRole', () {
      expect(scopeForRole(const ExamScopeRef.session(3), ExamRole.entry), const ExamScopeRef.course());
      expect(scopeForRole(const ExamScopeRef.session(3), ExamRole.regular), const ExamScopeRef.session(3));
    });

    test('the role is read back', () {
      expect(ExamRole.parse('entry'), ExamRole.entry);
      expect(ExamRole.parse(null), ExamRole.regular);
      expect(ExamRole.parse('x'), ExamRole.regular);
    });
  });

  group('the lists', () {
    test('sessions split lessons from live ones and keep their order', () {
      final l = ScopeSession.list({
        'items': [
          {'id': 2, 'name': 'B', 'order': 2, 'type': 'live'},
          {'id': 1, 'name': 'A', 'order': 1, 'type': 'pre-recorded'},
        ],
      });
      expect([for (final s in l) s.id], [1, 2]);
      expect([for (final s in l) s.live], [false, true]);
    });

    test('videos only', () {
      final l = ScopeVideo.list([
        {'id': 1, 'name': 'v', 'type': 'video'},
        {'id': 2, 'name': 'p', 'type': 'pdf'},
        {'id': 3, 'name': 'r', 'type': 'recorded'},
      ]);
      expect([for (final v in l) v.id], [1, 3]);
    });

    test('certificates, a bad body is empty', () {
      expect(ScopeCertificate.list([{'id': 4, 'title': 'Done'}]).single.title, 'Done');
      expect(ScopeCertificate.list(null), isEmpty);
      expect(ScopeSession.list('x'), isEmpty);
    });
  });

  group('code texts', () {
    const codes = ['bad_scope', 'scope_needs_course', 'entry_needs_course', 'entry_online_only', 'entry_exam_exists', 'certificate_needs_course'];
    test('every code has a text in both languages', () {
      for (final c in codes) {
        AppConfig.lang = 'en';
        final en = examScopeCodeText(c);
        AppConfig.lang = 'ar';
        final ar = examScopeCodeText(c);
        expect(en, isNotNull, reason: c);
        expect(ar, isNotNull, reason: c);
        expect(en, isNot(ar), reason: c);
        expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar!), isTrue, reason: c);
      }
    });

    test('another code is not ours', () {
      expect(examScopeCodeText('nope'), isNull);
    });
  });
}
