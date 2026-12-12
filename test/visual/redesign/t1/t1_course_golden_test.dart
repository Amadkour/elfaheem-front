// VISUAL review renders of the redesigned T1 course page (Tea1Course: overview, draft, sessions, the new-session
// sheet, add material, captions, guest link, the upload bar, the session menu): 390x844 and 1360x900, Arabic,
// light, CAST demo data (test/support/redesign/t1_course_fakes.dart). Compared by eye with
// D:/platform/redesign-ref/ref/teacher/026..034_*.png. Not a CI suite.
//
//   flutter test test/visual/redesign/t1/t1_course_golden_test.dart --update-goldens [--plain-name sessions]
@Tags(['visual'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_education_app/design/app_kit.dart' show showAppSheet;
import 'package:flutter_education_app/features/home/student/models.dart' show TeacherSessionItem;
import 'package:flutter_education_app/features/guest/guest_live_api.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/guest_link_sheet.dart';
import 'package:flutter_education_app/features/upload/upload_progress_footer.dart';
import 'package:flutter_education_app/features/upload/upload_task.dart';
import 'package:flutter_education_app/features/sessions/material/components/add_material_sheet.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';
import 'package:flutter_education_app/features/sessions/material/material_guest_links_sheet.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/session_form_sheet.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/redesign/t1_course_fakes.dart';
import '../../../support/redesign/t2_fakes.dart';
import '../kit_golden_harness.dart';

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  Future<void> render(WidgetTester tester, String name, Widget Function() build, {bool draft = false, bool root = false, Future<void> Function(WidgetTester)? act}) async {
    await t2SetUp(t1Api(draft: draft));
    await kitRender(tester, 't1/course_$name', build, storage: storage, langs: const ['ar'], modes: const [false], scaffold: false, act: act, root: root, grow: !root);
  }

  Widget page({bool draft = false, String? tab}) => ChangeNotifierProvider(
        create: (_) => TeacherCourseScreenProvider(initialCourse: t1Course(draft: draft)),
        child: TeacherSessionsScreen(initialTab: tab),
      );

  testWidgets('t1 course overview', (t) => render(t, 'overview', () => page()));
  testWidgets('t1 course draft', (t) => render(t, 'draft', () => page(draft: true), draft: true));
  testWidgets('t1 course sessions', (t) => render(t, 'sessions', () => page(tab: 'sessions'), act: (t) async {
        final row = find.text('المتتابعات الهندسية').last;
        await t.ensureVisible(row);
        await t.tap(row);
      }));
  testWidgets('t1 course options', (t) => render(t, 'options', () => page(tab: 'sessions'), root: true, act: (t) async {
        final menu = find.byKey(const ValueKey('session_menu.102'));
        await t.ensureVisible(menu);
        await t.pump();
        await t.tap(menu);
      }));

  BuildContext on(WidgetTester t) => t.element(find.byType(TeacherSessionsScreen));
  Widget sessions() => page(tab: 'sessions');

  testWidgets('t1 course sform', (t) => render(t, 'sform', sessions, root: true, act: (t) async {
        unawaited(showSessionFormSheet(
          on(t),
          draft: TeacherSessionItem.fromJson({
            'id': 0,
            'course_id': 41,
            'name': 'المتتابعات الهندسية',
            'description': 'الحد العام ومجموع متتابعة هندسية منتهية، مع تطبيقات من أسئلة الامتحان.',
            'type': 'live',
            'scheduled_at': '2026-11-24T17:30:00',
            'duration_minutes': 50,
            'record_enabled': true,
            'order': 3,
          }),
        ));
      }));

  testWidgets('t1 course material', (t) => render(t, 'material', sessions, root: true, act: (t) async {
        final context = on(t);
        unawaited(showAddMaterialSheet(context, sessionId: 102, preview: (name: 'شرائح المتتابعات الهندسية.pdf', size: 4404019)));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).first, 'شرائح الفصل الثالث');
      }));

  testWidgets('t1 course captions', (t) => render(t, 'captions', sessions, root: true, act: (t) async {
        unawaited(showMaterialCaptionsSheet(
          on(t),
          sessionId: 102,
          materialId: 1,
          title: 'شرح المتتابعات الحسابية',
          subtitle: 'فيديو، ٤٢:١٠، الحصة ٣',
          state: MaterialCaptionsState.ready,
          captionsUrl: 'https://alfheemacademy.com/c.vtt',
          loadCues: (_) async => const [
            (from: Duration(minutes: 12, seconds: 4), to: Duration(minutes: 12, seconds: 9), text: 'ونلاحظ الآن أن الفرق بين أي حدّين متتاليين ثابت…'),
            (from: Duration(minutes: 12, seconds: 9), to: Duration(minutes: 12, seconds: 15), text: 'هذا الفرق نسمّيه أساس المتتابعة ونرمز له بالرمز د.'),
          ],
          onUpload: () {},
          onGenerate: () {},
          onRemove: () {},
          api: _GuestLinksFake(),
        ));
      }));

  testWidgets('t1 course guest', (t) => render(t, 'guest', sessions, root: true, act: (t) async {
        unawaited(showAppSheet<void>(on(t), (_) => _guest()));
      }));

  testWidgets('t1 course uploads', (t) {
    UploadTask task(String name, int sent, UploadStatus st) => UploadTask(
          sessionId: 100,
          fileName: name,
          cancelToken: CancelToken(),
          dio: Dio(),
          path: '/x',
          endpoint: '/x',
          fields: const {},
        )
          ..sentBytes = sent
          ..totalBytes = 100
          ..canRetry = st == UploadStatus.failed
          ..status = st;
    return render(
      t,
      'uploads',
      () => Column(children: [
        Expanded(child: sessions()),
        UploadProgressFooterView(
          tasks: [
            task('ملخص الوحدة الثالثة.pdf', 100, UploadStatus.success),
            task('شرح الدوال الأسية.mp4', 64, UploadStatus.uploading),
            task('حل تمارين الوحدة.jpg', 38, UploadStatus.failed),
          ],
          expanded: true,
          overallProgress: 0.67,
          activeCount: 1,
          onToggle: () {},
          onCancel: (_) {},
          onRetry: (_) {},
          onDismiss: (_) {},
        ),
      ]),
      root: true,
    );
  });
}

