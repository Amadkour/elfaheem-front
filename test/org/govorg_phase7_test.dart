// Gov-org Phase 7 (B6 Controls and the Examinations Unit; D-2600 – D-2609): the payload readers, the string keys
// and every plain-value body on every screen size.
import 'package:flutter/widgets.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/features/org/govorg/go_ctl_desk_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_ctl_desk_pages.dart';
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
  'shortages': [
    {'committee_id': 4, 'slot_id': 1, 'room_id': 2, 'needed': 2, 'assigned': 0, 'missing': 2},
  ],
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

final _grid = {
  'status': 'draft',
  'rows': [
    {
      'sheet_id': 2,
      'course_id': 7,
      'course': _course,
      'component': 'written',
      'gaps': ['لا مُدخِل للدرجات في «$_course»'],
      'cells': [
        {
          'user_id': 3,
          'name': _long,
          'duties': ['entry'],
          'options': [
            {'duty': 'entry', 'label_ar': 'رصد', 'enabled': true},
            {'duty': 'review', 'label_ar': 'مراجعة', 'enabled': false, 'reason': 'لا يراجع من رصد الورقة نفسها'},
            {'duty': 'lock', 'label_ar': 'اعتماد', 'enabled': true},
          ],
        },
      ],
    },
  ],
};

final _presence = {
  'rows': [
    {'id': 1, 'user_id': 3, 'name': _long, 'day': '2026-12-20', 'shift': 'morning', 'status': 'planned'},
    {'id': 2, 'user_id': 4, 'name': 'سلمى', 'day': '2026-12-20', 'shift': 'evening', 'status': 'attended'},
  ],
  'warnings': [
    {'day': '2026-12-21', 'count': 1, 'message_ar': 'يوم 2026-12-21: عضو واحد فقط؛ لا يُتاح فتح الخزينة فيه.'},
  ],
};

final _env = {
  'id': 1,
  'code': 'ENV-123456',
  'course': _course,
  'kind': 'booklets',
  'committee': 'لجنة ١',
  'expected': 120,
  'status': 'received',
  'status_ar': 'مستلم',
  'holder': _long,
  'mismatch': true,
  'chain': [
    {'action': 'seal', 'from': _long, 'to': null, 'given': 120, 'confirmed': null, 'note': null, 'at': '2026-12-20T07:30:00'},
    {'action': 'receive', 'from': null, 'to': 'سلمى', 'given': null, 'confirmed': 118, 'note': 'كراستان ناقصتان', 'at': '2026-12-20T08:10:00'},
  ],
};

final _committees = {
  'committees': [
    {
      'id': 5,
      'slot_id': 2,
      'room_id': 1,
      'name': 'لجنة ١ — قاعة المحاضرات الكبرى بالمبنى الرئيسي',
      'seat_from': 1001,
      'seat_to': 1040,
      'students': [
        {'user_id': 8, 'name': _long, 'seat_no': 1001, 'attendance': null, 'flag_ar': null},
        {'user_id': 9, 'name': 'منى', 'seat_no': 1002, 'attendance': 'present', 'flag_ar': 'غش'},
      ],
    },
  ],
};

