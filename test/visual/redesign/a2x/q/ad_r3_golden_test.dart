// VISUAL review renders of the admin pages no other render covered (subscriptions list, teacher specialties,
// self-learning admin, RAG console) and of the dialogs / tiles the sweep "ad" moved onto the kit (confirm, askText,
// the send-message picker): 390x844 and 1100x900, Arabic, light, over FakeApi. Compared by eye. Not a CI suite.
//
//   flutter test test/visual/redesign/a2x/q/ad_r3_golden_test.dart --update-goldens [--plain-name confirm]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart';
import 'package:flutter_education_app/features/admin/admin_organizations_page.dart';
import 'package:flutter_education_app/features/admin/admin_send_message_page.dart';
import 'package:flutter_education_app/features/admin/admin_subscriptions_page.dart';
import 'package:flutter_education_app/features/rag/rag_admin_console.dart';
import 'package:flutter_education_app/features/self_learning/admin/sl_admin_page.dart';
import 'package:flutter_education_app/features/teachers/teacher_specialties_admin.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_api.dart';
import '../../../../support/redesign/a1_fakes.dart';
import '../../kit_golden_harness.dart';

/// A page with one button; [onOpen] runs when it is tapped (opens the dialog under review).
class _Opener extends StatelessWidget {
  final Future<void> Function(BuildContext context) onOpen;
  const _Opener(this.onOpen);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ElevatedButton(key: const ValueKey('open'), onPressed: () => onOpen(context), child: const Text('open')),
        ),
      );
}

void main() {
  Future<void> render(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    Future<void> Function(WidgetTester tester)? act,
    bool root = false,
  }) async {
    final storage = await kitGoldenSetUp();
    await a1SignIn();
    mockRequestPlugins();
    final fake = FakeApi(a1Routes(), latency: const Duration(milliseconds: 10))..install();
    addTearDown(fake.uninstall);
    await kitRender(tester, 'q/ad_r3_$name', build,
        storage: storage, modes: const [false], langs: const ['ar'], grow: false, scaffold: false, act: act, root: root);
  }

  Future<void> tapOpen(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('open')));
  }

  testWidgets('ad subscriptions', (t) => render(t, 'subscriptions', () => const AdminSubscriptionsPage()));
  testWidgets('ad specialties', (t) => render(t, 'specialties', () => const TeacherSpecialtiesPage()));
  testWidgets('ad self learning', (t) => render(t, 'sl_admin', () => const SlAdminPage()));
  testWidgets('ad org admins', (t) => render(t, 'org_admins', () => const AdminOrgAdminsPage()));
  testWidgets('ad rag console', (t) => render(t, 'rag_console', () => const RagAdminConsole()));

  testWidgets(
      'ad confirm',
      (t) => render(
            t,
            'confirm',
            () => _Opener((c) async {
              await confirm(c, message: 'حذف هذا العنصر نهائيًا؟', danger: true);
            }),
            act: tapOpen,
            root: true,
          ));
  testWidgets(
      'ad ask text',
      (t) => render(
            t,
            'ask_text',
            () => _Opener((c) async {
              await askText(c, title: 'سبب الرفض', hint: 'اكتب السبب');
            }),
            act: tapOpen,
            root: true,
          ));
  testWidgets(
      'ad send message picker',
      (t) => render(
            t,
            'send_message_picker',
            () => const AdminSendMessagePage(),
            act: (t) async {
              // audience "one student" then open the picker: the first picker tile on the page
              final teacher = find.text('معلم واحد');
              if (teacher.evaluate().isNotEmpty) await t.tap(teacher.first);
              await t.pump(const Duration(milliseconds: 300));
            },
            root: true,
          ));
}
