// VISUAL review render of the teacher's wide support page with a complaint open beside the list (Tea2Account 101,
// 1360x900, Arabic and English, light). Compared by eye with D:/platform/redesign-ref/ref/teacher/101_*.web.png.
//
//   flutter test test/visual/redesign/t2b/t2b_complaints_open_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_screen.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
  });

  testWidgets('teacher complaints with one open', (tester) async {
    mockRequestPlugins();
    final api = FakeApi({
      'GET /api/v1/complaints/4821': (_) => {
            'id': 4821,
            'user_id': 7,
            'user_name': 'ماجد الشهري',
            'title': _t('مبلغ اشتراك طالب ما انضاف لأرباحي', "A student's fee is missing from my earnings"),
            'description': _t('اشترك الطالب في دورة التحصيلي يوم ١٨ نوفمبر والمبلغ لم يظهر في الأرباح حتى الآن.',
                'The student joined the course on 18 November and the amount is not in my earnings yet.'),
            'category': 'payment',
            'priority': 'medium',
            'status': 'in_progress',
            'created_at': '2026-11-20T16:12:00',
            'updated_at': '2026-11-21T10:05:00',
            'replies_count': 1,
            'replies': [
              {
                'id': 1,
                'complaint_id': 4821,
                'sender_id': 99,
                'sender_name': _t('سلمان، فريق الدعم', 'Salman, support team'),
                'message': _t('أهلًا أستاذ ماجد، تأكدنا من الدفع. المبلغ معلّق بسبب مراجعة البنك وسيضاف خلال ٤٨ ساعة.',
                    'Hello, we confirmed the payment. The bank is reviewing it and it will be added within 48 hours.'),
                'is_admin': true,
                'created_at': '2026-11-21T10:05:00',
              }
            ],
            'attachments': [],
          },
    }, latency: Duration.zero, fallback: (_) => <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    final search = TextEditingController();
    addTearDown(search.dispose);
    final now = DateTime.utc(2026, 11, 25, 12);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    final mine = [
      HubRow(source: HubSource.platform, id: 4821, ref: 'C-004821', title: _t('مبلغ اشتراك طالب ما انضاف لأرباحي', "A student's fee is missing from my earnings"),
          status: HubStatus.inProgress, createdAt: now.subtract(const Duration(days: 4)), updatedAt: now.subtract(const Duration(days: 3)), unread: true, replies: 2),
      HubRow(source: HubSource.platform, id: 4790, ref: 'C-004790', title: _t('الصوت يقطع في القاعة على الآيباد', 'Sound drops in the room on iPad'),
          status: HubStatus.open, createdAt: now.subtract(const Duration(days: 5)), updatedAt: now.subtract(const Duration(days: 5))),
      HubRow(source: HubSource.platform, id: 4652, ref: 'C-004652', title: _t('طلب تعديل اسم دورة منشورة', 'Rename a published course'),
          status: HubStatus.resolved, createdAt: now.subtract(const Duration(days: 13)), updatedAt: now.subtract(const Duration(days: 12)), replies: 3),
    ];
    await kitRender(
      tester,
      't2b_complaints_open',
      () => ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth,
        child: T2Scope(
          child: BasePage(
            useWebCard: false,
            child: ComplaintsHubView(
              segment: HubSegment.mine,
              showToResolve: false,
              teacher: true,
              mine: mine,
              toResolve: const [],
              filter: defaultFilter(HubSegment.mine),
              query: '',
              now: now,
              searchController: search,
              onSegment: (_) {},
              onFilter: (_) {},
              onNew: () {},
              onOpen: (_) {},
              onAction: (_, _) {},
              onRefresh: () async {},
              onClearFilters: () {},
              openKey: mine.first.key,
              detail: ChangeNotifierProvider<ComplaintProvider>(
                create: (_) => ComplaintProvider(),
                child: const ComplaintDetailScreen(complaintId: 4821, embedded: true),
              ),
            ),
          ),
        ),
      ),
      storage: storage,
      sizes: const [Size(1360, 900)],
      modes: const [false],
      scaffold: false,
    );
  });
}
