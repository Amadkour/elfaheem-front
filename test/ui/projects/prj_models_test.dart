// Course projects models (lib/features/courses/projects/prj_models.dart, prj_texts.dart): the parsers' edge cases on
// small hand-written payloads. A locked payload carries no project fields (the server sends none, the model has none).
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_texts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('locked payloads', () {
    final locked = {
      'id': 5,
      'position': 1,
      'locked': true,
      'requirements': [
        {
          'kind': 'exam_passed',
          'ref_id': 812,
          'done': false,
          'label_ar': 'اجتز اختبار «الوحدة الأولى»',
          'label_en': 'Pass the exam “Unit 1”',
          'target': {'type': 'exam', 'exam_id': 812},
        },
        {'kind': 'opens_at', 'ref_id': null, 'done': false, 'label_ar': 'يفتح غدًا', 'label_en': 'Opens tomorrow', 'at': '2026-12-20T18:00:00Z', 'target': null},
      ],
      'unlocked_count': 1,
      'total_count': 2,
    };

    test('a locked card has only requirements and counts', () {
      final c = PrjCard.fromJson(locked);
      expect(c, isA<PrjLockedCard>());
      c as PrjLockedCard;
      expect(c.locked, isTrue);
      expect((c.unlockedCount, c.totalCount), (1, 2));
      expect(c.requirements.first.target?.examId, 812);
      expect(c.requirements.first.label(false), 'Pass the exam “Unit 1”');
      expect(c.opensAt, DateTime.utc(2026, 12, 20, 18));
    });

    test('a locked /me answer is a PrjMeLocked: no project, team, files or grade exist on it', () {
      final me = PrjMe.fromJson({'locked': true, ...locked});
      expect(me, isA<PrjMeLocked>());
      expect(me is PrjMeUnlocked, isFalse);
      expect((me as PrjMeLocked).card.requirements, hasLength(2));
    });

    test('a locked payload that smuggles project fields still yields none of them', () {
      // the server never sends these; even if one leaked, the locked card model has nowhere to keep them
      final c = PrjCard.fromJson({...locked, 'title': 'SECRET', 'brief': 'SECRET', 'due_at': '2026-12-24T17:00:00Z'});
      expect(c, isA<PrjLockedCard>());
      final dump = '${(c as PrjLockedCard).requirements.map((r) => r.labelEn)}';
      expect(dump.contains('SECRET'), isFalse);
    });

    test('a student list mixes both kinds', () {
      final l = PrjStudentList.fromJson({
        'items': [
          locked,
          {'id': 6, 'position': 2, 'locked': false, 'title': 'T', 'brief': 'B', 'mode': 'group', 'status': 'published', 'due_at': '2026-12-24T17:00:00Z',
           'due_effective': '2026-12-24T17:00:00Z', 'state': 'returned', 'grade': {'final': 18.0, 'max_points': 20.0}, 'team': {'id': 9, 'number': 2, 'name': 'x'}},
        ],
        'can_manage': false,
      });
      expect(l.items.map((c) => c.locked), [true, false]);
      final u = l.items[1] as PrjUnlockedCard;
      expect((u.mode, u.state, u.grade?.finalPoints, u.team?.number), (PrjMode.group, PrjState.returned, 18.0, 2));
    });
  });

  group('tolerant readers', () {
    test('empty and odd values never throw', () {
      expect(PrjList.fromJson(null).isEmpty, isTrue);
      expect(PrjMe.fromJson(<String, dynamic>{}), isA<PrjMeUnlocked>());
      expect(PrjRequirement.fromJson({'kind': 'from_the_future'}), isNull);
      expect(prjTime('2026-12-20T18:00:00'), DateTime.utc(2026, 12, 20, 18));
      expect(prjTime('2026-12-20T20:00:00+02:00'), DateTime.utc(2026, 12, 20, 18));
      expect(prjTime(''), isNull);
      expect(PrjState.of('zzz'), PrjState.notSubmitted);
    });

    test('the list tells staff from student by its rows', () {
      final staff = PrjList.fromJson({
        'items': [{'id': 1, 'title': 'A', 'status': 'draft', 'mode': 'group', 'counts': {'submitted': 3, 'graded': 1}}],
        'can_manage': true,
      });
      expect(staff.isStaff, isTrue);
      expect(staff.staff.items.single.awaiting, 2);
      expect(PrjList.fromJson({'items': [], 'can_manage': true}).isStaff, isTrue);
      expect(PrjList.fromJson({'items': [], 'can_manage': false}).isStaff, isFalse);
    });

    test('grade scores keyed by criterion id; a hidden rubric has none', () {
      final g = PrjMyGrade.fromJson({'scores': {'1': 10, '2': 6.5}, 'final': 16.5, 'max_points': 20, 'published_at': '2026-12-17T10:00:00Z'})!;
      expect(g.scores, {1: 10.0, 2: 6.5});
      expect(PrjMyGrade.fromJson({'scores': null, 'final': 3, 'max_points': 20})!.scores, isNull);
      expect(PrjMyGrade.fromJson(null), isNull);
    });
  });

  group('draft body', () {
    test('every field is sent, a solo project forces a team of one, a PUT adds the version', () {
      const d = PrjDraft(title: ' T ', criteria: [PrjCriterion(title: 'c', points: 5)], requirements: [
        PrjRequirement(kind: PrjRequirementKind.examPassed, refId: 3, through: false),
      ]);
      final b = d.toBody(version: 4);
      expect(b['title'], 'T');
      expect((b['team_min'], b['team_max'], b['mode']), (1, 1, 'individual'));
      expect(b['version'], 4);
      expect(d.toBody().containsKey('version'), isFalse);
      expect((b['criteria'] as List).single, {'title': 'c', 'description': null, 'points': 5.0});
      expect((b['requirements'] as List).single, {'kind': 'exam_passed', 'ref_id': 3, 'through': false});
      for (final k in ['brief', 'description', 'team_formation', 'team_lock_at', 'workspace_kinds', 'starter_files', 'opens_at', 'due_at',
        'late_policy', 'late_penalty_pct', 'late_cutoff_at', 'max_points', 'grade_mode', 'show_rubric', 'locked_visibility']) {
        expect(b.containsKey(k), isTrue, reason: k);
      }
    });

    test('a penalty is sent only with the penalty policy; times go out as UTC', () {
      final b = PrjDraft(latePolicy: PrjLatePolicy.accept, latePenaltyPct: 10, dueAt: DateTime.utc(2026, 12, 24, 17)).toBody();
      expect((b['late_penalty_pct'], b['late_cutoff_at']), (null, null));
      expect(b['due_at'], '2026-12-24T17:00:00.000Z');
    });
  });

  group('texts', () {
    test('every error code has a sentence in both languages', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        for (final c in kPrjErrorCodes) {
          final s = prjErrorText(c);
          expect(s, isNotNull, reason: '$c ($lang)');
          expect(s!.trim(), isNotEmpty);
        }
      }
      expect(prjErrorText('something_else'), isNull);
    });

    test('numbers and late days', () {
      expect((prjNum(18.0), prjNum(7.5), prjNum(7.25)), ('18', '7.5', '7.25'));
      expect(prjLateDaysLabel(0), '');
      expect(prjLateDaysLabel(3), '3 days late');
      AppConfig.lang = 'ar';
      expect(prjLateDaysLabel(2), 'متأخر يومين');
    });
  });
}