Widget _guest() => GuestLinkBody(
      loading: false,
      busy: false,
      error: null,
      subtitle: 'المتتابعات الهندسية، اليوم ٧:٣٠ م',
      link: const GuestLink(url: 'https://alfheemacademy.com/g/ra3-7KQ2x', token: 'ra3', canPublish: false, maxGuests: 10, guestsJoined: 2, hasPin: true),
      canPublish: false,
      maxGuestsController: TextEditingController(text: '10'),
      pinController: TextEditingController(),
      showQr: false,
      joins: [
        GuestJoinRecord(identity: 'g1', name: 'خالد منصور (ولي أمر كريم)', joinedAt: DateTime.utc(2026, 11, 24, 17, 34)),
        GuestJoinRecord(identity: 'g2', name: 'أ. عبد الرحمن (مشرف)', joinedAt: DateTime.utc(2026, 11, 24, 17, 40)),
      ],
      joinsTotal: 2,
      onRetry: () {},
      onCanPublishChanged: (_) {},
      onCreate: () {},
      onCopy: () {},
      onShare: () {},
      onToggleQr: () {},
      onEditPin: () {},
      onSaveSettings: () {},
      onRemovePin: () {},
      onRotate: () {},
      onRevoke: () {},
      onRefreshJoins: () {},
    );

class _GuestLinksFake implements MaterialGuestLinksApi {
  static final _links = MaterialGuestLinks(links: [
    MaterialGuestLink(
      id: 1,
      token: 'a',
      link: 'https://alfheemacademy.com/v/7K2xQ9mP',
      expiresAt: DateTime.now().toUtc().add(const Duration(days: 5, hours: 1)),
      views: 12,
      openedAt: DateTime.utc(2026, 11, 26),
    ),
    const MaterialGuestLink(id: 2, token: 'b', link: 'https://alfheemacademy.com/v/p4Lm8Ab1'),
  ]);

  @override
  Future<MaterialGuestLinks> list(int sessionId, int materialId) async => _links;

  @override
  Future<MaterialGuestLinks> create(int sessionId, int materialId, {int? expiresDays}) async => _links;

  @override
  Future<MaterialGuestLinks> revoke(int sessionId, int materialId, int linkId) async => _links;
}
