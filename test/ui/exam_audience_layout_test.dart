import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_invite_file.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_invites.dart' show inviteBodies, mergeInviteAnswers;
import 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience_step.dart';
import 'package:flutter_education_app/features/exams/guest/exam_invite_page.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _courses = [
  for (var i = 1; i <= 6; i++)
    SharedCourse(id: i, title: 'دورة طويلة جدًا في أساسيات الرياضيات المتقدمة والفيزياء الحديثة رقم $i / A very long course title $i', home: i == 1),
];

ExamAudience _students() => ExamAudience()
  ..kind = AudienceKind.students
  ..students.addAll([for (var i = 1; i <= 6; i++) AudienceStudent(id: i, name: 'طالب باسم طويل جدًا جدًا رقم $i Student $i', hint: '@student_$i')])
  ..emails.add('a.very.long.email.address.for.a.guest@example-school.com');

Uint8List _csv(String s) => Uint8List.fromList(utf8.encode(s));

/// A real xlsx package: shared strings, an inline string and a number cell.
Uint8List _xlsx(List<String> shared, String sheet) {
  final a = Archive();
  void add(String name, String text) {
    final b = utf8.encode(text);
    a.addFile(ArchiveFile(name, b.length, b));
  }

  add('[Content_Types].xml', '<Types/>');
  add('xl/workbook.xml', '<workbook><sheets><sheet name="S" sheetId="1" r:id="rId1"/></sheets></workbook>');
  add('xl/sharedStrings.xml', '<sst>${[for (final s in shared) '<si><t>$s</t></si>'].join()}</sst>');
  add('xl/worksheets/sheet1.xml', '<worksheet><sheetData>$sheet</sheetData></worksheet>');
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void fileTests() {
  test('invite file, csv: header skipped, valid / invalid / repeated / already there', () {
    final f = readInviteFile(
        _csv('\uFEFFالبريد الإلكتروني\r\nA@x.io\r\n"b@x.io"\r\n\r\nnot-an-email\r\na@X.io\r\nc@x\r\nold@x.io\r\nSara <sara@x.io>;extra\r\nعربي@x.io\r\n'),
        existing: ['Old@x.io']);
    expect(f.valid, ['a@x.io', 'b@x.io', 'sara@x.io']);
    expect(f.invalid, ['not-an-email', 'c@x', 'عربي@x.io']);
    expect(f.duplicates, 1);
    expect(f.already, 1);
    expect(f.over, 0);
    expect(inviteFileSummary(f).length, 4);
  });

  test('invite file, xlsx: shared and inline strings, a name column beside the address, the limit', () {
    final f = readInviteFile(_xlsx(
        ['Email', 'one@x.io', 'Name &amp; more', 'two@x.io'],
        '<row r="1"><c r="A1" t="s"><v>0</v></c></row>'
            '<row r="2"><c r="A2" t="s"><v>1</v></c></row>'
            '<row r="3"><c r="A3" t="s"><v>2</v></c><c r="B3" t="s"><v>3</v></c></row>'
            '<row r="4"><c r="A4" t="inlineStr"><is><t>three@x.io</t></is></c></row>'
            '<row r="5"><c r="A5"><v>42</v></c></row>'));
    expect(f.valid, ['one@x.io', 'two@x.io', 'three@x.io']);
    expect(f.invalid, ['42']);
    final cut = readInviteFile(_csv([for (var i = 0; i < 30; i++) 'p$i@x.io'].join('\n')), max: 25);
    expect(cut.valid.length, 25);
    expect(cut.over, 5);
  });

  test('invite file: what cannot be read', () {
    String code(Uint8List b) {
      try {
        readInviteFile(b);
      } on InviteFileError catch (e) {
        return e.code;
      }
      return 'ok';
    }

    expect(code(Uint8List(0)), 'empty');
    expect(code(_csv('name\n\n')), 'empty');
    expect(code(Uint8List.fromList([0xd0, 0xcf, 0x11, 0xe0, 0, 0])), 'not_a_sheet');
    expect(code(Uint8List.fromList([0x50, 0x4b, 3, 4, 9, 9, 9])), 'not_a_sheet');
    expect(code(Uint8List.fromList([0x89, 0x50, 0, 0, 1, 2])), 'not_a_sheet');
    for (final c in ['too_big', 'empty', 'not_a_sheet']) {
      expect(inviteFileErrorText(c), isNotEmpty);
    }
  });

  test('a long list goes in calls of 400; the answers are added up', () {
    final emails = [for (var i = 0; i < 900; i++) 'p$i@x.io'];
    final bodies = inviteBodies({'user_ids': [1, 2], 'emails': emails, 'access_code': 'k'});
    expect([for (final b in bodies) (b['emails'] as List).length], [400, 400, 100]);
    expect(bodies[0]['user_ids'], [1, 2]);
    expect(bodies[1].containsKey('user_ids'), false);
    expect(bodies.every((b) => b['access_code'] == 'k'), true);
    final one = {'user_ids': [1], 'emails': ['a@x.io']};
    expect(identical(inviteBodies(one).single, one), true);
    final m = mergeInviteAnswers([
      {'user_ids': [1], 'invited': 2, 'already': 1, 'mail_configured': true, 'delivered': true, 'guests': [{'email': 'a@x.io', 'invited': true}]},
      {'user_ids': [1, 2], 'invited': 1, 'already': 0, 'mail_configured': false, 'delivered': true, 'guests': [{'email': 'b@x.io', 'invited': true}]},
    ]);
    expect(m['invited'], 3);
    expect(m['already'], 1);
    expect(m['mail_configured'], false);
    expect(m['user_ids'], [1, 2]);
    expect((m['guests'] as List).length, 2);
  });

  testWidgets('import from a file: the preview, then the addresses join the list', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = ExamAudience()..kind = AudienceKind.students;
    var changed = 0;
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
                child: AudiencePicker(
                    audience: a,
                    courses: _courses,
                    onChanged: () => changed++,
                    search: (q) async => const [],
                    guestsOn: true,
                    studentsOnly: true,
                    pickFile: () async => _csv('email\none@x.io\nbad\ntwo@x.io\none@x.io\n')))));
    await tester.tap(find.byKey(const ValueKey('audience.import')));
    await tester.pumpAndSettle();
    expect(find.byType(InviteFilePreview), findsOneWidget);
    expect(find.text('bad'), findsOneWidget);
    expect(a.emails, isEmpty);
    await tester.tap(find.byKey(const ValueKey('audience.import.add')));
    await tester.pumpAndSettle();
    expect(a.emails, ['one@x.io', 'two@x.io']);
    expect(changed, 1);
  });

  testWidgets('a long imported list and the file preview lay out', (tester) async {
    Future<List<AudienceStudent>> none(String q) async => const [];
    final many = ExamAudience()
      ..kind = AudienceKind.students
      ..emails.addAll([for (var i = 0; i < 60; i++) 'a.rather.long.address.number.$i@example-school.com']);
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: many, courses: _courses, onChanged: () {}, search: none, guestsOn: true)));
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: AudiencePicker(audience: many, courses: _courses, onChanged: () {}, search: none, guestsOn: true))));
    expect(find.byKey(const ValueKey('audience.more')), findsOneWidget);
    expect(find.byIcon(Icons.mail_outline_rounded), findsNWidgets(12));
    const f = InviteFile(
        valid: ['a@x.io'],
        invalid: ['a-very-long-cell-that-is-not-an-address-at-all-and-keeps-going-and-going-and-going@', 'x', 'y'],
        duplicates: 3,
        already: 2,
        over: 7);
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: InviteFilePreview(file: f)));
  });
}

