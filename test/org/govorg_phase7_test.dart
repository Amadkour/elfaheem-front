// Gov-org Phase 7 (B6 Controls and the Examinations Unit; D-2600 – D-2609): the payload readers, the string keys
// and every plain-value body on every screen size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/org/govorg/go_ctl_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_ctl_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _course = 'مبادئ نظم المعلومات الإدارية وتطبيقاتها في المؤسسات الحكومية';

List<Map<String, dynamic>> _lamps(int on) => [
      for (final (i, k) in ['received', 'numbered', 'entered', 'reviewed', 'locked', 'opened'].indexed) {'key': k, 'label_ar': 'مرحلة $k', 'on': i < on},
    ];

final _setup = {
  'session': {'id': 1, 'name': 'امتحانات الفصل الدراسي الأول 2026 / 2027', 'kind': 'final', 'status': 'setup', 'status_ar': 'التشكيل'},
  'scopes': [
    {
      'id': 4,
      'control_id': 9,
      'name': 'كنترول الفرقة الأولى',
      'levels': ['الفرقة الأولى'],
      'head': {'name': _long},
      'mine': true,
      'grid_status': 'approved',
    },
    {'id': 5, 'control_id': 10, 'name': 'كنترول الفرقة الثانية', 'levels': <String>[], 'head': {'name': null}},
  ],
  'cohorts': ['الفرقة الأولى', 'الفرقة الثانية', 'الفرقة الثالثة'],
  'coverage': {
    'uncovered': ['الفرقة الثانية', 'الفرقة الثالثة'],
    'overlaps': <String>[],
  },
};

final _board = {
  'scope': _setup['scopes'] is List ? (_setup['scopes'] as List).first : {},
  'belt': [
    {'stage': 'entered', 'label_ar': 'تم الرصد', 'count': 3},
  ],
  'rows': [
    {'sheet_id': 2, 'course': _course, 'component': 'written', 'stage': 'entered', 'stage_ar': 'تم الرصد', 'lamps': _lamps(3), 'open_discrepancies': 2, 'exceptions': 1},
  ],
};

Map<String, dynamic> _sheet({bool blind = true, bool rows = true}) => {
      'id': 2,
      'course': _course,
      'component': 'written',
      'max_value': 60,
      'stage': 'entered',
      'stage_ar': 'تم الرصد',
      'entry_open': true,
      'secret_status': 'sealed',
      'vault_keys': 1,
      'locked': true,
      'my_duties': ['entry'],
      'lamps': _lamps(4),
      'blind': blind,
      if (rows)
        'rows': [
          {'row_id': 1, 'secret_number': '10234', 'name': blind ? null : _long, 'value': 41.5, 'status': 'present'},
          {'row_id': 2, 'secret_number': '10235', 'value': null, 'status': 'cheating', 'status_ar': 'محروم — محضر غش', 'flagged': true},
          {
            'row_id': 3,
            'secret_number': '10236',
            'value': 30,
            'discrepancy': {'id': 8, 'round': 'entry', 'values': [30, 33]},
            'exception': true,
          },
        ],
    };

final _tt = {
  'id': 3,
  'status': 'preliminary',
  'status_ar': 'إعلان مبدئي',
  'slots': [
    {'id': 1, 'course': _course, 'date': '2027-01-10', 'start_time': '09:00', 'end_time': '12:00', 'students': 420},
    {'id': 2, 'course': 'الرياضيات', 'date': '2027-01-08', 'start_time': '09:00', 'end_time': '11:00', 'students': 35},
  ],
  'clashes': [
    {'slots': [1, 2]},
  ],
};

final _rota = {
  'duties': [
    {'id': 1, 'name': _long, 'role': 'observer', 'points': 3, 'status': 'proposed'},
    {'id': 2, 'name': 'أحمد', 'role': 'head', 'points': 1.5, 'status': 'published'},
  ],
  'fairness': {'average': 2.25, 'max': 3, 'spread': 1.5, 'within': false, 'tolerance': 1},
};

final _me = {
  'sessions': [
    {
      'session': {'name': 'امتحانات الفصل الدراسي الأول'},
      'seat_no': '1042',
      'timetable_status_ar': 'إعلان نهائي',
      'exams': [
        {'course': _course, 'date': '2027-01-10', 'start_time': '09:00', 'hall': 'المدرج الكبير بمبنى الكليات', 'committee': 'لجنة 4'},
      ],
    },
  ],
  'results': [
    {'course': _course, 'letter': 'B+', 'percent': 78.5, 'withheld': false},
    {'course': 'الرياضيات', 'withheld': true, 'status_ar': 'نتيجة محجوبة'},
  ],
};

