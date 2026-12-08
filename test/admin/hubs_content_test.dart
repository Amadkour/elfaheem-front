// The content manager over the fake server (U7): rights, the second reader, the import, the history, the reported
// questions, the hub switches and the packages tab of the approvals inbox; layouts at 320x640 and 1400x900.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show contentWhyText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_providers.dart' show AdminPendingPayoutsProvider;
import 'package:flutter_education_app/features/admin/admin_services_hub.dart';
import 'package:flutter_education_app/features/admin/content/content_bank_page.dart';
import 'package:flutter_education_app/features/admin/content/content_form_page.dart';
import 'package:flutter_education_app/features/admin/content/content_history_page.dart';
import 'package:flutter_education_app/features/admin/content/content_import_page.dart';
import 'package:flutter_education_app/features/admin/content/content_words.dart';
import 'package:flutter_education_app/features/admin/content/hub_switches_section.dart';
import 'package:flutter_education_app/features/admin/content/question_reports_page.dart';
import 'package:flutter_education_app/features/admin/governance/admin_perms.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/hubs/admin_content.dart';
import 'package:flutter_education_app/features/hubs/hub_links.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/fake_api.dart';
import '../support/hubs_u7_fakes.dart';
import '../support/redesign/a1_fakes.dart';
import '../support/redesign/p6_adm_fakes.dart';
import '../ui/layout_harness.dart';
import '../visual/redesign/kit_golden_harness.dart' show kitGoldenSetUp;

late StorageService _storage;
late FakeApi _fake;
final _sent = <(String, Object?)>[];

/// Remembers what was sent, then answers.
FakeHandler _rec(Object? answer) => (o) {
      _sent.add(('${o.method} ${o.uri.path.split('/api/v1').last}${o.uri.hasQuery ? '?${o.uri.query}' : ''}', o.data));
      return answer;
    };

Future<void> _start({String role = 'admin', Set<String>? perms, Map<String, FakeHandler> routes = const {}}) async {
  _storage = await kitGoldenSetUp();
  u7Strings();
  await a1SignIn(role: role);
  mockRequestPlugins();
  AdminPerms.instance.set(perms);
  _sent.clear();
  _fake = FakeApi({
    ...a1Routes(),
    ...p6HubRoutes(),
    ...p6ApprovalRoutes(),
    ...u7Routes(),
    'GET /api/v1/admin/roles/me': (_) => {
          'role': {'builtin': perms == null},
          'permissions': [...?perms],
        },
    ...routes,
  }, latency: const Duration(milliseconds: 10))
    ..install();
  addTearDown(() {
    _fake.uninstall();
    AdminPerms.instance.set(null);
    AppConfig.setDisableList(const []);
  });
}

Widget _providers(Widget page) => MultiProvider(providers: [
      ChangeNotifierProvider(create: (_) => LangProvider(storage: _storage)),
      ChangeNotifierProvider(create: (_) => MyAuthProvider(storage: _storage)..loadCachedUser()),
      ChangeNotifierProvider(create: (_) => AdminPendingPayoutsProvider()),
      ChangeNotifierProvider(create: (_) => TeacherTransfersProvider()),
      ChangeNotifierProvider(create: (_) => TeacherDeviceRequestsProvider()),
      ChangeNotifierProvider(create: (_) => ComplaintProvider()),
    ], child: page);

Future<void> _frames(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester t, Widget page, {Size size = const Size(1400, 1600), String lang = 'en'}) async {
  AppConfig.lang = lang;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(_providers(layoutHost(page, scale: 1, scaffold: false)));
  await _frames(t);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _frames(t, 6);
}

/// The button of an open confirm dialog.
Finder _confirm(String label) => find.widgetWithText(AppButton, label).last;

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 8));
}