void main() {
  inviteTests();
  fileTests();
  testWidgets('visibility step lays out, every choice', (tester) async {
    for (final v in ExamVisibility.values) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: CreateVisibilityBody(courses: _courses, value: v, shownIds: const {2}, onChanged: (_) {}, onShown: (_) {})));
    }
  });

  testWidgets('audience picker lays out: students and guests, a group, one course', (tester) async {
    Future<List<AudienceStudent>> none(String q) async => const [];
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: _students(), courses: _courses, onChanged: () {}, search: none, guestsOn: true)));
    final g = ExamAudience()
      ..kind = AudienceKind.group
      ..courseId = 2
      ..groupNo = 1;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: g, courses: _courses, onChanged: () {}, search: none, groups: [for (var i = 1; i <= 8; i++) (i, 'سكشن $i · مجموعة طويلة الاسم')])));
    final c = ExamAudience()
      ..kind = AudienceKind.course
      ..courseId = 3;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: c, courses: _courses, onChanged: () {}, search: none)));
  });

  testWidgets('purpose and start pickers lay out', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: Column(children: [
                PurposePicker(value: ExamPurpose.finalExam, shared: true, giveCertificate: true, onChanged: (_) {}, onGiveCertificate: (_) {}, certificatePicker: const Text('certificate')),
                PurposePicker(value: ExamPurpose.entry, shared: true, onChanged: (_) {}),
                PurposePicker(value: ExamPurpose.none, shared: false, entryReason: 'An entry exam is taken online', onChanged: (_) {}),
                StartWhenPicker(scheduled: true, onChanged: (_) {}),
                StartWhenPicker(scheduled: false, onChanged: (_) {}),
              ]),
            ));
  });
}

