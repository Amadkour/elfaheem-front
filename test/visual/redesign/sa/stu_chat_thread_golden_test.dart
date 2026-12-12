// VISUAL review renders of the student's open chat (Stu1Comm pane=thread): 390x844 and 1360x900, ar / en, light.
// Compared by eye with D:/platform/redesign-ref/ref/student/057_Stu1Comm_pane-thread-screen-chat.{phone,web}.png. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_chat_thread_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';
import 'stu_chat_golden_test.dart' show stuChats;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

Map<String, dynamic> _msg(int id, int sender, String body, String at, {Map<String, dynamic>? reply, List<Map<String, dynamic>> files = const []}) => {
      'id': id,
      'conversation_id': 1,
      'kind': 'text',
      'body': body,
      'sender_id': sender,
      'sender': {'id': sender, 'name': sender == 7 ? 'فيصل' : _t('أ. ماجد الشهري', 'Mr. Majed Al-Shehri')},
      'created_at': at,
      'attachments': files,
      'reply_to': ?reply,
    };

/// [days] from today at a wall clock, so "today" and "yesterday" read as they do for a person.
String _day(int days, String clock) =>
    '${DateTime.now().toUtc().add(Duration(days: days)).toIso8601String().substring(0, 10)}T$clock';

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('student chat thread', (tester) async {
    mockRequestPlugins();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
    final chats = stuChats();
    final first = (chats['items'] as List).first as Map<String, dynamic>;
    final api = FakeApi({
      'GET /api/v1/chat/conversations': (_) => chats,
      'GET /api/v1/chat/conversations/1': (_) => first,
      'GET /api/v1/chat/conversations/1/messages': (_) => {
            'items': [
              _msg(11, 7, _t('أستاذ، ما فهمت خطوة تحويل اللوغاريتم في السؤال ٣ من الواجب', 'Sir, I did not get the logarithm step in question 3'), _day(0, '02:12:00')),
              _msg(12, 9, _t('ولا يهمك يا فيصل، كتبت لك الحل خطوة بخطوة', 'No worries Faisal, I wrote the solution step by step'), _day(0, '02:20:00'),
                  reply: {'id': 11, 'kind': 'text', 'body': _t('ما فهمت خطوة تحويل اللوغاريتم في السؤال ٣', 'I did not get the logarithm step in question 3'), 'sender_id': 7, 'sender_name': 'فيصل'}),
              _msg(13, 9, _t('حل تمارين صفحة ٢٨', 'Solutions page 28'), _day(0, '02:21:00'),
                  files: [
                    {'id': 5, 'name': _t('حل تمارين صفحة ٢٨', 'Solutions page 28'), 'mime': 'application/pdf', 'ext': 'pdf', 'size': 2097152, 'image': false}
                  ]),
              _msg(14, 7, _t('وضحت الحين، الله يعطيك العافية', 'Clear now, thank you'), _day(0, '02:30:00')),
            ],
            'has_more': false,
          },
    }, latency: Duration.zero, fallback: (_) => <String, dynamic>{});
    api.install();
    addTearDown(api.uninstall);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    await kitRender(
      tester,
      'stu_chat_thread',
      () => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: const ChatHomePage()),
      storage: storage,
      modes: const [false],
      scaffold: false,
      grow: false,
      root: true,
      act: (t) async {
        await t.pump(const Duration(milliseconds: 300));
        final tile = find.byType(ChatConversationTile).first;
        await t.tap(tile);
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
      },
    );
    await tester.pump(const Duration(minutes: 2));
  });
}