void main() {
  group('readers', () {
    test('setup and the coverage map', () {
      final s = GoCtlSetup.fromJson(_setup);
      expect(s.scopes.length, 2);
      expect(s.uncovered, ['الفرقة الثانية', 'الفرقة الثالثة']);
      expect(s.coveredBy('الفرقة الأولى').single.name, 'كنترول الفرقة الأولى');
      expect(s.coveredBy('الفرقة الثالثة'), isEmpty);
      expect(s.scopes.last.head, isNull);
    });

    test('sheet rows, discrepancies and the counts-only view', () {
      final s = GoCtlSheet.fromJson(_sheet());
      expect(s.rows!.length, 3);
      expect(s.rows!.first.label, '10234');
      expect(s.rows![1].flagged, isTrue);
      expect(s.rows![2].discrepancyId, 8);
      expect(s.rows![2].discrepancyValues, ['30', '33']);
      expect(GoCtlSheet.fromJson(_sheet(rows: false)).rows, isNull);
      expect(GoCtlSheet.fromJson(_sheet(blind: false)).rows!.first.label, _long);
      expect(GoCtlSheetBody.nextSecret('none'), 'generate');
      expect(GoCtlSheetBody.nextSecret('sealed'), isNull);
      expect(GoCtlScopeBody.nextStep('draft'), 'sign');
      expect(GoCtlScopeBody.nextStep('council_approved'), 'handoff');
    });

    test('timetable, rota, my exams', () {
      final t = GoExTimetable.fromJson(_tt);
      expect(t.clashes, 1);
      expect(t.byDate.keys.first, '2027-01-08');
      final r = GoExRota.fromJson(_rota);
      expect(r.within, isFalse);
      expect(r.duties.first.points, 3);
      final m = GoMyExams.fromJson(_me);
      expect(m.sessions.single.seatNo, '1042');
      expect(m.results.last.withheld, isTrue);
      expect(m.results.last.letter, isNull);
      expect(const GoMyExams().isEmpty, isTrue);
    });

    test('every gov.ct_ / ex_ key used by the pages has Arabic and English', () {
      final t = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
      final src = File('lib/features/org/govorg/go_ctl_pages.dart').readAsStringSync();
      final keys = {for (final m in RegExp(r"gs\('([a-z0-9_]+)'").allMatches(src)) m.group(1)!};
      for (final dyn in ['ct_book_build', 'ct_book_rebuild', 'ct_book_do_sign', 'ct_book_do_examiners', 'ct_book_do_council', 'ct_minutes_ref', 'ct_vault_open', 'ct_vault_closed', 'ct_open_entry', 'ct_close_entry', 'ct_open_review', 'ct_close_review', 'ct_secret_generate', 'ct_secret_apply', 'ct_secret_seal', 'ex_fair_ok', 'ex_fair_off']) {
        keys.add(dyn);
      }
      for (final k in keys) {
        final e = t['gov.$k'];
        expect(e, isA<Map>(), reason: 'gov.$k');
        expect('${e['ar']}'.trim(), isNotEmpty, reason: 'gov.$k ar');
        expect('${e['en']}'.trim(), isNotEmpty, reason: 'gov.$k en');
      }
      final ar = [for (final k in t.keys.where((k) => k.startsWith('gov.ct_') || k.startsWith('gov.ex_'))) '${t[k]['ar']}'].join(' ');
      expect(ar, isNot(contains('كورس')));
    });
  });

  group('layout', () {
    testWidgets('sessions, setup with the coverage map, a Control home', (t) async {
      final s = GoCtlSetup.fromJson(_setup);
      await expectNoLayoutErrors(t, () => GoCtlSessionsBody(sessions: [s.session], onOpen: (_) {}, onCreate: () {}));
      await expectNoLayoutErrors(t, () => const GoCtlSessionsBody(sessions: []));
      await expectNoLayoutErrors(t, () => GoCtlSetupBody(setup: s, onScope: (_) {}, onDeclare: () {}, onTimetable: () {}, onRota: () {}));
      final book = GoCtlBook.fromJson({'id': 1, 'version': 2, 'status': 'council_approved', 'stats': {'counted': 400, 'passed': 300, 'pass_rate': 75.0}});
      await expectNoLayoutErrors(
        t,
        () => GoCtlScopeBody(board: GoCtlBoard.fromJson(_board), book: book, onSheet: (_) {}, onCheckin: () {}, onGrid: () {}, onMercy: () {}, onBuildBook: () {}, onBookStep: (_) {}, onHandoff: () {}),
      );
      await expectNoLayoutErrors(t, () => GoCtlScopeBody(board: GoCtlBoard.fromJson({'scope': {'id': 1}, 'empty_ar': 'لم يُستلم أي مظروف بعد'})));
    });

    testWidgets('a mark sheet: blind, named, counts only', (t) async {
      for (final j in [_sheet(), _sheet(blind: false), _sheet(rows: false)]) {
        await expectNoLayoutErrors(t, () => GoCtlSheetBody(sheet: GoCtlSheet.fromJson(j), onEnter: (_) {}, onResolve: (_) {}, onWindow: (_) {}, onLock: () {}, onSecret: (_) {}, onVault: () {}));
      }
    });

    testWidgets('timetable, rota, my exams', (t) async {
      await expectNoLayoutErrors(t, () => GoExTimetableBody(timetable: GoExTimetable.fromJson(_tt), onMove: (_) {}, onPublish: (_) {}));
      await expectNoLayoutErrors(t, () => GoExTimetableBody(timetable: null, onCreate: () {}));
      await expectNoLayoutErrors(t, () => GoExRotaBody(rota: GoExRota.fromJson(_rota), onPublish: () {}));
      await expectNoLayoutErrors(t, () => GoMyExamsBody(data: GoMyExams.fromJson(_me)));
      await expectNoLayoutErrors(t, () => const GoMyExamsBody(data: GoMyExams()));
    });
  });
}
