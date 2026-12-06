// VISUAL review renders of the teacher's certificate pages that the T2 file does not hold (Tea2Certs: the requests with
// a note and the reject field open, the design wizard, the issue steps, the history), 390x844 and 1360x900, Arabic and
// English, light, neutral demo data. Compared by eye with D:/platform/redesign-ref/ref/teacher/068..077. Not a CI suite.
//
//   flutter test test/visual/redesign/t7/t7_certs_golden_test.dart --update-goldens [--plain-name history]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/certificates/certificate_requests_screen.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_api.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_flow.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_history.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_issue_parts.dart' show IssueCourseList, IssuePastePanel;
import 'package:flutter_education_app/features/certificates/studio/cert_engine_api.dart';
import 'package:flutter_education_app/features/certificates/studio/cert_template_gallery.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../../support/redesign/t2_fakes.dart';
import '../kit_golden_harness.dart';

/// A small cream certificate with a gold frame (the preview and the template pictures), drawn once.
late Uint8List _png;

Future<Uint8List> _drawPng() async {
  const w = 424.0, h = 300.0;
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.drawRect(const ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = const ui.Color(0xFFFFFBF2));
  c.drawRect(const ui.Rect.fromLTWH(14, 14, w - 28, h - 28), ui.Paint()..color = const ui.Color(0xFFB7791F)..style = ui.PaintingStyle.stroke..strokeWidth = 4);
  c.drawCircle(const ui.Offset(w / 2, 70), 20, ui.Paint()..color = const ui.Color(0xFFB7791F));
  c.drawRect(const ui.Rect.fromLTWH(w / 2 - 70, 120, 140, 14), ui.Paint()..color = const ui.Color(0xFFB7791F));
  c.drawRect(const ui.Rect.fromLTWH(w / 2 - 90, 160, 180, 10), ui.Paint()..color = const ui.Color(0xFF0E2350));
  c.drawRect(const ui.Rect.fromLTWH(w / 2 - 110, 190, 220, 6), ui.Paint()..color = const ui.Color(0xFF9AA8BF));
  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

const _base = '/api/v1/certificate-issuing';

/// Four students, two with a clean match, one ambiguous, one a duplicate.
Map<String, FakeHandler> _routes() {
  final now = DateTime.now().toUtc();
  String ago(int hours) => now.subtract(Duration(hours: hours)).toIso8601String();
  Map<String, dynamic> batch(int id, String title, int done, int failed, int hours) => {
        'id': id,
        'mode': 'course',
        'design_id': 1,
        'course_id': 41,
        'title': title,
        'langs': ['ar', 'en'],
        'status': 'done',
        'total': done + failed,
        'done': done,
        'failed': failed,
        'has_zip': true,
        'has_pdf': true,
        'created_by': 7,
        'created_at': ago(hours),
        'finished_at': ago(hours),
      };
  Map<String, dynamic> cert(int i, String name, String status) => {
        'id': i,
        'batch_id': 21,
        'serial': 'NB-2026-1120-${10 + i}',
        'recipient_name': name,
        'status': status,
        'created_at': ago(30),
        'verify_url': 'https://nextbrain.site/verify/x$i',
      };
  return {
    'GET /api/v1/teacher/certificate-requests': (_) => [
          for (final (i, name, p, h, note) in [
            (1, 'سليم المنصوري', 100, 2, ''),
            (2, 'ليلى الحداد', 100, 26, ''),
            (3, 'عمر الصباغ', 86, 72, 'ما كمّلت اختبار الوحدة الأخيرة إلا قبل قليل.'),
          ])
            {
              'request_id': i,
              'certificate_id': 5,
              'certificate_title': 'شهادة إتمام',
              'course_id': 41,
              'course_name_ar': 'الرياضيات ٣ ثانوي، مجموعة أ',
              'course_name_en': 'Maths 3 secondary, group A',
              'student_id': 100 + i,
              'student_name': name,
              'progress': p,
              'note': note,
              'status': 'pending',
              'created_at': ago(h),
            },
        ],
    'GET $_base/batches': (_) => {
          'items': [
            batch(21, 'شهادات الفصل الأول', 6, 1, 30),
            batch(22, 'تحصيلي، دفعة نوفمبر', 18, 0, 200),
            batch(23, 'مسابقة الرياضيات المدرسية', 24, 0, 500),
          ],
          'total': 3,
          'page': 1,
        },
    'GET $_base/batches/21': (_) => batch(21, 'شهادات الفصل الأول', 6, 1, 30),
    'GET $_base/batches/21/items': (_) => {
          'items': [
            cert(1, 'سليم المنصوري', 'issued'),
            cert(2, 'ليلى الحداد', 'issued'),
            cert(3, 'عمر الصباغ', 'issued'),
            cert(4, 'هدى النجار', 'issued'),
            cert(5, 'زياد القاسم', 'revoked'),
          ],
          'total': 5,
          'page': 1,
        },
    'GET $_base/designs/1/columns': (_) => {
          'columns': [
            {'key': 'student_name', 'label_ar': 'اسم الطالب', 'label_en': 'Student name', 'required': true},
            {'key': 'email', 'label_ar': 'البريد الإلكتروني', 'label_en': 'Email', 'required': false},
          ],
          'langs': ['ar', 'en'],
        },
    'GET /api/v1/my-courses': (_) => {
          'items': [
            {'id': 41, 'name_ar': 'الرياضيات ٣ ثانوي، مجموعة أ', 'name_en': 'Maths 3 secondary, group A', 'students': 8},
            {'id': 43, 'name_ar': 'تحصيلي رياضيات', 'name_en': 'Aptitude maths', 'students': 12},
          ],
        },
    'GET /api/v1/courses/41/certificates': (_) => [
          {'id': 5, 'design_id': 1, 'title': 'شهادة إتمام'},
        ],
    'POST $_base/check': (_) => {
          'columns': [
            {'key': 'student_name', 'label_ar': 'اسم الطالب', 'label_en': 'Student name'},
            {'key': 'email', 'label_ar': 'البريد الإلكتروني', 'label_en': 'Email'},
          ],
          'rows': [
            for (final (i, name, mail, status) in [
              (1, 'سليم المنصوري', 'salim@mail.test', 'matched'),
              (2, 'ليلى الحداد', 'layla.h@mail.test', 'matched'),
              (3, 'عمر الصباغ', 'omar@mail.test', 'ambiguous'),
              (4, 'هدى النجار', 'huda.n@mail.test', 'matched'),
            ])
              {
                'line': i,
                'values': {'student_name': name, 'email': mail},
                'issues': <dynamic>[],
                'match': {
                  'status': status,
                  if (status == 'matched') 'student': {'id': 100 + i, 'name': name, 'email': mail},
                  if (status == 'ambiguous')
                    'candidates': [
                      {'id': 111, 'name': name, 'email': mail},
                      {'id': 112, 'name': name, 'email': 'o.sabbagh@mail.test'},
                    ],
                },
              },
          ],
        },
    'GET $_base/designs/2/columns': (_) => {
          'columns': [
            {'key': 'student_name', 'label_ar': 'اسم الطالب', 'label_en': 'Student name', 'required': true},
          ],
          'langs': ['ar'],
          'photo': 'required',
        },
    'POST $_base/photo-status': (_) => {
          'photo': 'required',
          'total': 4,
          'complete': false,
          'missing': [
            for (final (i, name) in [(0, 'سليم المنصوري'), (1, 'ليلى الحداد'), (2, 'عمر الصباغ'), (3, 'هدى النجار')]) {'index': i, 'name': name, 'student_id': null},
          ],
        },
    'POST $_base/preview': (_) => {
          'images': {'ar': base64Encode(_png), 'en': base64Encode(_png)},
        },
    'POST $_base/batches': (_) => batch(30, 'شهادات الفصل الأول', 0, 0, 0)..['status'] = 'running',
    'GET $_base/batches/30': (_) => batch(30, 'شهادات الفصل الأول', 8, 0, 0),
  };
}

void main() {
  late StorageService storage;
  setUpAll(() async => _png = await _drawPng());
  setUp(() async {
    storage = await kitGoldenSetUp();
    // the strings of this task, until the lead folds the sidecar into translation.json
    final side = jsonDecode(File('docs/v11-home/strings/new_t7.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(side);
  });

  Future<void> render(WidgetTester tester, String name, Widget Function() build, {Future<void> Function(WidgetTester t)? act, bool grow = true}) async {
    final api = t2Api(extra: _routes());
    await t2SetUp(api);
    await kitRender(tester, 't7/$name', build, storage: storage, modes: const [false], scaffold: false, grow: grow, act: act, root: true);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapText(WidgetTester t, String key) async {
    await t.tap(find.text(key.tr).first, warnIfMissed: false);
    await settle(t);
  }

  testWidgets('t7 requests', (t) => render(t, 'requests', () => const CertificateRequestsScreen()));
  testWidgets('t7 requests reject', (t) => render(t, 'requests_reject', () => const CertificateRequestsScreen(), act: (t) async {
        await t.tap(find.byKey(const ValueKey('cert_request.reject')).last, warnIfMissed: false);
        await settle(t);
      }));
  testWidgets('t7 history', (t) => render(t, 'history', () => const CertIssueHistoryPage(), grow: false));
  testWidgets('t7 wizard', (t) => render(t, 'wizard', () => Scaffold(body: CertTemplateGalleryView(
        templates: const [
          CertServerTemplate(key: 'classic_gold', nameAr: 'الملكي الكلاسيكي', nameEn: 'Royal classic', orientation: 'landscape', category: 'formal'),
          CertServerTemplate(key: 'night', nameAr: 'الليلي', nameEn: 'Night', orientation: 'landscape', category: 'formal'),
          CertServerTemplate(key: 'violet', nameAr: 'البنفسجي', nameEn: 'Violet', orientation: 'landscape', category: 'modern'),
        ],
        starters: const [],
        initialLang: AppConfig.lang,
        colorSeed: '#0F4C5C',
        loader: (key, lang, width, color, {bgHex, bg2Hex}) async => _png,
        onPick: (_) {},
        onClose: () {},
      ))));
  testWidgets('t7 issue 1 how', (t) => render(t, 'issue1', () => CertIssueFlowPage(designId: 1, designName: 'الكلاسيكي الذهبي', api: CertIssueApi()), act: (t) async {
        await tapText(t, 'ci_mode_course');
        await t.tap(find.descendant(of: find.byType(IssueCourseList), matching: find.byType(InkWell)).first, warnIfMissed: false);
        await settle(t);
      }));
  testWidgets('t7 issue 2 who', (t) => render(t, 'issue2', () => CertIssueFlowPage(designId: 1, designName: 'الكلاسيكي الذهبي', api: CertIssueApi()), act: (t) async {
        await tapText(t, 'ci_mode_standalone');
        await tapText(t, 'ci_next');
        await t.enterText(find.descendant(of: find.byType(IssuePastePanel), matching: find.byType(TextField)), 'سليم المنصوري, salim@mail.test\nليلى الحداد, layla.h@mail.test');
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await settle(t);
      }));
  testWidgets('t7 issue 4 preview', (t) => render(t, 'issue4', () => CertIssueFlowPage(designId: 1, designName: 'الكلاسيكي الذهبي', api: CertIssueApi()), act: (t) async {
        await tapText(t, 'ci_mode_standalone');
        await tapText(t, 'ci_next');
        await t.enterText(find.descendant(of: find.byType(IssuePastePanel), matching: find.byType(TextField)), 'سليم المنصوري, salim@mail.test\nليلى الحداد, layla.h@mail.test');
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await tapText(t, 'ci_next');
      }));
  testWidgets('t7 issue 3 photos', (t) => render(t, 'issue3', () => CertIssueFlowPage(designId: 2, designName: 'الليلي', api: CertIssueApi()), act: (t) async {
        await tapText(t, 'ci_mode_standalone');
        await tapText(t, 'ci_next');
        await t.enterText(find.descendant(of: find.byType(IssuePastePanel), matching: find.byType(TextField)), 'سليم المنصوري\nليلى الحداد\nعمر الصباغ\nهدى النجار');
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await tapText(t, 'ci_next');
      }));
  testWidgets('t7 issue 5 issuing', (t) => render(t, 'issue5', () => CertIssueFlowPage(designId: 1, designName: 'الكلاسيكي الذهبي', api: CertIssueApi()), act: (t) async {
        await tapText(t, 'ci_mode_standalone');
        await tapText(t, 'ci_next');
        await t.enterText(find.descendant(of: find.byType(IssuePastePanel), matching: find.byType(TextField)), 'سليم المنصوري, salim@mail.test\nليلى الحداد, layla.h@mail.test');
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await tapText(t, 'ci_next');
        await t.tap(find.byKey(const ValueKey('ci.next')), warnIfMissed: false);
        await settle(t);
      }));
}
