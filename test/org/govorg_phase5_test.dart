// Gov-org Phase 5 (B5 registration, advising, departments, IT custody; D-2580 – D-2589): the payload readers and
// every plain-value body on every screen size.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_acad_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_acad_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';
const _course = 'مقرر تحليل وتصميم الخوارزميات المتقدمة وتطبيقاتها في نظم المعلومات';

Map<String, dynamic> _term() => {'id': 4, 'year': '2026/2027', 'kind': 'term1', 'window': 'registration', 'channel': 'student_and_counter'};

Map<String, dynamic> _reg({String status = 'rejected'}) => {
      'id': 9,
      'user_id': 40,
      'name': _long,
      'status': status,
      'status_ar': 'مرفوض',
      'origin': 'counter',
      'load': 15,
      'clean': false,
      'lines': [
        {
          'course_id': 1,
          'code': 'CS301',
          'name_ar': _course,
          'credits': 3,
          'state': 'enrolled',
          'meetings': [
            {'day': 'sunday', 'from': '08:00', 'to': '09:30', 'room': 'المدرج الكبير بالمبنى الرئيسي'},
          ],
        },
        {'course_id': 2, 'code': 'CS302', 'name_ar': _course, 'credits': 3, 'state': 'pending', 'meetings': []},
      ],
      'validation': {
        'warnings': [
          {'code': 'below_min', 'message': 'العبء أقل من الحد الأدنى (12 ساعة)', 'rule': 'REG-R7', 'article': 'المادة 12 من اللائحة الداخلية للكلية'},
        ],
      },
      'decision': {'verdict': 'reject', 'by_name': _long, 'reason': 'المقرر لا يناسب خطتك الدراسية في هذا الفصل، برجاء مراجعة المرشد'},
      'counter': {'officer': _long, 'reason': 'تعذّر على الطالب الدخول إلى حسابه', 'signed_form': true},
      'advisor': {'user_id': 3, 'name': _long},
      'escalated': true,
      'can_approve': true,
      'can_edit': true,
      'can_appeal': true,
    };

