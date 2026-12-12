// VISUAL review renders of the teacher's exam tool pages (grade review, mark templates, sheet import) at 390x844 and
// 1360x900. Not a CI suite.
//
//   flutter test test/visual/redesign/t2/t2_exam_tools_golden_test.dart --update-goldens [--plain-name history]
@Tags(['visual'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/exams/hub/revision/revision_history_screen.dart';
import 'package:flutter_education_app/features/exams/hub/revision/revision_papers_screen.dart';
import 'package:flutter_education_app/features/exams/hub/revision/revision_wizard.dart';
import 'package:flutter_education_app/features/exams/legacy/teacher/teacher_exam_hub_screen.dart';
import 'package:flutter_education_app/features/exams/marks/mark_templates_api.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_editor.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_library.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_new.dart';
import 'package:flutter_education_app/features/exams/marks/templates/mark_template_test.dart';
import 'package:flutter_education_app/features/exams/paper/bubble/bubble_import_screen.dart';
import 'package:flutter_education_app/features/exams/paper/templates/own_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../../../support/fake_api.dart';
import '../kit_golden_harness.dart';

const _s = '/api/v1/exam/mark-sessions';
const _tpl = {'id': 5, 'family_id': 5, 'version': 2, 'name': 'ورقة رصد الدرجات', 'kind': 'mark_sheet', 'fields_count': 12, 'total_max': 50, 'owner_name': 'أ. ماجد الشهري', 'updated_at': '2026-11-01T10:00:00'};

Map<String, dynamic> _row(int id, String name, String list, num scaled, num recorded) => {
      'id': id, 'page_id': id + 100, 'student': {'id': id, 'name': name}, 'identifier': {'value_masked': '2024***1$id', 'method': 'digits', 'conf': .99},
      'marks': [
        {'field_id': 'q1', 'question_no': 1, 'value': 8, 'conf': .97, 'max': 10, 'status': 'ok'},
        {'field_id': 'q2', 'question_no': 2, 'value': scaled - 8, 'conf': .91, 'max': 10, 'status': 'ok'},
      ],
      'paper_total_written': scaled, 'paper_total_computed': scaled, 'paper_total_used': scaled, 'scaled': scaled,
      'recorded': recorded, 'diff': scaled - recorded, 'issues': const <String>[], 'list': list, 'status': 'open',
    };

Uint8List _png() => Uint8List.fromList(img.encodePng(img.fill(img.Image(width: 80, height: 112), color: img.ColorRgb8(250, 250, 250))));

final _spec = MarkSheetSpec.fromDetect({
  'page': {'aspect': 1.414, 'ref_w': 1654, 'ref_h': 2339},
  'proposals': [
    {'id': 'p1', 'guess': 'identifier', 'conf': .9, 'box': [.6, .03, .3, .06], 'source': 'national_id'},
    {'id': 'p2', 'guess': 'question_mark', 'conf': .9, 'box': [.1, .2, .1, .04], 'max': 5},
    {'id': 'p4', 'guess': 'total', 'conf': .8, 'box': [.1, .5, .1, .05], 'max': 10},
  ],
}, MarkKind.markSheet);

void main() {
  late StorageService storage;
  late FakeApi fake;
  setUp(() async {
    storage = await kitGoldenSetUp();
    mockRequestPlugins();
    await storage.saveUser({'id': 7, 'name': 'أ. ماجد الشهري', 'gmail': 'teacher@example.test', 'role': 'teacher'});
    fake = FakeApi({
      'GET $_s': (_) => {'items': <Object>[]},
      'POST $_s/sample': (_) => const FakeResponse(422, {'detail': 'image'}),
      'GET $_s/7': (_) => {
            'session': {'id': 7, 'course_id': 3, 'template_id': 2, 'mode': 'review', 'column_key': 'midterm', 'column_max': 20, 'paper_max': 20, 'status': 'open', 'source': 'gradebook'},
            'counts': {'match': 1, 'mismatch': 2, 'pages': 3},
          },
      'GET $_s/7/rows': (_) => {'items': [_row(1, 'راكان الحربي', 'match', 16, 16), _row(2, 'فيصل العنزي', 'mismatch', 17, 14), _row(3, 'ليث الدوسري', 'mismatch', 12, 15)]},
      'GET $_s/7/history': (_) => {
            'items': [
              {'id': 1, 'action': 'apply', 'student': {'id': 2, 'name': 'فيصل العنزي'}, 'old': 14, 'new': 17, 'by_name': 'أ. ماجد الشهري', 'at': '2026-11-01T10:00:00'},
              {'id': 2, 'action': 'keep', 'student': {'id': 3, 'name': 'ليث الدوسري'}, 'old': 'open', 'new': 'kept', 'by_name': 'أ. ماجد الشهري', 'at': '2026-11-01T10:05:00'},
            ],
          },
      'POST /api/v1/exam/omr/sheet-imports': (_) => {'id': 1, 'state': 'draft'},
      'GET /api/v1/my-courses': (_) => {'items': [{'id': 3, 'title': 'رياضيات ٣'}]},
      'GET /api/v1/exam/mark-templates': (_) => {'items': [_tpl, {..._tpl, 'id': 6, 'kind': 'answer_table', 'name': 'جدول إجابات'}, {..._tpl, 'id': 7, 'kind': 'cover', 'name': 'غلاف الاختبار', 'total_max': null}]},
      'GET /api/v1/exam/exams': (_) => {'items': [for (var i = 1; i < 4; i++) {'id': i, 'title': 'اختبار الوحدة $i', 'status': 'published', 'course_id': 3, 'question_count': 10, 'attempts': {'total': 4}}]},
      'GET /api/v1/courses/3/exams/all': (_) => const [{'id': 9, 'name': 'اختبار قديم', 'course_id': 3, 'created_at': '2026-01-01T00:00:00', 'questions_count': 4}],
      'GET /api/v1/courses/3/sessions': (_) => const {'items': <Object>[]},
    }, latency: const Duration(milliseconds: 5))
      ..install();
  });
  tearDown(() => fake.uninstall());

  void page(String name, Widget Function() build) => testWidgets(name, (t) async {
        await kitRender(t, 't2/tools_$name', build, storage: storage, modes: const [false], langs: const ['ar'], scaffold: false, root: true, grow: false, act: (t) async {
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        });
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 30));
      });

  page('revision_history', () => const RevisionHistoryScreen(sessionId: 7));
  page('revision_papers', () => const RevisionPapersScreen(sessionId: 7));
  page('revision_wizard', () => const RevisionWizardScreen());
  page('mark_library', () => const MarkTemplatesPage());
  page('mark_new', () => const MarkTemplateNewPage());
  page('mark_test', () => MarkTemplateTestPage(template: MarkTemplate.fromJson(_tpl), spec: _spec));
  page('mark_editor', () => MarkTemplateEditorPage(spec: _spec, image: _png(), blankKey: 'k', kind: MarkKind.markSheet, name: 'ورقة رصد'));
  page('bubble_import', () => const BubbleImportScreen());
  page('own_sheet', () => const OwnSheetPage());
  page('course_hub', () => const TeacherExamHubScreen(courseId: 3, courseTitle: 'رياضيات ٣'));
}
