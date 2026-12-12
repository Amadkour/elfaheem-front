// VISUAL review renders of the student's assistant (Stu1Comm assistant 065 / 066 / 067), at 390x844 and 1360x900:
// a conversation (065), the fresh chat (066, in stu_comm_golden_test.dart), the chats sheet (067) and an answer that is
// still being written. Compared by eye with D:/platform/redesign-ref/ref/student/065_* … 067_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_assistant_golden_test.dart --update-goldens [--plain-name convo]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/rag/chat/rag_student_chat.dart';
import 'package:flutter_education_app/features/rag/rag_chat.dart';
import 'package:flutter_education_app/features/rag/rag_chat_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

String _ago(Duration d) => DateTime.now().toUtc().subtract(d).toIso8601String();

Map<String, dynamic> _first() => {
      'id': 1,
      'state': 'done',
      'question': 'متى اختبار الرياضيات الجاي؟ وكم درس باقي لي قبله؟',
      'found': true,
      'generator': 'llm:qwen',
      'answer': 'اختبارك الجاي **اختبار الوحدة الثانية** يوم **الخميس ٢٦ نوفمبر** الساعة ٧ المساء[1]، وقبله باقي لك **٣ دروس**: الدوال اللوغاريتمية (وصلتَ فيها ٥٠٪)، وخصائص اللوغاريتمات، وحل المعادلات الأسية.[2]\n\nنصيحتي: أكمل الدرس ٨ اليوم، ليُفتح لك الدرس ٩ فتلحق بالمراجعة.',
      'citations': [
        {'n': 1, 'document_id': 3, 'title': 'جدولي', 'section': '', 'quote': ''},
        {'n': 2, 'document_id': 4, 'title': 'الرياضيات ٢ ث', 'section': 'الدروس', 'quote': ''},
      ],
      'tool': {'name': 'my_schedule', 'data': <String, dynamic>{}},
      'actions': [
        {'page_id': 'home.student/my_courses', 'label': {'ar': 'أكمل الدرس ٨', 'en': 'Continue lesson 8'}},
        {'page_id': 'calendar', 'label': {'ar': 'افتح جدولي', 'en': 'Open my schedule'}},
      ],
      'created_at': _ago(const Duration(minutes: 5)),
    };

Map<String, dynamic> _second({bool done = true}) => {
      'id': 2,
      'state': done ? 'done' : 'running',
      'stage': 'write',
      'question': 'اشرح لي خصائص اللوغاريتمات باختصار',
      'found': true,
      'generator': 'llm:qwen',
      'answer': done ? 'أهم ثلاث خصائص تحتاجها:\n1. لوغاريتم الضرب = مجموع اللوغاريتمات: log(xy) = log x + log y\n2. لوغاريتم القسمة = الفرق بينهما' : '',
      'answer_partial': done ? null : 'أهم ثلاث خصائص تحتاجها:\n1. لوغاريتم الضرب = مجموع اللوغاريتمات: log(xy) = log x + log y\n2. لوغاريتم القسمة = الفرق بينهما',
      'citations': done
          ? [
              {'n': 1, 'document_id': 4, 'title': 'الرياضيات ٢ ث', 'section': 'الدروس', 'quote': ''},
            ]
          : <dynamic>[],
      'created_at': _ago(const Duration(minutes: 2)),
    };

Map<String, FakeHandler> _routes() => {
      'GET /api/v1/rag/conversations': (_) => {
            'retention_days': 0,
            'items': [
              {'id': 1, 'title': 'متى اختبار الرياضيات الجاي؟', 'turns': 2, 'last_at': _ago(const Duration(minutes: 1))},
              {'id': 2, 'title': 'اشرح لي قانون نيوتن الثاني', 'turns': 3, 'last_at': _ago(const Duration(days: 1))},
              {'id': 3, 'title': 'كيف أستخدم نقاطي في المتجر؟', 'turns': 1, 'last_at': _ago(const Duration(days: 3))},
              {'id': 4, 'title': 'رتّب لي جدول مذاكرة للقدرات', 'turns': 4, 'last_at': _ago(const Duration(days: 12))},
              {'id': 5, 'title': 'ما الفرق بين الدرس والحصة؟', 'turns': 2, 'last_at': _ago(const Duration(days: 16))},
              {'id': 6, 'title': 'ساعدني في واجب الكيمياء', 'turns': 5, 'last_at': _ago(const Duration(days: 22))},
            ],
          },
      'GET /api/v1/rag/conversations/1/messages': (_) => {'items': [_first(), _second()], 'has_more': false},
      'GET /api/v1/rag/starters': (_) => {
            'questions': ['ما الذي عندي اليوم؟', 'اشرح لي آخر درس', 'اختبرني في الدوال', 'كيف أرفع مستواي؟'],
          },
    };

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    await storage.saveUser({'id': 7, 'name': 'فيصل العنزي', 'gmail': 'faisal@example.com', 'role': 'student'});
  });

  Future<void> scene(WidgetTester tester, String name, {Future<void> Function(WidgetTester)? act, bool root = false}) async {
    mockRequestPlugins();
    final api = FakeApi(_routes(), latency: Duration.zero, fallback: (_) => <String, dynamic>{'items': <dynamic>[]})..install();
    addTearDown(api.uninstall);
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    await kitRender(
      tester,
      name,
      () => ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: const RagChatScreen(app: true)),
      storage: storage,
      modes: const [false],
      langs: const ['ar', 'en'],
      scaffold: false,
      grow: true,
      act: act,
      root: root,
    );
  }

  testWidgets('convo', (t) => scene(t, 'stu_assistant_convo'));

  testWidgets('chats sheet', (t) => scene(t, 'stu_assistant_chats', root: true, act: (tester) async {
        final view = tester.state<RagChatViewState>(find.byType(RagChatView));
        // not awaited: the sheet stays open for the capture
        view.showSessions();
      }));

  testWidgets('writing', (tester) async {
    final auth = MyAuthProvider(storage: storage)..loadCachedUser();
    mockRequestPlugins();
    final api = FakeApi(const {}, latency: Duration.zero, fallback: (_) => <String, dynamic>{})..install();
    addTearDown(api.uninstall);
    await kitRender(
      tester,
      'stu_assistant_writing',
      () => ChangeNotifierProvider<MyAuthProvider>.value(
        value: auth,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: ListView(children: [RagStudentAnswer(answer: RagAnswer.fromJson(_second(done: false)))]),
        ),
      ),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
      grow: false,
    );
  });
}
