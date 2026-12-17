// Gov-org Phase 3 (D-2540 – D-2551): the delegation, council sitting, memo and correspondence readers, the
// sitting's next step, and the delegations, council and sitting bodies on every screen size.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/org/govorg/go_council_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_councils_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _unit = 'إدارة المخازن والمشتريات والعهد بالكلية';

Map<String, dynamic> _delegation(String status) => {
      'id': 3,
      'to': {'user_id': 9, 'name': 'محمد عبد الرحمن السيد'},
      'from': {'user_id': 2, 'name': 'أ.د. أحمد', 'position': 'dean', 'title_ar': 'عميد الكلية'},
      'unit': {'id': 12, 'name_ar': _unit},
      'bundles': ['unit.manage', 'requests.handle'],
      'starts_on': '2026-12-16',
      'ends_on': '2027-06-30',
      'reason': 'إدارة المخازن',
      'decision_no': '15/2026',
      'status': status,
      'status_ar': status == 'expired' ? 'منتهٍ' : 'سارٍ',
      'band_ar': 'هذا الإجراء بالتفويض عن عميد الكلية — $_unit',
    };

Map<String, dynamic> _session(String phase) => {
      'id': 5,
      'council_id': 1,
      'number': 1,
      'year': '2026/2027',
      'title': 'الجلسة رقم 1 — 2026/2027',
      'phase': phase,
      'place': 'قاعة مجلس الكلية بالدور الثالث',
      'quorum': {'members': 20, 'present': 10, 'needed': 11, 'met': false},
      'members': [
        for (var i = 0; i < 6; i++)
          {'user_id': i + 1, 'name': 'عضو مجلس الكلية رقم ${i + 1} بالاسم الكامل', 'capacity': 'member', 'rank': i < 3 ? 'professor' : 'lecturer', 'attendance': i < 4 ? 'present' : null},
      ],
      'items': [
        {
          'id': 11,
          'order': 1,
          'summary': 'تعيين السيد الدكتور المرشح في وظيفة أستاذ بقسم علوم الحاسب',
          'source': 'manual',
          'restricted_ranks': ['professor'],
          'eligible': 3,
          'not_attending': [
            {'user_id': 4, 'label_ar': 'لا يحضر هذا الموضوع'},
          ],
          'decision': null,
        },
        {
          'id': 12,
          'order': 2,
          'summary': 'طلب للمجلس',
          'source': 'memo',
          'request_id': 40,
          'eligible': 4,
          'not_attending': [],
          'decision': {'id': 1, 'number': '1/2', 'outcome': 'approved', 'outcome_ar': 'الموافقة', 'text': 'قرر المجلس الموافقة — تساوت الأصوات فرجح الجانب الذي فيه الرئيس.', 'for': 2, 'against': 2, 'abstain': 0, 'chair_casting': true},
        },
      ],
      'can_manage': true,
      'is_chair': true,
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('delegation: band, status, live', () {
      final d = GoDelegation.fromJson(_delegation('active'));
      expect(d.unitName, _unit);
      expect(d.band, startsWith('هذا الإجراء بالتفويض عن عميد الكلية'));
      expect(d.live, isTrue);
      expect(GoDelegation.fromJson(_delegation('expired')).live, isFalse);
      final all = GoDelegations.fromJson({'given': [_delegation('active')], 'received': [], 'can_create': false});
      expect(all.canCreate, isFalse);
      expect(all.given.single.decisionNo, '15/2026');
    });

    test('sitting: quorum, rank exclusions, decision, next step', () {
      final s = GoSession.fromJson(_session('agenda_approved'));
      expect(s.quorum.needed, 11);
      expect(s.quorum.met, isFalse);
      expect(s.items.first.notAttending, [4]);
      expect(s.items.last.decision!.chairCasting, isTrue);
      expect(s.nameOf(4), contains('رقم 4'));
      expect(s.nextOp, 'open');
      expect(GoSession.fromJson(_session('open')).nextOp, isNull);
      expect(GoSession.fromJson(_session('closed')).nextOp, 'sign-minutes');
      expect(GoSession.fromJson({'id': 1, 'phase': 'draft'}).nextOp, isNull);
    });

    test('me: acting periods and delegations', () {
      final me = GoMe.fromJson({
        'acting': [
          {'absence_id': 1, 'position': 'dean', 'title_ar': 'عميد الكلية', 'to': '2026-03-05', 'label_ar': 'قائم بعمل'},
        ],
        'delegations': [
          {'id': 3, 'dept_id': 12},
        ],
      });
      expect(me.acting.single.label, 'قائم بعمل');
      expect(me.delegationUnits, [12]);
    });

    test('memo and letter', () {
      expect(GoMemo.fromJson({'id': 1, 'status': 'approved', 'agenda_item_id': 7}).agendaItemId, 7);
      final l = GoLetter.fromJson({
        'id': 1,
        'direction': 'in',
        'number': 'و-26-0001',
        'subject': 'خطاب',
        'circulation': [
          {'user_id': 3, 'read_at': null},
        ],
        'read': 0,
      });
      expect(l.number, 'و-26-0001');
      expect(l.circulated, 1);
    });
  });

  group('layout', () {
    testWidgets('delegations body', (t) async {
      final d = GoDelegations.fromJson({'given': [_delegation('active')], 'received': [_delegation('expired'), _delegation('active')], 'can_create': true});
      await expectNoLayoutErrors(t, () => GoDelegationsBody(data: d, onNew: () {}, onRevoke: (_) {}));
    });

    testWidgets('council body', (t) async {
      final c = GoCouncil.fromJson({
        'id': 1,
        'name_ar': 'مجلس كلية الحاسبات والمعلومات',
        'level': 'faculty',
        'chair': {'user_id': 2, 'name': 'أ.د. أحمد محمد عبد العزيز'},
        'sessions': [
          {'id': 5, 'title': 'الجلسة رقم 1 — 2026/2027', 'number': 1, 'phase': 'minutes_signed', 'scheduled_at': '2026-12-20T10:00:00'},
        ],
        'followups': [
          {'session_id': 5, 'task_ar': 'إرسال محضر الجلسة رقم 1 — 2026/2027 للجهة الأعلى', 'signed_on': '2026-12-20', 'due_on': '2026-12-28', 'overdue': true},
        ],
        'can_manage': true,
      });
      await expectNoLayoutErrors(t, () => GoCouncilBody(council: c, onSession: (_) {}, onNew: () {}));
    });

    testWidgets('sitting body, managing and read-only', (t) async {
      final s = GoSession.fromJson(_session('open'));
      await expectNoLayoutErrors(t, () => GoSessionBody(session: s, onOp: (_) {}, onAttend: (_, _) {}, onDecide: (_) {}));
      final r = GoSession.fromJson(_session('agenda_approved'));
      await expectNoLayoutErrors(t, () => GoSessionBody(session: r));
    });
  });
}
