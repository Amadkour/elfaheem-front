// Gov-org Phase 2 (D-2520 – D-2532): the request engine's payload readers (request, inbox, service, guide, Person
// 360), the chip mapping (UX-R20), and the request page, guide and Person 360 bodies on every screen size.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/gov/gov_blocks.dart';
import 'package:flutter_education_app/features/org/govorg/go_req_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_requests_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_unit_tabs.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _long = 'طلب صورة طبق الأصل من مستند محفوظ في الأرشيف مع إفادة بتاريخ القيد والتخرج';

Map<String, dynamic> _request({String role = 'staff'}) => {
      'id': 7,
      'number': 'SEC-26-0007',
      'type_key': 'archive_copy',
      'type_name': _long,
      'category': 'request',
      'status': 'under_review',
      'status_ar': 'قيد المراجعة',
      'chip': 'with_unit',
      'unit': {'id': 3, 'name_ar': 'السكرتارية والأرشيف والوارد والصادر'},
      'holder': {'kind': 'person', 'unit': 'السكرتارية', 'label': 'vacancy', 'label_ar': 'لشغور المنصب', 'user_id': 9, 'name': 'محمد عبد الرحمن', 'dept_id': 3, 'days': 2},
      'due_on': '2026-12-24',
      'overdue': true,
      'anonymous': false,
      'role': role,
      'applicant': {'user_id': 4, 'name': 'أحمد'},
      'banner_ar': 'لم يُحدَّد المسؤول',
      'answers': {'document': 'شهادة التخرج'},
      'documents': [
        {'key': 'identity', 'name_ar': 'صورة بطاقة الرقم القومي', 'wallet_id': 2},
      ],
      'timeline': [
        {'kind': 'gv_submit', 'text': 'تم استلام طلبك برقم SEC-26-0007', 'internal': false, 'actor': 'أحمد', 'at': '2026-12-16T09:30:00'},
        {'kind': 'gv_note', 'text': 'ملاحظة داخلية طويلة جدًا عن حالة المستند في الأرشيف', 'internal': true, 'actor': 'محمد', 'at': '2026-12-16T10:00:00'},
      ],
      'path': [
        {'no': 1, 'label_ar': 'مراجعة الطلب', 'kind': 'review', 'state': 'done'},
        {'no': 2, 'label_ar': 'اعتماد رئيس الوحدة', 'kind': 'approval', 'state': 'current'},
        {'no': 3, 'label_ar': 'التسليم', 'kind': 'fulfilment', 'state': 'todo'},
      ],
      'actions': ['approve', 'reject', 'refer', 'reply', 'note'],
      'returned': null,
      'required_now': role == 'applicant' ? 'أرسل الاستيفاء المطلوب قبل انتهاء المهلة.' : null,
      'referrals': [
        {'id': 1, 'purpose': 'for_opinion', 'status': 'answered', 'target_dept_id': 5, 'target_name': 'شؤون الطلاب', 'reply': 'لا مانع'},
        {'id': 2, 'purpose': 'for_action', 'status': 'sent', 'target_dept_id': 6},
      ],
      'clearance': [
        {'id': 1, 'unit_id': 8, 'unit_name': 'المكتبة', 'template': 'library', 'status': 'cleared', 'auto': false},
        {'id': 2, 'unit_id': 9, 'unit_name': 'شؤون العاملين', 'template': 'staff_affairs', 'status': 'cleared', 'auto': true},
        {'id': 3, 'unit_id': 10, 'unit_name': 'الشؤون المالية', 'template': 'financial_affairs', 'status': 'has_dues', 'auto': false},
      ],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('readers', () {
    test('request: holder, path, actions, referrals, clearance', () {
      final r = GoRequest.fromJson(_request());
      expect(r.number, 'SEC-26-0007');
      expect(r.isStaff, isTrue);
      expect(r.chipCategory, GovChipCategory.withUnit);
      expect(r.holder!.text, 'محمد عبد الرحمن (لشغور المنصب)');
      expect([for (final s in r.path) s.state], ['done', 'current', 'todo']);
      expect(r.can('approve'), isTrue);
      expect(r.can('complete'), isFalse);
      expect(r.referrals.where((x) => x.open).length, 1);
      expect(r.clearance.where((c) => c.auto).single.unitName, 'شؤون العاملين');
      expect(r.timeline.last.internal, isTrue);
    });

    test('applicant view: no person in the holder, «المطلوب منك الآن»', () {
      final j = _request(role: 'applicant')..['holder'] = {'kind': 'unit', 'unit': 'السكرتارية', 'label': null, 'label_ar': null};
      final r = GoRequest.fromJson(j);
      expect(r.isStaff, isFalse);
      expect(r.holder!.userId, isNull);
      expect(r.holder!.text, 'السكرتارية');
      expect(r.requiredNow, isNotNull);
    });

    test('an anonymous draft carries its follow-up code once', () {
      final r = GoRequest.fromJson({'id': 1, 'status': 'draft', 'anonymous': true, 'follow_code': 'AB12-CD34-EF56', 'follow_code_note_ar': 'احتفظ'});
      expect(r.followCode, 'AB12-CD34-EF56');
      expect(r.isDraft, isTrue);
      expect(r.holder, isNull);
    });

    test('chip mapping: the six UX-R20 categories, unknown → inactive', () {
      expect(goChip('waiting_applicant'), GovChipCategory.waitingApplicant);
      expect(goChip('with_other'), GovChipCategory.withOther);
      expect(goChip('negative'), GovChipCategory.negative);
      expect(goChip('?'), GovChipCategory.inactive);
    });

    test('inbox counts, service switches and wallet, holds', () {
      final ib = GoInbox.fromJson({
        'view': 'mine',
        'items': [_request()],
        'counts': {'new': 2, 'mine': 1, 'elsewhere': 0, 'done': 5},
        'can_on_behalf': true,
      });
      expect(ib.counts['done'], 5);
      expect(ib.items.single.id, 7);
      final s = GoService.fromJson({
        'key': 'complaint_general',
        'name_ar': 'شكوى',
        'switches': {'anonymous_allowed': true, 'guest_allowed': true, 'choose_unit': true, 'not_rejectable': true},
        'documents': [
          {'key': 'evidence', 'name_ar': 'مستندات داعمة', 'mandatory': false, 'wallet_kind': null},
        ],
        'fields': [
          {'key': 'details', 'label_ar': 'التفاصيل', 'type': 'long_text', 'required': true},
        ],
        'steps': [
          {'no': 1, 'kind': 'review', 'label_ar': 'فحص'},
        ],
        'unit': {'id': 3, 'name_ar': 'السكرتارية'},
        'holds': [
          {'id': 1, 'kind': 'financial', 'unit': 'الشؤون المالية', 'unit_id': 4, 'status': 'active', 'message_ar': 'توجد رسوم'},
        ],
        'wallet': [
          {'key': 'identity', 'wallet_id': 2},
        ],
        'can_apply': true,
      });
      expect(s.anonymousAllowed && s.chooseUnit, isTrue);
      expect(s.fields.single.multiline, isTrue);
      expect(s.holds.single.unitName, 'الشؤون المالية');
      expect(s.holds.single.message, 'توجد رسوم');
      expect(s.wallet.single['wallet_id'], 2);
      expect(s.unitId, 3);
    });

    test('guide and Person 360', () {
      final g = GoGuide.fromJson({
        'prose': {'about': 'نص'},
        'status': 'published',
        'version': 2,
        'services': [
          {'key': 'x', 'name_ar': 'خدمة', 'sla_days': 5},
        ],
        'documents': [],
        'can_edit': true,
      });
      expect(g.prose['about'], 'نص');
      expect(g.canEdit, isTrue);
      final p = GoPerson360.fromJson({
        'person': {'user_id': 4, 'name': 'أحمد', 'type': 'student'},
        'holds': [],
        'sections': [
          {'key': 'identity', 'title_ar': 'الهوية', 'sensitivity': 'open', 'locked': false, 'items': {'name': 'أحمد'}},
          {'key': 'holds', 'title_ar': 'الحجب', 'sensitivity': 'restricted', 'locked': true, 'items': null},
        ],
        'self': false,
        'can_break_glass': true,
      });
      expect(p.sections.first.map['name'], 'أحمد');
      expect(p.sections.last.locked, isTrue);
      expect(p.sections.last.list, isEmpty);
    });
  });

  testWidgets('request page body: no overflow on any screen size', (t) async {
    await expectNoLayoutErrors(t, () => GoRequestBody(request: GoRequest.fromJson(_request()), onReferral: (_, _) {}, onLine: (_, _) {}));
  });

  testWidgets('request tile, guide and Person 360: no overflow on any screen size', (t) async {
    await expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
        child: Column(children: [
          GoRequestTile(request: GoRequest.fromJson(_request()), onTap: () {}),
          SizedBox(
            height: 600,
            child: GoGuideView(
              guide: GoGuide.fromJson({
                'prose': {'about': _long, 'hours': 'من الأحد إلى الخميس'},
                'status': 'starter',
                'services': [
                  {'name_ar': _long, 'summary_ar': _long, 'sla_days': 15},
                ],
                'documents': [
                  {'service': _long, 'name_ar': 'صورة بطاقة الرقم القومي', 'mandatory': true},
                ],
                'can_edit': true,
              }),
              onEdit: () {},
            ),
          ),
          SizedBox(
            height: 600,
            child: GoPerson360View(
              person: GoPerson360.fromJson({
                'person': {'user_id': 4, 'name': 'أحمد محمد عبد الرحمن السيد', 'type': 'student'},
                'holds': [
                  {'id': 1, 'kind': 'financial', 'unit': 'الشؤون المالية'},
                ],
                'sections': [
                  {'key': 'identity', 'title_ar': 'الهوية وبيانات الاتصال', 'locked': false, 'items': {'name': 'أحمد', 'email': 'a@b.c', 'role': 'student'}},
                  {'key': 'requests', 'title_ar': 'الطلبات والشكاوى', 'locked': false, 'items': [_request()]},
                  {'key': 'holds', 'title_ar': 'الحجب', 'sensitivity': 'restricted', 'locked': true},
                ],
              }),
            ),
          ),
        ]),
      ),
    );
  });
}
