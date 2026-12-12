// VISUAL review renders of the sweep-te2 conversions: the kit dialog panel (AppAlertDialog: update, device blocked,
// a confirm, a choice), the student's exams of an organization, and the offline strips. 390 and 1360, ar / en, light.
// Not a CI suite.
//
//   flutter test test/visual/redesign/sweep_te2_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart' show ChatOfflineStrip;
import 'package:flutter_education_app/features/org/org_my_exams.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/redesign/a1_fakes.dart';
import 'kit_golden_harness.dart';

Map<String, dynamic> _exam(int id, String course, int addDays, {String kind = 'final'}) {
  final s = DateTime.now().toUtc().add(Duration(days: addDays));
  String iso(DateTime d) => d.toIso8601String().replaceAll('Z', '');
  return {
    'id': id, 'org_id': 1, 'course_id': id, 'kind': kind, 'role': 'student',
    'starts_at': iso(s), 'ends_at': iso(s.add(const Duration(hours: 2))),
    'course': {'name_ar': course, 'name_en': course},
    'organization': {'name_ar': 'كلية الحاسبات', 'name_en': 'Faculty of Computing'},
    'rooms': [{'id': 1, 'name': 'قاعة 3'}], 'invigilators': [{'name': 'أحمد علي'}], 'my_room_id': 1,
  };
}

void main() {
  Future<void> render(WidgetTester t, String name, Widget Function() page, {Map<String, FakeHandler> routes = const {}}) async {
    await kitGoldenSetUp();
    final storage = await a1SignIn(role: 'student');
    mockRequestPlugins();
    final fake = FakeApi({...a1Routes(), ...routes}, latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(t, 'te2_$name', page, storage: storage, modes: const [false], scaffold: false, root: true, act: (t) async {
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });
    // ignore: avoid_print
    if (fake.unmatched.isNotEmpty) print("UNMATCHED ${fake.unmatched}");
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('dialogs', (t) => render(t, 'dialogs', () => Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [
          AppAlertDialog(
            icon: Icons.system_update_rounded,
            title: const Text('تحديث مطلوب'),
            content: const Text('يلزم تحديث التطبيق إلى الإصدار الأحدث للمتابعة.'),
            actions: [FilledButton(onPressed: () {}, child: const Text('تحديث'))],
          ),
          AppAlertDialog(
            icon: Icons.phonelink_lock_rounded,
            danger: true,
            title: const Text('هذا الجهاز غير مسموح'),
            content: const Text('حسابك مرتبط بجهاز آخر. يمكنك إرسال طلب لتغيير الجهاز.'),
            actions: [TextButton(onPressed: () {}, child: const Text('إغلاق')), FilledButton(onPressed: () {}, child: const Text('إرسال الطلب'))],
          ),
          AppAlertDialog(
            title: const Text('Unsaved changes'),
            content: const Text('Your draft stays on this device.'),
            actions: [TextButton(onPressed: () {}, child: const Text('Stay')), FilledButton(onPressed: () {}, child: const Text('Save and leave'))],
          ),
        ]),
      )));
  testWidgets('my exams', (t) => render(t, 'my_exams', () => const MyExamsScreen(orgId: 1), routes: {
        'GET /api/v1/org/public/me/exams': (_) => {
              'items': [_exam(1, 'قواعد البيانات', 1), _exam(2, 'Algorithms', 1, kind: 'midterm'), _exam(3, 'الفيزياء', 6)],
            },
      }));
  testWidgets('offline strip', (t) => render(t, 'offline_strip', () => const Scaffold(body: Column(children: [ChatOfflineStrip()]))));
}
