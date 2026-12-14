// «فيديوهات مُشاركة» (D-2331 … D-2333, G3): the page, the card and both sheets through the layout harness (320×640
// and 1400×900, ar / en, text 1.3), ONE list call on open, the expiry edited once with the row updated from the
// answer, the code shown once and gone when the sheet closes, Change / Remove asking first, `materials.guest_code`
// off hiding set / change but keeping Remove, revoke removing the row, and Add / Delete offered only on share-only.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_page.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_parts.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _now = DateTime.utc(2026, 12, 13, 10);

SharedVideo sv(int id,
        {bool shareOnly = false,
        bool hasCode = false,
        bool expired = false,
        DateTime? expiresAt,
        int views = 0,
        String? title,
        String session = 'Class 1 — Algebra'}) =>
    SharedVideo(
      id: id,
      token: 'v_${'a' * 31}$id',
      link: 'https://alfheemacademy.com/s/video/v_${'a' * 31}$id',
      kind: shareOnly ? SharedVideoKind.draft : SharedVideoKind.material,
      draftId: shareOnly ? 100 + id : null,
      materialId: shareOnly ? null : 200 + id,
      sessionId: 7,
      sessionName: session,
      title: title ?? 'Lesson $id',
      durationSeconds: 754,
      shareOnly: shareOnly,
      views: views,
      lastOpenedAt: views > 0 ? DateTime.utc(2026, 12, 12, 18) : null,
      expiresAt: expiresAt,
      expired: expired,
      hasCode: hasCode,
      codeSetAt: hasCode ? DateTime.utc(2026, 12, 10, 9) : null,
    );

class FakeSharedVideosApi implements SharedVideosApi {
  FakeSharedVideosApi(this.items);

  List<SharedVideo> items;
  final calls = <String>[];

  SharedVideo _of(int id) => items.firstWhere((v) => v.id == id);

  SharedVideo _with(SharedVideo v, {DateTime? expiresAt, bool? expired, bool? hasCode}) => SharedVideo(
        id: v.id,
        token: v.token,
        link: v.link,
        kind: v.kind,
        draftId: v.draftId,
        materialId: v.materialId,
        sessionId: v.sessionId,
        sessionName: v.sessionName,
        title: v.title,
        shareOnly: v.shareOnly,
        views: v.views,
        expiresAt: expiresAt ?? v.expiresAt,
        expired: expired ?? v.expired,
        hasCode: hasCode ?? v.hasCode,
        codeSetAt: (hasCode ?? v.hasCode) ? _now : null,
      );

  @override
  Future<List<SharedVideo>> list(int courseId) async {
    calls.add('list $courseId');
    return items;
  }

  @override
  Future<SharedVideo> setExpiry(int linkId, int? days) async {
    calls.add('expiry $linkId $days');
    return _with(_of(linkId), expiresAt: days == null ? null : _now.add(Duration(days: days)), expired: false);
  }

  @override
  Future<void> revoke(int linkId) async => calls.add('revoke $linkId');

  @override
  Future<(SharedVideo, String)> setCode(int linkId, {String? code}) async {
    calls.add('code $linkId ${code ?? 'generate'}');
    return (_with(_of(linkId), hasCode: true), code ?? '482913');
  }

  @override
  Future<SharedVideo> removeCode(int linkId) async {
    calls.add('uncode $linkId');
    return _with(_of(linkId), hasCode: false);
  }

  @override
  Future<void> deleteSharedDraft(int draftId) async => calls.add('delete $draftId');

  @override
  Future<void> addToClass(int draftId, {required String title, required int sessionId}) async =>
      calls.add('add $draftId $title $sessionId');
}

List<SharedVideo> fiveLinks() => [
      sv(1, shareOnly: true, views: 12, expiresAt: _now.add(const Duration(days: 2))),
      sv(2, hasCode: true, views: 3, expiresAt: _now.add(const Duration(days: 25)),
          title: 'A very long lesson title that keeps going to test how the card wraps it on a phone'),
      sv(3, expired: true, expiresAt: _now.subtract(const Duration(days: 1)), views: 40),
      sv(4, shareOnly: true, hasCode: true),
      sv(5, expiresAt: _now.add(const Duration(hours: 5)), session: ''),
    ];