void inviteTests() {
  test('invite links: the token after #, the web folder, other paths', () {
    expect(examInviteTokenFromRoute('/exam-invite#abcdefabcdefabcdef'), 'abcdefabcdefabcdef');
    expect(examInviteTokenFromRoute('/app/exam-invite#tok'), 'tok');
    expect(examInviteTokenFromRoute('/exams/12'), isNull);
    expect(examLinkIdFromRoute('/exams/12'), 12);
    expect(examLinkIdFromRoute('/app/exams/7'), 7);
    expect(examLinkIdFromRoute('/exams/x'), isNull);
  });

  testWidgets('the invite card lays out: code, consent, an error; and once used', (tester) async {
    final name = TextEditingController(), code = TextEditingController();
    addTearDown(name.dispose);
    addTearDown(code.dispose);
    final info = ExamInviteInfo(
      title: 'اختبار نهاية الوحدة الأولى في الرياضيات المتقدمة بعنوان طويل جدًا / A very long exam title',
      description: 'وصف قصير',
      startsAt: DateTime(2026, 12, 20, 9),
      endsAt: DateTime(2026, 12, 20, 11),
      minutes: 60,
      questions: 25,
      needsCode: true,
      consentTitle: 'إقرار',
      consentBody: 'أقر بأنني سأؤدي الاختبار بنفسي دون مساعدة. ' * 6,
      consentHash: 'h',
    );
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInviteView(info: info, name: name, code: code, agreed: false, onAgree: (_) {}, onStart: () {}, error: 'رمز الدخول غير صحيح')));
    await expectNoLayoutErrors(tester, () => ExamInviteView(info: const ExamInviteInfo(title: 'x', used: true), name: name, code: code, agreed: true, onAgree: (_) {}, onStart: () {}));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInviteView(info: info.withInfoFields(const [ExamInfoField(key: 'email', label: 'البريد الأكاديمي / Academic e-mail', kind: InfoKind.email, required: true), ExamInfoField(key: 'sec', label: 'الشعبة', kind: InfoKind.text)]), name: name, code: code, agreed: false, onAgree: (_) {}, onStart: () {}, showInfoErrors: true, error: 'أكمل البيانات المطلوبة')));
  });
}
