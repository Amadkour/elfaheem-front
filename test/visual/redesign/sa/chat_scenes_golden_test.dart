// VISUAL review renders of the other messages scenes (Arabic, light, 390x844 and 1360x900): the student's New message
// sheet (058), block sheet (059) and announcements thread (060), then the teacher's (Tea2Chat) and the parent's
// (Pa2Shared) list and open chat. Compared by eye with D:/platform/redesign-ref/ref/{student,teacher,parent}/. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/chat_scenes_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_api.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_models.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_sheets.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';
import 'stu_chat_golden_test.dart' show stuChats;

Map<String, dynamic> _person(int id, String name, String role, String line, {String state = 'direct', int? conv}) => {
      'user': {'id': id, 'name': name, 'role': role},
      'course': {'id': 3, 'name': line},
      'relation': 'teacher',
      'reach': {'state': state, if (conv != null) 'conversation_id': conv},
    };

Map<String, dynamic> _msg(int id, int sender, String name, String body, String at, {List<Map<String, dynamic>> files = const [], int conv = 1}) => {
      'id': id,
      'conversation_id': conv,
      'kind': 'text',
      'body': body,
      'sender_id': sender,
      'sender': {'id': sender, 'name': name},
      'created_at': at,
      'attachments': files,
    };

FakeApi _api(Map<String, dynamic> chats) {
  final items = (chats['items'] as List).cast<Map<String, dynamic>>();
  final conv2 = {...items[1], 'announce_only': true, 'private_reply': true};
  return FakeApi({
    'GET /api/v1/chat/conversations': (_) => chats,
    'GET /api/v1/chat/conversations/1': (_) => items.first,
    'GET /api/v1/chat/conversations/2': (_) => conv2,
    'GET /api/v1/chat/conversations/1/messages': (_) => {
          'items': [
            _msg(11, 7, 'فيصل', 'أستاذ، ما فهمت خطوة تحويل اللوغاريتم في السؤال ٣ من الواجب', _day(0, '02:12:00')),
            _msg(12, 9, 'أ. ماجد الشهري', 'ولا يهمك يا فيصل، كتبت لك الحل خطوة بخطوة', _day(0, '02:20:00')),
            _msg(14, 7, 'فيصل', 'وضحت الحين، الله يعطيك العافية', _day(0, '02:30:00')),
          ],
          'has_more': false,
        },
    'GET /api/v1/chat/conversations/2/messages': (_) => {
          'items': [
            _msg(21, 9, 'أ. ماجد الشهري', 'حصة الخميس تبدأ ٧:٣٠ م بالضبط، جهّز الآلة الحاسبة', _day(-1, '09:10:00'), conv: 2),
            _msg(22, 9, 'أ. ماجد الشهري', 'تمارين صفحة ٢٨ من ١ إلى ٦، سلّمها قبل الثلاثاء', _day(0, '05:15:00'), conv: 2),
            _msg(23, 9, 'أ. ماجد الشهري', 'ملخص الدوال الأسية', _day(0, '05:18:00'), conv: 2, files: [
              {'id': 6, 'name': 'ملخص الدوال الأسية', 'mime': 'application/pdf', 'ext': 'pdf', 'size': 1048576, 'image': false}
            ]),
            _msg(24, 7, 'فيصل', 'أستاذ، أقدر أسلّم التمرين ٦ بكرة؟', _day(0, '05:25:00'), conv: 2),
          ],
          'has_more': false,
        },
    'GET /api/v1/chat/people': (_) => {
          'recent': [],
          'suggested': [
            _person(9, 'أ. ماجد الشهري', 'teacher', 'الرياضيات', conv: 1, state: 'thread'),
            _person(11, 'أ. فهد المطيري', 'teacher', 'الفيزياء', conv: 3, state: 'thread'),
            _person(12, 'أ. ماهر السبيعي', 'teacher', 'الكيمياء', state: 'chat'),
          ],
          'results': [],
          'requests_left': 5,
          'requests_per_day': 5,
          'requests_on': true,
        },
  }, latency: Duration.zero, fallback: (_) => <String, dynamic>{});
}

Future<void> _scene(WidgetTester tester, StorageService storage, String name, String role, {Future<void> Function(WidgetTester t)? act}) async {
  mockRequestPlugins();
  await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': role});
  final api = _api(stuChats());
  api.install();
  addTearDown(api.uninstall);
  final auth = MyAuthProvider(storage: storage)..loadCachedUser();
  await kitRender(
    tester,
    name,
    () => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: const ChatHomePage()),
    storage: storage,
    modes: const [false],
    langs: const ['ar'],
    scaffold: false,
    grow: false,
    root: true,
    act: act,
  );
  await tester.pump(const Duration(minutes: 2));
}

Future<void> _openFirst(WidgetTester t, [int index = 0]) async {
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(find.byType(ChatConversationTile).at(index));
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
}

/// [days] from today at a wall clock, so "today" and "yesterday" read as they do for a person.
String _day(int days, String clock) =>
    '${DateTime.now().toUtc().add(Duration(days: days)).toIso8601String().substring(0, 10)}T$clock';

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('student new message sheet', (t) async {
    await _scene(t, storage, 'chat_sc_new', 'student', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const ValueKey('chat.hero.new')));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
    });
  });

  testWidgets('student block sheet', (t) async {
    await _scene(t, storage, 'chat_sc_block', 'student', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      final ctx = t.element(find.byType(ChatHomePage));
      showAppSheet<void>(
        ctx,
        (_) => const ChatBlockSheet(
          user: ChatPerson(id: 31, name: 'سلطان المطيري', role: 'student'),
          preloaded: ChatBlockOptions(['person'], [], []),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
    });
  });

  testWidgets('student announcements thread', (t) async {
    await _scene(t, storage, 'chat_sc_ann', 'student', act: (t) => _openFirst(t, 1));
  });

  testWidgets('teacher chat list', (t) async {
    await _scene(t, storage, 'chat_sc_teacher_list', 'teacher');
  });

  testWidgets('teacher chat thread', (t) async {
    await _scene(t, storage, 'chat_sc_teacher_thread', 'teacher', act: _openFirst);
  });

  testWidgets('parent chat list', (t) async {
    await _scene(t, storage, 'chat_sc_parent_list', 'parent');
  });

  testWidgets('parent chat thread', (t) async {
    await _scene(t, storage, 'chat_sc_parent_thread', 'parent', act: _openFirst);
  });
}
