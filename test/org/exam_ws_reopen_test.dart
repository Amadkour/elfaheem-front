// Exams redesign P6 (T11), the whole flow on fake calls: the preview fills the sheet, the answer is the body of
// `POST …/reopen`, the notice's «تراجع» undoes the round; a key that is out blocks the same round and its link withdraws it.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_notice.dart' show appNoticeTopOverlay;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/reopen_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/xw_results_sample.dart';
import '../support/xw_strings.dart';
import '../ui/layout_harness.dart';

const _exam = '/api/v1/exam/exams/9';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  late FakeApi fake;
  final posts = <String, Object?>{};
  var keyOut = true, changed = 0;

  Future<void> start(WidgetTester t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1200, 1800);
    addTearDown(t.view.reset);
    posts.clear();
    changed = 0;
    Object? Function(Object?) keep(String k) => (o) => posts[k] = o;
    fake = FakeApi({
      'GET $_exam/reopen-preview': (_) => xwReopenPreview(key: keyOut),
      'POST $_exam/reopen': (o) {
        keep('reopen')(o.data);
        return {...xwExam(round: 2), 'status': 'published', 'reopen': {'mode': 'new_round', 'round': 2}};
      },
      'POST $_exam/rounds/undo': (o) {
        posts['undo'] = true;
        return {...xwExam(), 'undo': {'current_round': 1, 'status': 'closed'}};
      },
      'POST $_exam/answer-key/withdraw': (o) {
        keep('withdraw')(o.data);
        keyOut = false;
        return {'withdrawn': 40};
      },
    }, latency: const Duration(milliseconds: 5))
      ..install();
    await t.pumpWidget(layoutHost(
        Builder(
            builder: (c) => Center(
                child: TextButton(
                    onPressed: () => openExamReopen(c,
                        facts: ExamWsFacts.fromJson(xwExam(published: true, keySent: keyOut)),
                        now: xwNow,
                        pickEnd: (_, _) async => DateTime.utc(2026, 12, 23, 18),
                        onChanged: () async => changed++),
                    child: const Text('go')))),
        scale: 1));
    appNoticeTopOverlay = () => t.state<NavigatorState>(find.byType(Navigator).first).overlay;
    addTearDown(() => appNoticeTopOverlay = null);
    await t.tap(find.text('go'));
    await settle(t);
  }

  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
    fake.uninstall();
  }

  testWidgets('a new round: the key blocks the same one; the body; undo', (t) async {
    keyOut = true;
    await start(t);
    // the same round is drawn, refused, with its way out
    await t.tap(find.byKey(const ValueKey('xw.reopen.same')), warnIfMissed: false);
    await t.pump();
    expect(find.byKey(const ValueKey('xw.reopen.label')), findsOneWidget);
    expect(find.text('اسحب النموذج أولًا'), findsOneWidget);
    // the window is over: a closing time a week ahead is filled in, so one tap opens it
    expect(t.widget<AppButton>(find.byKey(const ValueKey('xw.reopen.submit'))).onPressed, isNotNull);

    await t.enterText(find.descendant(of: find.byKey(const ValueKey('xw.reopen.label')), matching: find.byType(TextField)), 'إعادة للغائبين');
    await t.tap(find.byKey(const ValueKey('xw.reopen.retake.yes')));
    await t.tap(find.byKey(const ValueKey('xw.reopen.end')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('xw.reopen.submit')));
    await settle(t);
    expect(posts['reopen'], {
      'mode': 'new_round',
      'label': 'إعادة للغائبين',
      'retake': true,
      'unfinished': 'keep',
      'ends_at': '2026-12-23T18:00:00.000Z',
      'shuffle': true,
    });
    expect(changed, 1);
    await t.tap(find.text('تراجع'));
    await settle(t);
    expect(posts['undo'], isTrue);
    expect(changed, 2);
    await finish(t);
  });

  testWidgets('«اسحب النموذج أولًا» withdraws, then the same round can continue', (t) async {
    keyOut = true;
    await start(t);
    await t.tap(find.text('اسحب النموذج أولًا'));
    await settle(t);
    await t.tap(find.text('سحب'));
    await settle(t);
    expect(posts['withdraw'], {'all': true});
    expect(find.byKey(const ValueKey('xw.reopen.same')), findsOneWidget); // asked again
    await t.tap(find.byKey(const ValueKey('xw.reopen.end')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('xw.reopen.submit')));
    await settle(t);
    expect(posts['reopen'], {'mode': 'continue', 'ends_at': '2026-12-23T18:00:00.000Z'});
    await finish(t);
  });
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}
