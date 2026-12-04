// VISUAL review renders of the student's messages (Stu1Comm chat): 390x844 and 1360x900, Arabic and English, light,
// CAST demo data (Faisal's teachers, the maths announcements, his father, the support team). Compared by eye with
// D:/platform/redesign-ref/ref/student/056_Stu1Comm_screen-chat.{phone,web}.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_chat_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

Map<String, dynamic> stuChats() {
  Map<String, dynamic> c(int id, int peer, String name, String role, String body, String at,
          {int unread = 0, bool online = false, bool mine = false}) =>
      {
        'id': id,
        'kind': 'direct',
        'peer': {'id': peer, 'name': name, 'role': role},
        'online': online,
        'unread': unread,
        'pinned': false,
        'last_message': {
          'id': id * 10,
          'kind': 'text',
          'body': body,
          'sender_id': mine ? 7 : peer,
          'sender_name': mine ? 'فيصل' : name,
          'created_at': at,
        },
        'last_message_at': at,
      };
  return {
    'items': [
      c(1, 9, _t('أ. ماجد الشهري', 'Mr. Majed Al-Shehri'), 'teacher', _t('وضحت الحين، الله يعطيك العافية', 'Clear now, thank you'),
          '2026-11-25T13:30:00', online: true, mine: true),
      c(2, 9, _t('إعلانات أ. ماجد', "Mr. Majed's announcements"), 'teacher', _t('الواجب: صفحة ٢٨ قبل الثلاثاء', 'Homework: page 28 before Tuesday'),
          '2026-11-25T13:18:00', unread: 2),
      c(3, 11, _t('أ. فهد المطيري', 'Mr. Fahad Al-Mutairi'), 'teacher', _t('صححت واجب قوانين نيوتن، شغلك حلو', "I marked the Newton's laws homework, nice work"),
          '2026-11-24T18:00:00', unread: 1),
      c(4, 30, _t('عبدالله العنزي', 'Abdullah Al-Anazi'), 'parent', _t('لا تتأخر الليلة يا فيصل', "Don't be late tonight, Faisal"),
          '2026-11-24T15:00:00'),
      c(5, 31, _t('سلطان المطيري', 'Sultan Al-Mutairi'), 'student', _t('تمام، نتقابل في الاجتماع الخميس', "OK, see you at Thursday's meeting"),
          '2026-11-22T15:00:00'),
    ],
    'has_more': false,
    'total': 5,
    'filters': {'roles': ['teacher', 'parent'], 'courses': const []},
    'requests': {'count': 1},
  };
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('student chat', (tester) async {
    mockRequestPlugins();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
    final api = FakeApi({'GET /api/v1/chat/conversations': (_) => stuChats()}, latency: Duration.zero, fallback: (_) => <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    await kitRender(
      tester,
      'stu_chat',
      () => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: const ChatHomePage()),
      storage: storage,
      modes: const [false],
      scaffold: false,
      grow: false,
    );
    await tester.pump(const Duration(minutes: 2));
  });
}