final _papers = {
  'papers': [
    {
      'id': 1,
      'course_id': 7,
      'course': _course,
      'committee': [
        {'user_id': 3, 'name': _long},
      ],
      'blueprint': <Object>[],
      'score': 64.5,
      'model_answer': false,
      'status': 'drafting',
      'status_ar': 'قيد الإعداد',
      'gaps': ['لجنة الامتحان: عضوان على الأقل', 'نموذج الإجابة'],
    },
    {'id': 2, 'course_id': 8, 'course': 'نظم', 'committee': <Object>[], 'score': null, 'model_answer': true, 'status': 'sealed', 'status_ar': 'مختومة', 'gaps': <String>[]},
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


    test('desk payloads: grid, presence, envelope, committees, papers', () {
      final g = GoGrid.fromJson(_grid);
      expect(g.held, {'2:3:entry'});
      expect(g.cellsFor({'2:3:entry', '2:3:lock'}), [
        {'user_id': 3, 'course_id': 7, 'component': 'written', 'duty': 'entry'},
        {'user_id': 3, 'course_id': 7, 'component': 'written', 'duty': 'lock'},
      ]);
      expect(g.members, {3: _long});
      final p = GoPresence.fromJson(_presence);
      expect(p.rows.length, 2);
      expect(p.warnings.length, 1);
      expect(p.rows.first.toBody(), {'user_id': 3, 'day': '2026-12-20', 'shift': 'morning'});
      final e = GoEnvelope.fromJson(_env);
      expect(e.nextActions, ['open']);
      expect(e.chain.length, 2);
      expect(e.chain.last.confirmed, 118);
      expect(GoEnvelope.fromJson({'code': 'X', 'status': 'in_transit'}).nextActions, ['receive']);
      final c = GoCommittee.list(_committees['committees']).single;
      expect(c.students.last.flag, 'غش');
      expect(c.seatTo, 1040);
      final ps = GoPaper.list(_papers['papers']);
      expect(ps.first.committee, [_long]);
      expect(ps.first.sealed, isFalse);
      expect(ps.last.sealed, isTrue);
      expect(ps.last.nextStep, 'printed');
      expect(GoCheat.fromJson({'id': 1, 'signatures': [{}, {}], 'actions': ['send']}).actions, ['send']);
      final desk = GoPaperDesk.fromJson({..._papers, 'staff': [{'user_id': 3, 'name': _long}]});
      expect(desk.staff, {3: _long});
      expect(desk.papers.first.committeeIds, [3]);
      expect(GoGrid.fromJson(const {}).sheets, isEmpty);
    });

    testWidgets('timetable, rota, my exams', (t) async {
      await expectNoLayoutErrors(t, () => GoExTimetableBody(timetable: GoExTimetable.fromJson(_tt), onMove: (_) {}, onPublish: (_) {}));
      await expectNoLayoutErrors(t, () => GoExTimetableBody(timetable: null, onCreate: () {}));
      await expectNoLayoutErrors(t, () => GoExRotaBody(rota: GoExRota.fromJson(_rota), onPublish: () {}, committeeNames: {4: 'لجنة 4 · $_course · 2027-01-10'}));
      await t.pumpWidget(layoutHost(GoExRotaBody(rota: GoExRota.fromJson(_rota), onPublish: () {}, committeeNames: const {4: 'لجنة 4'})));
      await t.pump();
      expect(find.byKey(const ValueKey('go_ex_rota_short')), findsOneWidget);
      expect(find.text('لجنة 4'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      await expectNoLayoutErrors(t, () => GoMyExamsBody(data: GoMyExams.fromJson(_me)));
      await expectNoLayoutErrors(t, () => const GoMyExamsBody(data: GoMyExams()));
    });

    testWidgets('desk pages: grid, presence, envelope, grievances, committees, papers, exam day', (t) async {
      final g = GoGrid.fromJson(_grid);
      await expectNoLayoutErrors(t, () => GoCtlGridBody(grid: g, selected: g.held, dirty: true, onToggle: (_, _, _) {}, onSave: () {}, onApprove: () {}, onPush: () {}));
      await expectNoLayoutErrors(t, () => const GoCtlGridBody(grid: GoGrid(), selected: {}));
      final p = GoPresence.fromJson(_presence);
      await expectNoLayoutErrors(t, () => GoCtlPresenceBody(presence: p, planned: [p.rows.first], dirty: true, onAdd: () {}, onRemove: (_) {}, onSave: () {}));
      await expectNoLayoutErrors(t, () => const GoCtlPresenceBody(presence: GoPresence(), planned: []));
      for (final e in [GoEnvelope.fromJson(_env), GoEnvelope.fromJson({..._env, 'status': 'sealed', 'mismatch': false}), null]) {
        await expectNoLayoutErrors(t, () => GoCtlEnvelopeBody(envelope: e, onLookup: () {}, onCreate: () {}, onAction: (_) {}));
      }
      await expectNoLayoutErrors(t, () => GoCtlGrievanceBody(sheet: GoCtlSheet.fromJson(_sheet()), onAssign: (_) {}, onRetally: (_) {}, onAmendments: () {}));
      await expectNoLayoutErrors(t, () => GoCtlGrievanceBody(sheet: GoCtlSheet.fromJson(_sheet(rows: false))));
      final cm = GoCommittee.list(_committees['committees']);
      await expectNoLayoutErrors(t, () => GoExCommitteesBody(committees: cm, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoExCommitteesBody(committees: []));
      await expectNoLayoutErrors(t, () => GoExPapersBody(papers: GoPaper.list(_papers['papers']), onAdd: () {}, onScore: (_) {}, onModel: (_) {}, onBlueprint: (_) {}, onCommittee: (_) {}, onSeal: (_) {}, onStep: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoExPapersBody(papers: []));
      final reports = [for (final st in ['signed', 'sent_to_dean']) GoCheat.fromJson({'id': 1, 'name': _long, 'course': _course, 'status': st, 'status_ar': 'لدى العميد', 'signatures': [{}], 'description': _course, 'seized': _course, 'statement': _course, 'actions': ['send', 'refer', 'close']})];
      await expectNoLayoutErrors(t, () => GoExCheatBody(reports: reports, onAction: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoExCheatBody(reports: []));
      await expectNoLayoutErrors(t, () => GoBlueprintEditor(rows: [{'question': _course, 'outcome': _course, 'topic': _course, 'weight': 5}]));
      await expectNoLayoutErrors(t, () => GoExDayBody(committee: cm.single, marks: const {8: 'absent'}, onMark: (_, _) {}, onSave: () {}, onIncident: () {}, onCheat: (_) {}));
      await expectNoLayoutErrors(t, () => const GoExDayBody(committee: GoCommittee(id: 1), marks: {}));
    });
  });
}
