// VISUAL review renders of the student's inbox and notifications (Stu1Comm 061 / 062), the support page (063 / 064)
// and the assistant (065 - 067), over the fake backend, at 390x844 and 1360x900. Compared by eye with
// D:/platform/redesign-ref/ref/student/061_* … 067_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_comm_golden_test.dart --update-goldens [--plain-name inbox]
@Tags(['visual'])
library;

import 'package:flutter_education_app/config/storage_service.dart';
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
}
