// Review renders of the parent's More, link, booking, payments and the child-account pages (Pa2More, Pa2Pay, Pa2Gate
// contact / done&kid=new) with the CAST family, 390x844 and 1360x900, next to
// D:/platform/redesign-ref/ref/parent/019_* … 024_*, 035_*, 037_*. Not a CI suite.
//
//   flutter test test/visual/redesign/pa/pa_more_golden_test.dart --update-goldens [--plain-name book]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart';
import 'package:flutter_education_app/features/parent/pa_kit.dart';
import 'package:flutter_education_app/features/parent/parent_dashboard_screen.dart';
import 'package:flutter_education_app/features/parent/parent_link_providers.dart';
import 'package:flutter_education_app/features/parent/parent_link_screen.dart';
import 'package:flutter_education_app/features/parent/pay/pa_book_page.dart';
import 'package:flutter_education_app/features/parent/pay/pa_payments_page.dart';
import 'package:flutter_education_app/features/parent/signup/pa_add_child_page.dart';
import 'package:flutter_education_app/features/parent/signup/pa_child_api.dart';
import 'package:flutter_education_app/features/parent/signup/pa_child_code_page.dart';
import 'package:flutter_education_app/features/parent/signup/pa_join_child_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/pa_fakes.dart';
import '../kit_golden_harness.dart';
import 'pa_golden_harness.dart';