Map<String, dynamic> _me({bool hold = false, Map<String, dynamic>? reg}) => {
      'term': _term(),
      'holds': [
        if (hold) {'id': 1, 'kind': 'financial', 'unit': 'الشؤون المالية', 'message': 'يوجد حجب خدمة من الشؤون المالية بسبب مصروفات غير مسددة'},
      ],
      'plan': {
        'lines': [1, 2],
        'limit': {'min': 12, 'max': 15},
        'available': [
          for (var i = 1; i <= 6; i++) {'course_id': i, 'code': 'CS30$i', 'name_ar': _course, 'credits': i == 6 ? 1 : 3, 'ok': i != 5, 'in_plan': i < 3},
        ],
      },
      'registration': reg,
      'cgpa': 1.8,
      'earned': 5,
      'advisor': {'user_id': 3, 'name': _long},
      'name': _long,
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('registration page: plan, limit, saved lines', () {
      final m = GoRegMe.fromJson(_me(reg: _reg(status: 'returned')));
      expect(m.term!.open, isTrue);
      expect(m.max, 15);
      expect(m.plan, [1, 2]);
      expect(m.startLines, [1, 2]);
      expect(m.registration!.decisionReason, contains('لا يناسب'));
      expect(m.registration!.lines.first.meetings.first.room, contains('المدرج'));
      expect(GoRegMe.fromJson(const {}).startLines, isEmpty);
    });

    test('validation keeps the rule and the article', () {
      final v = GoValidation.fromJson({
        'blocks': [
          {'code': 'max_load', 'message': 'العبء 16 ساعة يتجاوز الحد', 'rule': 'REG-R7', 'article': 'المادة 12', 'text': 'x'},
        ],
        'load': 16,
        'limit': {'min': 12, 'max': 15},
      });
      expect(v.blocks.single.rule, 'REG-R7');
      expect(v.blocks.single.article, 'المادة 12');
      expect(v.max, 15);
    });

    test('terms: current, else the newest', () {
      expect(GoTerms.fromJson({'terms': [_term()], 'current': 4}).currentTerm!.id, 4);
      expect(GoTerms.fromJson({'terms': [_term()]}).currentTerm!.id, 4);
      expect(GoTerms.fromJson(const {}).currentTerm, isNull);
    });

    test('state machines and chips', () {
      expect(GoOfferingRow.fromJson(const {'course_id': 1}).nextAction, 'propose');
      expect(GoOfferingRow.fromJson(const {'course_id': 1, 'offering': {'status': 'proposed'}}).nextAction, 'council_approved');
      expect(GoOfferingRow.fromJson(const {'course_id': 1, 'offering': {'status': 'cancelled'}}).nextAction, isNull);
      expect(GoResultSet.fromJson(const {'id': 1, 'status': 'handed'}).nextAction, 'receive');
      expect(GoResultSet.fromJson(const {'id': 1, 'status': 'published'}).nextAction, isNull);
      expect(goAcadChip('confirmed'), GovChipCategory.positive);
      expect(goAcadChip('rejected'), GovChipCategory.negative);
      final p = GoPoolPreview.fromJson({
        'unassigned': 50,
        'can_confirm': false,
        'fixes': [
          {'key': 'spread', 'cap': 30},
          {'key': 'add_advisors', 'count': 2},
        ],
      });
      expect(p.canConfirm, isFalse);
      expect(p.fixes.first.cap, 30);
      expect(p.fixes.last.count, 2);
      final r = GoRound.fromJson({
        'id': 1,
        'status': 'computed',
        'result': {
          'placed': [
            {'user_id': 1, 'name': 'أ', 'dept_id': 5},
          ],
          'unplaced': [
            {'user_id': 2, 'name': 'ب'},
          ],
        },
        'can_approve': false,
      });
      expect(r.computed, isTrue);
      expect(r.unplaced, ['ب']);
    });
  });

  group('layout', () {
    testWidgets('registration: new, rejected, under a hold, at the counter', (t) async {
      final v = GoValidation.fromJson({
        'blocks': [
          {'code': 'max_load', 'message': 'العبء الدراسي 16 ساعة يتجاوز الحد الأقصى المسموح (15 ساعة) لمعدلك التراكمي', 'rule': 'REG-R7', 'article': 'المادة 12 من اللائحة الداخلية للكلية', 'course': _course},
        ],
        'load': 16,
        'limit': {'min': 12, 'max': 15},
      });
      await expectNoLayoutErrors(t, () => GoRegBody(me: GoRegMe.fromJson(_me()), selected: const {1, 2, 3, 4, 5, 6}, validation: v, onToggle: (_, _) {}, onSubmit: () {}));
      await expectNoLayoutErrors(t, () => GoRegBody(me: GoRegMe.fromJson(_me(reg: _reg())), selected: const {1}, onToggle: (_, _) {}));
      await expectNoLayoutErrors(t, () => GoRegBody(me: GoRegMe.fromJson(_me(hold: true, reg: _reg(status: 'approved'))), selected: const {}));
      await expectNoLayoutErrors(t, () => GoRegBody(me: GoRegMe.fromJson(_me()), selected: const {1}, counter: true, onSubmit: () {}));
    });

    testWidgets('advisor: queue and one decision', (t) async {
      final q = GoAdvisorQueue.fromJson({
        'tiles': {'clean': 31, 'review': 9, 'unregistered': 1200},
        'rows': [_reg(status: 'submitted'), _reg(status: 'confirmed')],
        'unregistered': [
          for (var i = 0; i < 12; i++) {'user_id': i, 'name': _long},
        ],
      });
      await expectNoLayoutErrors(t, () => GoAdvisorBody(queue: q, onApproveClean: () {}, onOpen: (_) {}));
      await expectNoLayoutErrors(t, () => const GoAdvisorBody(queue: GoAdvisorQueue()));
      await expectNoLayoutErrors(t, () => GoRegDecideBody(reg: GoRegistration.fromJson(_reg(status: 'submitted')), onDecide: (_) {}));
    });

    testWidgets('distribution: unassigned, fixes, bars', (t) async {
      final p = GoPoolPreview.fromJson({
        'year': '2026/2027',
        'status': 'draft',
        'cap': 25,
        'students': 300,
        'unassigned': 50,
        'can_confirm': false,
        'bars': [
          for (var i = 0; i < 10; i++) {'user_id': i, 'name': '$_long $i', 'load': i == 0 ? 31 : 25, 'cap': 25},
        ],
        'fixes': [
          {'key': 'spread', 'cap': 30},
          {'key': 'raise_cap', 'cap': 30},
          {'key': 'add_advisors', 'count': 2},
        ],
      });
      await expectNoLayoutErrors(t, () => GoPoolBody(preview: p, onFix: (_) {}, onConfirm: () {}, onAddAdvisor: () {}));
      await expectNoLayoutErrors(t, () => const GoPoolBody(preview: GoPoolPreview()));
    });

    testWidgets('department, rounds, vault, IT browser', (t) async {
      final h = GoDeptHome.fromJson({
        'dept_id': 5,
        'name_ar': 'قسم علوم الحاسب ونظم المعلومات والذكاء الاصطناعي',
        'head_title': 'مشرف',
        'council_title': 'رئيس مجلس القسم',
        'is_head': true,
      });
      final offs = [
        for (final s in const [null, 'proposed', 'council_approved', 'published', 'cancelled'])
          GoOfferingRow.fromJson({'course_id': 1, 'code': 'CS301', 'name_ar': _course, 'eligible': 1234, 'sections': 12, 'offering': s == null ? null : {'id': 1, 'status': s}}),
      ];
      final loads = [GoLoadPerson.fromJson({'user_id': 1, 'name': _long, 'hours': 22.5, 'quota': 18, 'excess': 4.5})];
      await expectNoLayoutErrors(t, () => GoDeptBody(home: h, offerings: offs, loads: loads, onOffer: (_, _) {}));
      await expectNoLayoutErrors(t, () => GoDeptBody(home: GoDeptHome.fromJson(const {'dept_id': 1})));
      final rounds = [
        for (final s in const ['draft', 'open', 'computed', 'council_approved', 'published'])
          GoRound.fromJson({
            'id': 1,
            'year': '2026/2027',
            'status': s,
            'eligible': 400,
            'prefs': 380,
            'result': s == 'computed'
                ? {
                    'placed': [
                      {'user_id': 1, 'name': _long, 'dept_id': 5},
                    ],
                    'unplaced': [
                      {'user_id': 2, 'name': _long},
                    ],
                  }
                : null,
            'can_publish': s == 'council_approved',
          }),
      ];
      await expectNoLayoutErrors(t, () => GoRoundsBody(rounds: rounds, onAction: (_, _) {}));
      await expectNoLayoutErrors(t, () => const GoRoundsBody(rounds: []));
      Map<String, dynamic> my(String s, {int? placed}) => {
            'id': 3,
            'year': '2026/2027',
            'status': s,
            'depts': [
              {'id': 5, 'name': _long, 'seats': 3},
              {'id': 6, 'name': 'هندسة البرمجيات', 'seats': 2},
              {'id': 7, 'name': 'نظم المعلومات', 'seats': 2},
            ],
            'prefs': [6],
            'placed_dept_id': placed,
            'can_edit': s == 'open',
          };
      final mine = [GoMyRound.fromJson(my('open')), GoMyRound.fromJson(my('closed')), GoMyRound.fromJson(my('published', placed: 6))];
      expect(mine.first.startOrder, [6, 5, 7], reason: 'the saved order first, then the departments not yet ranked');
      expect(mine.last.deptName(6), 'هندسة البرمجيات');
      await expectNoLayoutErrors(t, () => GoSpecPrefsBody(rounds: mine, orders: const {3: [7, 6, 5]}, onMove: (_, _, _) {}, onSave: (_) {}));
      await expectNoLayoutErrors(t, () => const GoSpecPrefsBody(rounds: [], orders: {}));
      final sets = [
        for (final s in const ['handed', 'received', 'filed', 'published'])
          GoResultSet.fromJson({
            'id': 1,
            'scope': 'نتيجة الفرقة الأولى — الفصل الدراسي الأول',
            'version': 2,
            'row_count': 1250,
            'status': s,
            'status_ar': 'مُسلَّم',
            'approval_ref': 'قرار مجلس الكلية رقم 7 لسنة 2026',
            'transfer': {'giver': _long, 'receiver': _long},
          }),
      ];
      await expectNoLayoutErrors(t, () => GoVaultBody(sets: sets, onAction: (_, _) {}, onBrowse: () {}));
      await expectNoLayoutErrors(t, () => const GoVaultBody(sets: []));
      final st = GoItStudent.fromJson({
        'name': _long,
        'lines': [
          {'course': _course, 'status': 'completed', 'letter': 'B+'},
          {'course': _course, 'status': 'registered'},
        ],
      });
      await expectNoLayoutErrors(t, () => GoItStudentBody(student: st));
    });
  });
}