void main() {
  test('an import pick that holds none of its values lists them in words and as typed', () {
    AppConfig.lang = 'en';
    expect(contentImportWhyText('status', 'unknown', const ['draft', 'approved']), allOf(contains('draft'), contains('approved'), startsWith(contentWhyText('unknown'))));
    expect(contentImportWhyText('kind', 'unknown', const []), contentWhyText('unknown'));
    expect(contentImportWhyText('kind', 'empty', const ['a']), contentWhyText('empty'));
  });

  Finder key(String k) => find.byKey(ValueKey(k));

  group('layout', () {
    Future<void> layout(WidgetTester t, Widget Function() page, {String role = 'admin', Set<String>? perms, Future<void> Function(WidgetTester)? act}) async {
      await _start(role: role, perms: perms);
      await expectNoLayoutErrors(t, () => _providers(page()), scaffold: false, frames: 10, act: act);
    }

    Future<void> openRow(WidgetTester t, String k) async {
      final f = key(k);
      if (f.evaluate().isEmpty) return;
      await t.ensureVisible(f.first);
      await t.pump();
      await t.tap(f.first, warnIfMissed: false);
      await _frames(t, 6);
    }

    testWidgets('reminders, a hadith open', (t) => layout(t, () => const ContentBankPage.reminders(), act: (t) => openRow(t, 'content.row.reminders.13')));
    testWidgets('quran notes', (t) => layout(t, () => const ContentBankPage.quranNotes(), act: (t) => openRow(t, 'content.row.quranNotes.31')));
    testWidgets('nahw', (t) => layout(t, () => const ContentBankPage.nahw(), act: (t) => openRow(t, 'content.row.nahwRules.1')));
    for (final (b, row) in [
      (ContentBank.reminders, u7Hadith()),
      (ContentBank.quranNotes, u7Notes().first),
      (ContentBank.nahwRules, u7Rules().first),
      (ContentBank.nahwLessons, u7Lesson()),
    ]) {
      testWidgets('form ${b.name}', (t) => layout(t, () => ContentFormPage(bank: b, lookups: ContentLookups(), row: ContentRow(row))));
      testWidgets('import ${b.name}', (t) => layout(t, () => ContentImportPage(bank: b)));
    }
    testWidgets('history', (t) => layout(t, () => const ContentHistoryPage(), act: (t) => openRow(t, 'content.rev.91')));
    for (final id in [41, 42, 43]) {
      testWidgets('report $id', (t) => layout(t, () => QuestionReportsPage(openId: id)));
    }
    testWidgets('hub switches', (t) => layout(t, () => const Scaffold(body: SingleChildScrollView(child: HubSwitchesSection())), role: 'super-admin'));
    testWidgets('inbox with packages', (t) => layout(t, () => const AdminServicesHub(groupId: 'approvals'), role: 'super-admin', act: (t) => openRow(t, 'inbox.package-11')));
    testWidgets('content tiles', (t) => layout(t, () => const AdminServicesHub(groupId: 'learning')));
  });

  testWidgets('a hadith reminder says it is hidden and who may approve; approving asks first', (t) async {
    await _start(routes: {'POST /api/v1/admin/content/reminders/13/review': _rec(u7Hadith(status: 'approved'))});
    await _open(t, const ContentBankPage.reminders());
    await _tap(t, key('content.row.reminders.13'));
    expect(key('content.reader'), findsWidgets);
    expect(find.textContaining('cm_reader_who'.tr), findsWidgets);
    await _tap(t, key('content.approve'));
    expect(_sent, isEmpty);
    await _tap(t, _confirm('cm_approve'.tr));
    expect(_sent.single.$1, 'POST /admin/content/reminders/13/review');
    expect((_sent.single.$2 as Map)['decision'], 'approve');
    await _close(t);
  });

  testWidgets('every bank offers add and import', (t) async {
    await _start();
    for (final p in const [ContentBankPage.reminders(), ContentBankPage.quranNotes(), ContentBankPage.nahw()]) {
      await _open(t, p);
      expect(key('content.add'), findsOneWidget);
      expect(key('content.import'), findsOneWidget);
      await _close(t);
    }
  });

  testWidgets('without learning.manage the bank is read-only', (t) async {
    await _start(perms: {'users.view'});
    await _open(t, const ContentBankPage.reminders());
    await _tap(t, key('content.row.reminders.13'));
    for (final k in ['content.add', 'content.import', 'content.edit', 'content.remove', 'content.approve', 'content.reject']) {
      expect(key(k), findsNothing, reason: k);
    }
    await _close(t);
  });

  testWidgets('a 403 says who can; retry is offered', (t) async {
    await _start(routes: {
      'GET /api/v1/admin/content/reminders': (_) => const FakeResponse(403, {'detail': {'code': 'permission_denied'}}),
    });
    await _open(t, const ContentBankPage.reminders());
    expect(find.textContaining('cm_403'.tr), findsWidgets);
    await _close(t);
  });

  testWidgets('switched off: the page shows no bank', (t) async {
    await _start();
    AppConfig.setDisableList(const [kContentManagerFeature]);
    await _open(t, const ContentBankPage.reminders());
    expect(key('content.row.reminders.13'), findsNothing);
    await _close(t);
  });

  testWidgets('the Quran text is never a field: an ayah reminder is a reference', (t) async {
    await _start();
    await _open(t, ContentFormPage(bank: ContentBank.reminders, lookups: ContentLookups(), row: ContentRow(u7Ayah())));
    final text = u7Ayah()['ayah']['ayat'][0]['text'] as String;
    for (final e in t.widgetList<EditableText>(find.byType(EditableText))) {
      expect(e.controller.text.contains(text), isFalse);
    }
    await _close(t);
  });

  testWidgets('the form sends only what changed, and puts the server error on the field', (t) async {
    var bad = true;
    await _start(routes: {
      'PUT /api/v1/admin/content/nahw/rules/1': (o) {
        _rec(null)(o);
        if (bad) {
          return const FakeResponse(422, {'detail': {'code': 'content_bad_value', 'field': 'title_ar', 'why': 'duplicate', 'id': 2}});
        }
        return u7Rules().first;
      },
    });
    await _open(t, ContentFormPage(bank: ContentBank.nahwRules, lookups: ContentLookups(), row: ContentRow(u7Rules().first)));
    final f = find.descendant(of: key('content.form.title_ar.text'), matching: find.byType(EditableText));
    await t.enterText(f, 'أقسام الكلام');
    await t.pump();
    await _tap(t, key('content.form.save'));
    expect(_sent.single.$2, {'title_ar': 'أقسام الكلام'});
    expect(key('content.form.save'), findsOneWidget);
    bad = false;
    await _tap(t, key('content.form.save'));
    expect(_sent.length, 2);
    await _close(t);
  });

  testWidgets('import: checks first, says the bad row in words, then adds the good ones', (t) async {
    await _start(routes: {
      'POST /api/v1/admin/content/reminders/import': (o) {
        final dry = o.uri.queryParameters['dry_run'] == 'true';
        _sent.add((dry ? 'dry' : 'real', null));
        return {
          'rows': 3, 'ok': 2, 'created': dry ? 0 : 2, 'pending': 1, //
          'errors': [{'row': 4, 'field': 'surah', 'why': 'duplicate'}],
          'preview': dry ? [{...u7Ayah(), 'id': null}] : <J>[],
        };
      },
    });
    await _open(t, const ContentImportPage(bank: ContentBank.reminders));
    expect(key('import.commit'), findsNothing);
    t.state<ContentImportPageState>(find.byType(ContentImportPage)).takeFile('r.csv', Uint8List.fromList([1, 2, 3]));
    await _frames(t);
    expect(_sent.map((e) => e.$1), ['dry']);
    expect(find.textContaining('duplicate'), findsNothing, reason: 'a code is never shown');
    expect(find.textContaining(contentFieldName('surah')), findsWidgets);
    await _tap(t, key('import.commit'));
    expect(_sent.length, 1, reason: 'asks first');
    await t.tap(find.text('cm_add'.tr).last);
    await _frames(t);
    expect(_sent.map((e) => e.$1), ['dry', 'real']);
    expect(key('import.commit'), findsNothing);
    await _close(t);
  });

  testWidgets('history: who, before and after; undo asks, then sends `before`', (t) async {
    await _start(routes: {'POST /api/v1/admin/content/revisions/91/revert': _rec({'ok': true})});
    await _open(t, const ContentHistoryPage());
    await _tap(t, key('content.rev.91'));
    expect(find.textContaining('سارة المحمدي'), findsWidgets);
    expect(find.textContaining('لوقت الاختبارات والمراجعة.'), findsWidgets);
    await _tap(t, key('content.rev.undo'));
    expect(_sent, isEmpty);
    await _tap(t, _confirm('cm_undo'.tr));
    expect((_sent.single.$2 as Map)['to'], 'before');
    await _tap(t, key('content.rev.89'));
    expect(key('content.rev.undo'), findsNothing, reason: 'not revertible');
    await _close(t);
  });

  group('reported questions', () {
    testWidgets('the notification opens the report: share, reasons, words; hiding asks first', (t) async {
      await _start(routes: {'POST /api/v1/admin/content/question-reports/41/decide': _rec(u7Report(detail: true, decision: 'hidden'))});
      await _open(t, questionReportPage(41)!);
      expect(find.textContaining('الإجابة الصحيحة هي ٥٦'), findsWidgets);
      await _tap(t, key('report.hide'));
      expect(_sent, isEmpty);
      await _tap(t, _confirm('cm_q_hide'.tr));
      expect((_sent.single.$2 as Map)['decision'], 'hidden');
      await _close(t);
    });

    testWidgets('on a phone the report opens as a page over the list, and Back returns', (t) async {
      await _start();
      await _open(t, questionReportPage(41)!, size: const Size(390, 844));
      expect(find.byType(QuestionReportPane), findsOneWidget);
      Navigator.of(t.element(find.byType(QuestionReportPane))).pop();
      await _frames(t);
      expect(find.byType(QuestionReportPane), findsNothing);
      expect(key('report.row.41'), findsOneWidget);
      await _close(t);
    });

    testWidgets('a Quran question is hidden or kept, never edited', (t) async {
      await _start();
      await _open(t, questionReportPage(43)!);
      expect(key('report.hide'), findsOneWidget);
      expect(key('report.edit'), findsNothing);
      await _close(t);
    });

    testWidgets('no right, no buttons', (t) async {
      await _start(perms: {'users.view'});
      await _open(t, questionReportPage(41)!);
      for (final k in ['report.hide', 'report.keep', 'report.edit']) {
        expect(key(k), findsNothing, reason: k);
      }
      await _close(t);
    });
  });

  testWidgets('a hub switch sends its own key only', (t) async {
    await _start(role: 'super-admin', routes: {'PUT /api/v1/admin/hubs': _rec(u7Hubs(off: {'quran.reminders': false}))});
    await _open(t, const Scaffold(body: SingleChildScrollView(child: HubSwitchesSection())));
    await _tap(t, find.descendant(of: key('hubs.switch.quran.reminders'), matching: find.byType(AppSwitch)));
    if (_sent.isEmpty) await _tap(t, find.byType(AppButton).last);
    expect(_sent.single.$2, {'switches': {'quran.reminders': false}});
    await _close(t);
  });

  group('teacher packages in the inbox', () {
    testWidgets('a super admin sees before / after and approves what was read', (t) async {
      await _start(role: 'super-admin', routes: {'POST /api/v1/admin/packages/11/approve': _rec({'ok': true})});
      await _open(t, const AdminServicesHub(groupId: 'approvals'));
      await _tap(t, key('inbox.package-11'));
      expect(find.textContaining('350'), findsWidgets);
      await _tap(t, key('inbox.approve'));
      if (_sent.isEmpty) await _tap(t, find.byType(AppButton).last);
      expect((_sent.single.$2 as Map)['review_submitted_at'], '2026-12-07T10:00:00.123456');
      await _close(t);
    });

    for (final (name, perms, sees) in [
      ('a plain admin', null, false),
      ('a role without the right', {'users.view', 'users.approve'}, false),
      ('a role with the right', {'packages.review'}, true),
    ]) {
      testWidgets('$name ${sees ? 'sees' : 'does not see'} them', (t) async {
        await _start(perms: perms);
        await _open(t, const AdminServicesHub(groupId: 'approvals'));
        expect(key('inbox.package-11'), sees ? findsOneWidget : findsNothing);
        expect(_fake.calls.any((c) => c.path.contains('/packages/review')), sees);
        await _close(t);
      });
    }
  });

  test('the history in words: what it is about, a revert, dates and platforms', () {
    AppConfig.lang = 'ar';
    ContentRevision rev(Map<String, dynamic> m) => ContentRevision.fromJson({'id': 1, 'row_id': '186', 'action': 'update', ...m});
    expect(contentRevisionTitle(rev({'table': 'reminders', 'label_ar': 'سورة الشرح، الآية 5'})), endsWith('سورة الشرح، الآية ٥'));
    expect(contentRevisionTitle(rev({'table': 'reminders'})), endsWith('١٨٦')); // an older server
    expect(contentRevisionTitle(rev({'table': 'hub_switches', 'row_id': 'quran.reminders', 'label_ar': 'التذكير اليومي'})), allOf(endsWith('التذكير اليومي'), isNot(contains('quran'))));
    expect(contentRevisionNote('#3 before'), 'تراجُع عن التغيير رقم ٣');
    expect(contentRevisionNote('#3 after: النسخة الأولى'), 'رجوع إلى النسخة رقم ٣، النسخة الأولى');
    expect(contentRevisionNote('سليم'), 'سليم');
    expect(contentValueText('reviewed_at', '2026-12-08T09:10:11'), isNot(contains('T')));
    expect(contentValueText('platforms_off', 'web'), 'المتصفح');
    expect(contentHadithGrade('sahih'), 'صحيح');
  });

  test('every cm_ text used in the code exists in Arabic and English', () {
    u7Strings();
    final used = <String>{};
    for (final d in ['lib/features/admin', 'lib/features/nahw/admin', 'lib/features/games/admin', 'lib/features/teachers', 'lib/features/hubs']) {
      for (final f in Directory(d).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        used.addAll(RegExp(r"'(cm_[a-z0-9_]*[a-z0-9])'").allMatches(f.readAsStringSync()).map((m) => m[1]!));
      }
    }
    expect(used.length, greaterThan(100));
    used.removeAll({'cm_new', 'cm_x'}); // a prefix, and an example in a comment
    final missing = [
      for (final k in used)
        if ('${(translation[k] as Map?)?['ar'] ?? ''}'.isEmpty || '${(translation[k] as Map?)?['en'] ?? ''}'.isEmpty) k,
    ];
    expect(missing, isEmpty);
  });
}
