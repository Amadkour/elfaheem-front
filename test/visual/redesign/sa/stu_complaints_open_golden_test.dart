// VISUAL review render of the student's wide support page with a complaint open beside the list (Stu1Comm 063,
// 1360x900, Arabic and English, light). Compared by eye with D:/platform/redesign-ref/ref/student/063_*.web.png.
//
//   flutter test test/visual/redesign/sa/stu_complaints_open_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_screen.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// [days] from today at a wall clock, so "today" and "yesterday" read as they do for a person.
String _day(int days, String clock) =>
    '${DateTime.now().toUtc().add(Duration(days: days)).toIso8601String().substring(0, 10)}T$clock';

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
  });

  testWidgets('complaints with one open', (tester) async {
    mockRequestPlugins();
    final api = FakeApi({
      'GET /api/v1/complaints/41': (_) => {
            'id': 41,
            'user_id': 7,
            'user_name': 'فيصل',
            'title': _t('الفيديو يوقف في درس الدوال', 'The video stops in the functions lesson'),
            'description': _t('الفيديو في الدرس ٨ يوقف عند الدقيقة ١٢ ويطلع "ما قدرنا نشغّل الفيديو" حتى بعد ما أعيد. جربت من الجوال واللابتوب.',
                'The video in lesson 8 stops at minute 12 and says it cannot play, even after I retry.'),
            'category': 'technical',
            'priority': 'high',
            'status': 'in_progress',
            'course_title': _t('الرياضيات ٢ ثانوي', 'Maths 2'),
            'created_at': _day(-1, '00:40:00'),
            'updated_at': _day(0, '00:05:00'),
            'replies_count': 1,
            'replies': [
              {
                'id': 1,
                'complaint_id': 41,
                'sender_id': 99,
                'sender_name': _t('سلمان من فريق الفهيم', 'Salman from the support team'),
                'message': _t('هلا فيصل، شكرًا على التفاصيل. لقينا المشكلة وصلحناها. جرّب الحين وطلّعنا.', 'Hi Faisal, thanks. We found the problem and fixed it. Please try again.'),
                'is_admin': true,
                'created_at': _day(0, '00:05:00'),
              }
            ],
            'attachments': [],
          },
    }, latency: Duration.zero, fallback: (_) => <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    final search = TextEditingController();
    addTearDown(search.dispose);
    final now = DateTime.now().toUtc();
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    final mine = [
      HubRow(source: HubSource.platform, id: 41, ref: 'C-000041', title: _t('الفيديو يوقف في درس الدوال', 'The video stops in the functions lesson'),
          status: HubStatus.inProgress, createdAt: now.subtract(const Duration(days: 1)), updatedAt: now.subtract(const Duration(hours: 2)), unread: true, replies: 2),
      HubRow(source: HubSource.platform, id: 38, ref: 'C-000038', title: _t('ما وصلني تأكيد الدفع', "I didn't get the payment confirmation"),
          status: HubStatus.open, createdAt: now.subtract(const Duration(days: 3)), updatedAt: now.subtract(const Duration(days: 3))),
      HubRow(source: HubSource.platform, id: 30, ref: 'C-000030', title: _t('الصوت مقطّع في الحصة', 'The sound cuts out in class'),
          status: HubStatus.resolved, createdAt: now.subtract(const Duration(days: 23)), updatedAt: now.subtract(const Duration(days: 21)), replies: 3),
    ];
    await kitRender(
      tester,
      'stu_complaints_open',
      () => ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth,
        child: AppAreaScope(
          area: AppArea.chat,
          child: BasePage(
            useWebCard: false,
            width: AppWidth.content,
            appBar: AppHeader(title: _t('الدعم والشكاوى', 'Help and complaints')),
            child: ComplaintsHubView(
              segment: HubSegment.mine,
              showToResolve: false,
              student: true,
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
                child: const ComplaintDetailScreen(complaintId: 41, embedded: true),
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
