// The parts wired to the server's P6 answers: the message log, marks from Excel, the question job's bar, the account
// fee's tax note and "change the receipt", and a scanned check-in.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_message_log_page.dart';
import 'package:flutter_education_app/features/admin/models/ai_models_sheets.dart' show AddModelSheet;
import 'package:flutter_education_app/features/attendance/attendance_models.dart';
import 'package:flutter_education_app/features/auth/account_fee_page.dart';
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePeriodLabel;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/hub/create/marks_exam_sheet.dart';
import 'package:flutter_education_app/features/exams/hub/create/question_sources.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Widget _scroll(Widget child) => SingleChildScrollView(padding: const EdgeInsets.all(16), child: child);

void main() {
  testWidgets('message log rows', (t) async {
    final rows = [
      for (final (i, ch) in const ['email', 'sms', 'whatsapp', 'telegram'].indexed)
        MessageLogRow.fromJson({'id': i, 'at': '2026-12-01T09:00:00Z', 'channel': ch, 'to': 'a******d@example.com', 'kind': i == 0 ? 'test' : 'otp', 'ok': i != 2, 'ms': i == 3 ? null : 1240}),
    ];
    await expectNoLayoutErrors(t, () => _scroll(MessageLogTable(rows: rows)));
  });

  testWidgets('marks from Excel and the question job', (t) async {
    await expectNoLayoutErrors(t, () => _scroll(MarksExamSheet(api: ExamAuthoringApi(), courseId: 1, title: 'اختبار الشهر الأول في الجبر')));
    await expectNoLayoutErrors(
        t,
        () => _scroll(const Column(children: [
              CreateGenJobBar(ready: 4, total: 15, percent: 26, source: 'ملخص الوحدة الثالثة كاملة مع الأمثلة والتدريبات.pdf'),
              CreateGenJobBar(ready: 15, total: 15, percent: 100, running: false),
            ])));
  });

  testWidgets('account fee: the tax note, and the receipt can be changed only when the server says so', (t) async {
    Map<String, dynamic> s(bool can) => {
          'amount': 200,
          'currency': 'EGP',
          'methods': [
            {'id': 'bank_transfer', 'label_ar': 'تحويل بنكي', 'label_en': 'Bank transfer', 'kind': 'transfer'},
          ],
          'payment': {'status': 'review', 'method': 'bank_transfer', 'created_at': '2026-11-24T09:00:00', if (can) 'can_change_receipt': true},
          if (can) 'tax_note_ar': 'المبلغ نهائي، ولا تُضاف إليه ضريبة عند الدفع',
          if (can) 'tax_note_en': 'This is the final amount. No tax is added when you pay.',
        };
    var changed = 0;
    Widget view(bool can, bool gate) => _scroll(AccountFeeView(
        gate: gate, status: s(can), method: 'bank_transfer', busy: false, onMethod: (_) {}, onPayCard: () {}, onPayTransfer: () {},
        onCheck: () {}, onSignOut: () {}, onChangeReceipt: () => changed++));
    for (final gate in [false, true]) {
      await expectNoLayoutErrors(t, () => view(true, gate));
      await t.pumpWidget(layoutHost(view(false, gate), scale: 1));
      expect(find.byKey(const ValueKey('account_fee.change_receipt')), findsNothing);
      expect(find.byKey(const ValueKey('account_fee.tax')), findsNothing);
      await t.pumpWidget(layoutHost(view(true, gate), scale: 1));
      expect(find.byKey(const ValueKey('account_fee.tax')), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('account_fee.change_receipt')));
      await t.tap(find.byKey(const ValueKey('account_fee.change_receipt')));
      await t.pump(const Duration(seconds: 1));
    }
    expect(changed, 2);
  });

  testWidgets('add a model by name: the size of a name the library does not know, and a refused name', (t) async {
    final asked = <String>[];
    Widget sheet() => AddModelSheet(initialSource: 'ollama', role: 'generation.chat', roles: const ['generation.chat'], lookup: (name) async {
          asked.add(name);
          if (name == 'nope') {
            throw const ApiException(statusCode: 404, type: ApiErrorType.notFound, message: 'x', body: {
              'detail': {'code': 'model_not_found', 'message': 'النموذج غير موجود في المكتبة', 'message_en': 'This model is not in the library.'},
            });
          }
          return (sizeBytes: 2600000000, ramMb: 4100);
        });
    AppConfig.lang = 'en';
    addTearDown(() => AppConfig.lang = 'ar');
    await t.pumpWidget(layoutHost(sheet(), scale: 1));
    await t.enterText(find.byType(TextField).first, 'qwen3:4b');
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(asked, ['qwen3:4b']);
    expect(find.text('Expected size'), findsOneWidget);
    expect(find.text('Memory needed'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'nope');
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(find.text('Expected size'), findsNothing);
    expect(find.text('This model is not in the library.'), findsOneWidget);
  });

  test('a price says what it pays for, only when the server does', () {
    AppConfig.lang = 'ar';
    expect(coursePeriodLabel('month'), '/ شهر');
    expect(coursePeriodLabel(null), isNull);
    expect(coursePeriodLabel('once'), isNull);
  });

  test('a scanned check-in says so, also after it was stored', () {
    PendingAttendance p(bool scanned) => PendingAttendance(
        requestId: 'r', sessionId: 1, attendanceSessionId: 2, studentId: 3, code: '123456', signature: 's', createdAtMs: 0, scanned: scanned);
    expect(p(false).toSubmitBody().containsKey('scanned'), isFalse);
    expect(p(true).toSubmitBody()['scanned'], isTrue);
    expect(PendingAttendance.decodeList(PendingAttendance.encodeList([p(true)])).single.toSubmitBody()['scanned'], isTrue);
  });
}