Future<void> _tab(WidgetTester t, String ar, String en) async {
  // the tab in the sidebar (wide; a phone taps the last match, the bottom bar): the home has the same words on its cards
  final side = find.byKey(const ValueKey('app.shell.side'));
  final inBar = side.evaluate().isEmpty
      ? find.byKey(const ValueKey('none'))
      : (find.descendant(of: side, matching: find.text(ar)).evaluate().isNotEmpty
          ? find.descendant(of: side, matching: find.text(ar))
          : find.descendant(of: side, matching: find.text(en)));
  final f = inBar.evaluate().isNotEmpty ? inBar : (find.text(ar).evaluate().isNotEmpty ? find.text(ar) : find.text(en));
  await t.tap(f.last, warnIfMissed: false);
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  if (side.evaluate().isEmpty) {
    // a phone: the bar's last slot opens the sheet of the other tabs; the tab is in that sheet
    final bar = find.byKey(const ValueKey('app.shell.bottom'));
    final all = find.text(ar).evaluate().isNotEmpty ? find.text(ar) : find.text(en);
    final inBarCount = find.descendant(of: bar, matching: all).evaluate().length;
    if (all.evaluate().length > inBarCount) {
      await t.tap(all.last, warnIfMissed: false);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
  }
}

Map<String, dynamic> _row(int id, String course, double amount, String status, int days) => {
      'id': id, 'course_id': id, 'course_name': course, 'amount': amount, 'currency': 'EGP', 'status': status, 'method': 'card',
      'paid_at': status == 'pending' ? null : DateTime.utc(2026, 11, 26).subtract(Duration(days: days)).toIso8601String(),
      'created_at': DateTime.utc(2026, 11, 26).subtract(Duration(days: days)).toIso8601String(),
      'has_invoice': status != 'pending', 'invoice_number': status == 'pending' ? null : 'INV-2026-$id',
    };

/// Each CAST child's payments (Pa2Pay's seven invoices), the status filter on the server.
Map<String, FakeHandler> _payments() {
  final rows = {
    paFaisal: [_row(1191, 'الفيزياء ١، فردي عن بعد', 449, 'completed', 6), _row(1150, 'الكيمياء ١، مجموعة حضوري', 299, 'completed', 42)],
    paReem: [_row(1184, 'الإنجليزي، مجموعة عن بعد', 199, 'completed', 11), _row(1169, 'العلوم، مجموعة حضوري', 299, 'pending', 25), _row(1140, 'الرياضيات، مجموعة عن بعد', 199, 'refunded', 60)],
    paSara: [_row(1172, 'القرآن الكريم، مجموعة عن بعد', 199, 'completed', 24), _row(1131, 'لغتي، مجموعة عن بعد', 149, 'completed', 70)],
  };
  return {
    for (final e in rows.entries) ...{
      'GET /api/v1/parent/children/${e.key}/payments': (o) {
        final st = o.uri.queryParameters['status'];
        final items = [for (final r in e.value) if (st == null || st.isEmpty || r['status'] == st) r];
        return {
          'items': items, 'total': items.length,
          // optional (need_conf2.md)
          'subscriptions': [
            if (e.key == paReem) {'course_id': 3, 'course_name': 'الإنجليزي', 'ends_at': DateTime.now().toUtc().add(const Duration(days: 5, hours: 2)).toIso8601String()},
            if (e.key == paFaisal) {'course_id': 9, 'course_name': 'الفيزياء ١، فردي', 'ends_at': DateTime.now().toUtc().add(const Duration(days: 27, hours: 2)).toIso8601String()},
          ],
          'methods': [{'key': 'card', 'label': 'بطاقة بنكية'}, {'key': 'wallet', 'label': 'محفظة إلكترونية'}, {'key': 'bank_transfer', 'label': 'تحويل بنكي'}],
          'account_fee': {'amount': 49, 'currency': 'EGP', 'paid_at': '2026-09-10T09:00:00Z'},
        };
      },
    },
    'GET /api/v1/parent/children/$paFaisal/payments/1191/invoice': (_) => {
          'invoice_number': 'INV-2026-1191', 'payment_id': 1191, 'status': 'completed', 'issued_at': '2026-11-20T12:00:00',
          'currency': 'EGP', 'seller': {'country': 'SA', 'tax_number': '300000000000003'},
          'student': {'id': paFaisal, 'name': 'فيصل العنزي'}, 'billed_to': {'id': 3, 'name': 'أحمد العنزي'},
          'course': {'id': 1191, 'name': 'الفيزياء ١، فردي عن بعد'}, 'method': 'mada',
          'items': [{'key': 'course', 'label': 'الفيزياء ١، فردي عن بعد', 'plan': 'monthly', 'amount': 390.43}],
          'subtotal': 390.43, 'vat': [{'label': 'ضريبة القيمة المضافة ١٥٪', 'percent': 15.0, 'amount': 58.57}],
          'total': 449.0, 'total_label': '449 ج.م',
        },
  };
}

Widget _link() => ChangeNotifierProvider(create: (_) => ParentLinkProvider()..loadAll(), child: const ParentLinkPage());

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  testWidgets('pa more', (t) => paRender(t, 'more', () => const ParentDashboardScreen(), storage: storage, act: (t) => _tab(t, 'المزيد', 'More')));
  // the tab itself: the child chips are the shell's (the band on a phone, the top bar on a wide window)
  testWidgets('pa link tab', (t) => paRender(t, 'link_tab', () => const ParentDashboardScreen(), storage: storage, langs: const ['ar'], act: (t) async {
        if (find.byKey(const ValueKey('app.shell.side')).evaluate().isEmpty) await _tab(t, 'المزيد', 'More');
        await _tab(t, 'ربط ابن', 'Link a child');
      }));
  testWidgets('pa link', (t) => paRender(t, 'link', _link, storage: storage, pushed: true));
  testWidgets('pa link advanced', (t) => paRender(t, 'link_adv', _link, storage: storage, pushed: true, langs: const ['ar'],
      api: paApi(extra: {
        'GET /api/v1/parent/link/config': (_) => {
              'mode': 'advanced',
              'fields': [
                {'key': 'full_name', 'type': 'text', 'label_ar': 'اسم الطالب الرباعي', 'label_en': 'Full name', 'required': true},
                {'key': 'birth', 'type': 'date', 'label_ar': 'تاريخ الميلاد', 'label_en': 'Date of birth', 'required': true},
                {'key': 'phone', 'type': 'phone', 'label_ar': 'جوال الطالب', 'label_en': 'Phone'},
                {'key': 'relation', 'type': 'select', 'label_ar': 'صلتك بالطالب', 'label_en': 'Your relation', 'required': true, 'options': ['father', 'mother', 'guardian']},
              ],
              'documents': [
                {'key': 'id_doc', 'label_ar': 'إثبات الولاية', 'label_en': 'Proof of guardianship', 'required': true},
              ],
            },
      })));
  testWidgets('pa book', (t) => paRender(t, 'book', () => const ParentBookPage(childId: paReem), storage: storage, pushed: true,
      api: paApi(extra: {
        'GET /api/v1/booking/subjects': (_) => {
              'grade_id': 1, 'price_period': 'month',
              'items': [
                {'subject_id': 101, 'taken': false, 'teachers': 4, 'from_price': 250.0, 'currency': 'EGP'},
                {'subject_id': 102, 'taken': true, 'teachers': 2, 'from_price': 250.0, 'currency': 'EGP'},
                {'subject_id': 104, 'taken': false, 'teachers': 3, 'from_price': 199.0, 'currency': 'EGP'},
              ],
            },
        'GET /api/v1/booking/options': (_) => {
              'subject': {'id': 104, 'name_ar': 'الدراسات الاجتماعية', 'name_en': 'Social studies'},
              'class_minutes': 50, 'group_size': {'min': 5, 'max': 10}, 'currency': 'EGP', 'price_period': 'month',
              'modes': [{'key': 'remote', 'available': true}, {'key': 'in_person', 'available': false, 'reason': 'no_centre_here'}],
              'kinds': [{'key': 'group', 'available': true, 'prices': {'remote': 199}}, {'key': 'individual', 'available': true, 'prices': {'remote': 449}}],
            },
      }),
      act: (t) => paTap(t, const ValueKey('pa.book.subject.104'))));
  testWidgets('pa payments', (t) => paRender(t, 'payments', () => ChangeNotifierProvider(
        create: (_) => PaKids()
          ..setKids(const [
            PaKid(id: paReem, name: 'ريم العنزي', status: 'on_track'),
            PaKid(id: paFaisal, name: 'فيصل العنزي', status: 'watch'),
            PaKid(id: paSara, name: 'سارة العنزي', status: 'quiet'),
          ]),
        child: const ParentPaymentsPage(),
      ), storage: storage, pushed: true, api: paApi(extra: _payments())));
  testWidgets('pa invoice sheet', (t) => paRender(t, 'invoice_sheet', () => const PaInvoicePage(childId: paFaisal, paymentId: 1191, sheet: true),
      storage: storage, pushed: true, api: paApi(extra: _payments())));
  testWidgets('pa invoice', (t) => paRender(t, 'invoice', () => SingleChildScrollView(child: PaReceiptSheet(payment: PaPayment.tryParse({
        'id': 1191, 'amount': 449, 'status': 'completed', 'payment_method': 'mada', 'transaction_id': 'TX-88213', 'meta_data': {'currency': 'EGP'},
        'paid_at': '2026-11-20T15:00:00Z', 'course_id': 1,
      })!)), storage: storage, pushed: true, langs: const ['ar']));
  testWidgets('pa join child', (t) => paRender(t, 'join_child', () => const SingleChildScrollView(
        padding: EdgeInsets.all(16), child: PaJoinChildFields(country: 'SA', stageId: 3, gradeId: 31, delivery: 'online')),
      storage: storage, pushed: true, langs: const ['ar']));
  testWidgets('pa child code', (t) => paRender(t, 'child_code', () => ParentChildCodePage(
        parentName: 'أحمد',
        child: const PaCreatedChild(id: 9, name: 'فيصل العنزي', firstName: 'فيصل', gradeAr: 'الصف الثاني الثانوي، عن بعد', gradeEn: 'Grade 11, remote'),
        code: PaLoginCode(code: '482917', display: '482 917', ttlSeconds: 172800, expiresAt: DateTime.utc(2026, 11, 29)),
      ), storage: storage, pushed: true));
  testWidgets('pa chats', (t) async {
    await paRender(t, 'chats', () => const ChatHomePage(), storage: storage, grow: false, pushed: true,
        api: paApi(extra: {'GET /api/v1/chat/conversations': (_) => paChats()}));
    await t.pump(const Duration(minutes: 2)); // the presence poll and the typing timers end with the page
  });
  testWidgets('pa add child', (t) => paRender(t, 'add_child', () => const ParentAddChildPage(), storage: storage, pushed: true));
}