Widget _scoped(Widget child) => T2Scope(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child));

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openPage(WidgetTester t, FakeSharedVideosApi api) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1400, 900);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(layoutHost(SharedVideosPage(courseId: 5, courseName: 'Math 1', api: api), scale: 1, scaffold: false));
  await _settle(t);
}

/// Scrolls [f] to the middle of the view (clear of the collapsing header).
Future<void> _show(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await _settle(t);
}

Future<void> _menu(WidgetTester t, int id, SharedVideoAction a) async {
  await _show(t, find.byKey(ValueKey('sv.more.$id')));
  await t.tap(find.byKey(ValueKey('sv.more.$id')));
  await _settle(t);
  await t.tap(find.byKey(ValueKey('sv.action.${a.name}')));
  await _settle(t);
}

/// Taps the confirm dialog's Confirm (the second of its two buttons).
Future<void> _confirm(WidgetTester t) async {
  final dialog = find.byType(Dialog);
  expect(dialog, findsOneWidget);
  final buttons = find.descendant(of: dialog, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton || w.runtimeType.toString() == 'AppButton'));
  await t.tap(buttons.last);
  await _settle(t);
}

void main() {
  setUpAll(() {
    final all = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    all.addAll(json.decode(File('docs/teacher-home/strings/G3.json').readAsStringSync()) as Map<String, dynamic>);
    translation = all;
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    AppTime.nowOverride = () => _now;
  });
  tearDown(() => AppTime.nowOverride = null);

  group('layout', () {
    testWidgets('the page with five links', (t) async {
      await expectNoLayoutErrors(t, () => SharedVideosPage(courseId: 5, courseName: 'Math 1', api: FakeSharedVideosApi(fiveLinks())),
          scaffold: false);
    });

    testWidgets('the page with nothing shared yet', (t) async {
      await expectNoLayoutErrors(t, () => SharedVideosPage(courseId: 5, courseName: 'Math 1', api: FakeSharedVideosApi([])),
          scaffold: false);
    });

    testWidgets('each card alone', (t) async {
      await expectNoLayoutErrors(
          t,
          () => _scoped(Column(children: [
                for (final v in fiveLinks()) SharedVideoCard(video: v, now: _now, onCopy: () {}, onShare: () {}, onMore: () {}, onRenew: () {}),
              ])));
    });

    testWidgets('the actions list, the expiry body and every code stage', (t) async {
      final c = TextEditingController();
      addTearDown(c.dispose);
      final v = fiveLinks()[3];
      await expectNoLayoutErrors(
          t,
          () => _scoped(Column(children: [
                SharedVideoActionsBody(video: v, codeOn: true, onAction: (_) {}),
                SharedVideoExpiryBody(video: fiveLinks()[2], days: 7, now: _now),
                SharedVideoCodeBody(video: fiveLinks()[0], stage: SharedCodeStage.set, controller: c, errorText: 'The code must be 4 to 32 characters'),
                SharedVideoCodeBody(video: v, stage: SharedCodeStage.shown, controller: c, code: 'a-very-long-typed-code-of-32-chr'),
                SharedVideoCodeBody(video: v, stage: SharedCodeStage.coded, controller: c),
              ])));
    });

    testWidgets('both sheets opened from the page', (t) async {
      await expectNoLayoutErrors(t, () => SharedVideosPage(courseId: 5, courseName: 'Math 1', api: FakeSharedVideosApi(fiveLinks())),
          scaffold: false, act: (t) async {
        await _show(t, find.byKey(const ValueKey('sv.renew.3')));
        await t.tap(find.byKey(const ValueKey('sv.renew.3')));
        await _settle(t);
      });
      await expectNoLayoutErrors(t, () => SharedVideosPage(courseId: 5, courseName: 'Math 1', api: FakeSharedVideosApi(fiveLinks())),
          scaffold: false, act: (t) async {
        await _menu(t, 1, SharedVideoAction.code);
      });
    });
  });

  testWidgets('one list call on open, hero figures, filters', (t) async {
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    expect(api.calls, ['list 5']);
    expect(find.text('Shared videos'), findsWidgets);
    expect(find.byKey(const ValueKey('sv.card.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.tag.share_only.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.tag.code.2')), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.tag.expired.3')), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.search')), findsNothing); // 5 ≤ 8
    await t.tap(find.byKey(const ValueKey('sv.filter.shareOnly')));
    await _settle(t);
    expect(find.byKey(const ValueKey('sv.card.2')), findsNothing);
    expect(find.byKey(const ValueKey('sv.card.4')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('sv.filter.expired')));
    await _settle(t);
    expect(find.byKey(const ValueKey('sv.card.3')), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.card.1')), findsNothing);
    expect(api.calls, ['list 5']);
  });

  testWidgets('search shows above eight links', (t) async {
    await _openPage(t, FakeSharedVideosApi([for (var i = 1; i <= 9; i++) sv(i)]));
    expect(find.byKey(const ValueKey('sv.search')), findsOneWidget);
  });

  testWidgets('the expiry is saved once and the row follows the answer', (t) async {
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await t.tap(find.byKey(const ValueKey('sv.renew.3')));
    await _settle(t);
    expect(find.text('Renew the link'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('sv.expiry.30')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('sv.expiry.save')));
    await _settle(t);
    expect(api.calls.where((c) => c.startsWith('expiry')), ['expiry 3 30']);
    expect(find.byKey(const ValueKey('sv.tag.expired.3')), findsNothing);
    expect(find.byKey(const ValueKey('sv.copy.3')), findsOneWidget);
    expect(find.text('Ends in 30 days'), findsOneWidget);
  });

  testWidgets('the code is shown once, then gone; the row gets its lock', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add('${(call.arguments as Map)['text']}');
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await _menu(t, 1, SharedVideoAction.code);
    await t.tap(find.byKey(const ValueKey('sv.code.generate')));
    await _settle(t);
    expect(api.calls.last, 'code 1 generate');
    expect(find.text('482913'), findsOneWidget);
    expect(find.byKey(const ValueKey('sv.tag.code.1')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('sv.code.copy_both')));
    await _settle(t);
    expect(copied.single, contains('482913'));
    expect(copied.single, contains(fiveLinks()[0].link));
    await t.tap(find.byKey(const ValueKey('sv.code.done')));
    await _settle(t);
    expect(find.text('482913'), findsNothing);
    // opened again: the coded face, never the code
    await _menu(t, 1, SharedVideoAction.code);
    expect(find.byKey(const ValueKey('sv.code.remove')), findsOneWidget);
    expect(find.text('482913'), findsNothing);
  });

  testWidgets('a typed code is checked before it is sent', (t) async {
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await _menu(t, 1, SharedVideoAction.code);
    await t.enterText(find.descendant(of: find.byKey(const ValueKey('sv.code.field')), matching: find.byType(EditableText)), 'ab');
    await t.tap(find.byKey(const ValueKey('sv.code.save')));
    await _settle(t);
    expect(api.calls.where((c) => c.startsWith('code')), isEmpty);
    expect(find.text('The code must be 4 to 32 characters'), findsOneWidget);
    await t.enterText(find.descendant(of: find.byKey(const ValueKey('sv.code.field')), matching: find.byType(EditableText)), 'tea-4321');
    await t.tap(find.byKey(const ValueKey('sv.code.save')));
    await _settle(t);
    expect(api.calls.last, 'code 1 tea-4321');
    expect(find.text('tea-4321'), findsOneWidget);
  });

  testWidgets('change asks first, then sets a new one; remove asks first', (t) async {
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await _menu(t, 2, SharedVideoAction.code);
    await t.tap(find.byKey(const ValueKey('sv.code.change')));
    await _settle(t);
    expect(find.text('Everyone watching now is locked out until they type the new code. Continue?'), findsOneWidget);
    await _confirm(t);
    await t.tap(find.byKey(const ValueKey('sv.code.generate')));
    await _settle(t);
    expect(api.calls.last, 'code 2 generate');
    await t.tap(find.byKey(const ValueKey('sv.code.done')));
    await _settle(t);

    await _menu(t, 2, SharedVideoAction.code);
    await t.tap(find.byKey(const ValueKey('sv.code.remove')));
    await _settle(t);
    expect(api.calls.last, isNot('uncode 2'));
    await _confirm(t);
    expect(api.calls.last, 'uncode 2');
    expect(find.byKey(const ValueKey('sv.tag.code.2')), findsNothing);
  });

  testWidgets('materials.guest_code off: no set / change, Remove stays on a coded link', (t) async {
    AppConfig.disableList = [kGuestCodeFeatureKey];
    expect(guestCodeOn, isFalse);
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await t.tap(find.byKey(const ValueKey('sv.more.1')));
    await _settle(t);
    expect(find.byKey(const ValueKey('sv.action.code')), findsNothing);
    Navigator.of(t.element(find.byKey(const ValueKey('sv.action.expiry')))).pop();
    await _settle(t);
    await _menu(t, 2, SharedVideoAction.code);
    expect(find.byKey(const ValueKey('sv.code.change')), findsNothing);
    expect(find.byKey(const ValueKey('sv.code.remove')), findsOneWidget);
  });

  testWidgets('revoke asks, then the row leaves', (t) async {
    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await _menu(t, 2, SharedVideoAction.revoke);
    await _confirm(t);
    expect(api.calls.last, 'revoke 2');
    expect(find.byKey(const ValueKey('sv.card.2')), findsNothing);
  });

  testWidgets('share-only offers Add / Delete; a class material does not', (t) async {
    expect(sharedVideoActions(fiveLinks()[0], codeOn: true),
        [SharedVideoAction.expiry, SharedVideoAction.code, SharedVideoAction.addToClass, SharedVideoAction.revoke, SharedVideoAction.deleteVideo]);
    expect(sharedVideoActions(fiveLinks()[1], codeOn: true), [SharedVideoAction.expiry, SharedVideoAction.code, SharedVideoAction.revoke]);
    expect(sharedVideoActions(fiveLinks()[1], codeOn: false), [SharedVideoAction.expiry, SharedVideoAction.code, SharedVideoAction.revoke]);
    expect(sharedVideoActions(fiveLinks()[4], codeOn: false), [SharedVideoAction.expiry, SharedVideoAction.revoke]);

    final api = FakeSharedVideosApi(fiveLinks());
    await _openPage(t, api);
    await _menu(t, 1, SharedVideoAction.addToClass);
    await _confirm(t);
    expect(api.calls.last, 'add 101 Lesson 1 7');
    expect(find.byKey(const ValueKey('sv.card.1')), findsNothing);
    await _menu(t, 4, SharedVideoAction.deleteVideo);
    await _confirm(t);
    expect(api.calls.last, 'delete 104');
    expect(find.byKey(const ValueKey('sv.card.4')), findsNothing);
  });

  test('expiry, views and opened texts', () {
    expect(sharedVideoExpiryText(sv(1, expiresAt: _now.add(const Duration(days: 2))), _now), 'Ends in 2 days');
    expect(sharedVideoExpiryText(sv(1, expiresAt: _now.add(const Duration(hours: 5))), _now), 'Ends in 5 hours');
    expect(sharedVideoExpiryText(sv(1), _now), 'Never expires');
    expect(sharedVideoExpiryText(sv(1, expired: true), _now), 'Expired');
    expect(sharedVideoViewsText(sv(1)), 'Not opened yet');
    expect(sharedVideoViewsText(sv(1, views: 12)), '12 views');
    expect(sharedVideoOpenedText(sv(1)), isNull);
    AppConfig.lang = 'ar';
    expect(sharedVideoExpiryText(sv(1), _now), 'بلا انتهاء');
    expect(sharedVideoViewsText(sv(1, views: 2)), 'مشاهدتان');
  });
}
