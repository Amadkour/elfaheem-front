// VISUAL review renders of the student's inbox and notifications (Stu1Comm 061 / 062), the support page (063 / 064)
// and the assistant (065 - 067), over the fake backend, at 390x844 and 1360x900. Compared by eye with
// D:/platform/redesign-ref/ref/student/061_* … 067_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_comm_golden_test.dart --update-goldens [--plain-name inbox]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_model.dart';
import 'package:flutter_education_app/features/profile/compalints/new_complaint_screen.dart';
import 'package:flutter_education_app/features/rag/rag_chat_screen.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_widgets.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart';
import 'package:flutter_education_app/features/messaging/notification/notifications_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../ui/inbox_page_samples.dart';
import '../kit_golden_harness.dart';

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
  });

  for (final tab in [InboxTab.todo, InboxTab.notifications]) {
    testWidgets('inbox ${tab.name}', (tester) async {
      mockRequestPlugins();
      final api = FakeApi(inboxRoutes(), latency: Duration.zero, fallback: (_) => <String, dynamic>{})..install();
      addTearDown(api.uninstall);
      await kitRender(
        tester,
        'stu_inbox_${tab.name}',
        () => ChangeNotifierProvider<NotificationsProvider>(create: (_) => NotificationsProvider(), child: InboxPage(initial: tab)),
        storage: storage,
        modes: const [false],
        scaffold: false,
      );
    });
  }

  testWidgets('complaints', (tester) async {
    final search = TextEditingController();
    addTearDown(search.dispose);
    final now = DateTime.utc(2026, 11, 25, 12);
    String tr(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;
    await kitRender(
      tester,
      'stu_complaints',
      () => AppAreaScope(
        area: AppArea.chat,
        child: BasePage(
          useWebCard: false,
          width: AppWidth.content,
          appBar: AppHeader(title: tr('الدعم والشكاوى', 'Help and complaints')),
          child: ComplaintsHubView(
            segment: HubSegment.mine,
            showToResolve: false,
            mine: [
              HubRow(source: HubSource.platform, id: 41, ref: 'C-000041', title: tr('الفيديو يوقف في درس الدوال', 'The video stops in the functions lesson'),
                  snippet: tr('رد فريق الفهيم: جرّب تحدّث التطبيق', 'The team replied: try updating the app'), status: HubStatus.inProgress,
                  createdAt: now.subtract(const Duration(days: 1)), updatedAt: now.subtract(const Duration(hours: 2)), unread: true, replies: 2),
              HubRow(source: HubSource.platform, id: 38, ref: 'C-000038', title: tr('ما وصلني إيصال الدفع', "I didn't get the payment receipt"),
                  status: HubStatus.open, createdAt: now.subtract(const Duration(days: 3)), updatedAt: now.subtract(const Duration(days: 3))),
              HubRow(source: HubSource.platform, id: 30, ref: 'C-000030', title: tr('الصوت مقطّع في الحصة', 'The sound cuts out in class'),
                  status: HubStatus.resolved, createdAt: now.subtract(const Duration(days: 23)), updatedAt: now.subtract(const Duration(days: 21)), replies: 3),
            ],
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
            student: true,
          ),
        ),
      ),
      storage: storage,
      modes: const [false],
      scaffold: false,
    );
  });

  testWidgets('new complaint', (tester) async {
    mockRequestPlugins();
    final api = FakeApi(const {}, latency: Duration.zero, fallback: (_) => <String, dynamic>{})..install();
    addTearDown(api.uninstall);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    await kitRender(
      tester,
      'stu_new_complaint',
      () => MultiProvider(
        providers: [
          ChangeNotifierProvider<MyAuthProvider>.value(value: auth),
          ChangeNotifierProvider<ComplaintProvider>(create: (_) => ComplaintProvider()),
        ],
        child: const NewComplaintScreen(formOnly: true),
      ),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
      scaffold: false,
    );
  });

  testWidgets('assistant fresh', (tester) async {
    mockRequestPlugins();
    final api = FakeApi(const {}, latency: Duration.zero, fallback: (_) => <String, dynamic>{'items': <dynamic>[]})..install();
    addTearDown(api.uninstall);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    await kitRender(
      tester,
      'stu_assistant_fresh',
      () => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: const RagChatScreen(app: true, resumeLatest: false)),
      storage: storage,
      modes: const [false],
      scaffold: false,
    );
  });
}
