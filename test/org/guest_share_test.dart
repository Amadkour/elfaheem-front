// Guest share links open straight to the video or the meeting (D-840 – D-844): the links route to the guest pages
// with no session (`/s/video/v_…`, `/s/record/g_…`, `/live/<token>`, each also under the web app's `/app/`), the web
// start honours them signed out, the guest page calls ONLY public routes (auth: false, no Authorization header even
// with a stale session in storage), holds the login redirect off while open, keeps the screen protected, and shows
// the soft sign-up card to a signed-out guest.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/guest_link_visit.dart';
import 'package:flutter_education_app/core/screen_security.dart';
import 'package:flutter_education_app/core/share/app_links.dart';
import 'package:flutter_education_app/features/guest/guest_live_api.dart';
import 'package:flutter_education_app/features/records/guest_video_parts.dart';
import 'package:flutter_education_app/features/records/record_guest_page.dart';
import 'package:flutter_education_app/features/records/records_api.dart' show RecordPlay;
import 'package:flutter_education_app/features/records/records_guests_api.dart';
import 'package:flutter_education_app/features/records/records_guests_parts.dart' show GuestRecordView;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart';
import 'package:flutter_education_app/utils/web_entry_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart' show layoutHost;

const _video = 'v_AbCdEfGhIjKlMnOpQrStUvWxYz012345';

/// What main.dart's router opens for a route — the same tests, in the same order (`_router`).
String? guestPageFor(String route) {
  if (guestLiveTokenFromRoute(route) != null) return 'GuestLivePage';
  final l = AppLink.parse(route);
  if (l != null && l.kind == AppLinkKind.record && isGuestRecordToken(l.token)) return 'GuestRecordPage(record)';
  if (l != null && l.kind == AppLinkKind.video) return 'GuestRecordPage(video)';
  return null;
}

/// A guest API that answers from a closure: no network, and it remembers the pass the page handed it.
class _FakeGuestApi extends GuestRecordApi {
  _FakeGuestApi({required this.onCard, this.onUnlock, this.onPlay});
  final GuestRecordCard Function(String? pass) onCard;
  final Future<String?> Function(String code)? onUnlock;
  final Never Function()? onPlay;
  String? held;
  final seenPass = <String?>[];
  final codes = <String>[];

  @override
  String? get pass => held;
  @override
  set pass(String? v) => held = v;

  @override
  Future<GuestRecordCard> card(String token) async {
    seenPass.add(held);
    return onCard(held);
  }

  @override
  Future<RecordPlay> play(String token) async => onPlay != null ? onPlay!() : const RecordPlay(url: 'https://x/y.mp4');

  @override
  Future<String?> unlock(String token, String code) async {
    codes.add(code);
    return onUnlock == null ? null : onUnlock!(code);
  }
}

const _course = {
  'id': 7,
  'name_ar': 'فيزياء',
  'name_en': 'Physics 3',
  'is_free': false,
  'price': 500,
  'final_price': 400,
  'currency': 'EGP',
  'teacher': {'name': 'Dr. T', 'username': 'drt'},
};

Map<String, dynamic> _json({Map<String, dynamic> extra = const {}}) => {
      'title': 'Lesson one',
      'owner': {'name': 'Dr. T'},
      'personal': false,
      'kind': 'video',
      ...extra,
    };

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

Widget _page(GuestRecordApi api, {String token = _video, GuestMediaKind kind = GuestMediaKind.video}) =>
    layoutHost(GuestRecordPage(key: UniqueKey(), token: token, kind: kind, api: api, signedIn: true), scale: 1);

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    GuestLinkVisit.reset();
  });

  group('routes', () {
    test('every guest link resolves to its guest page, root form and under /app/', () {
      for (final (route, page) in [
        ('/s/video/$_video', 'GuestRecordPage(video)'),
        ('/app/s/video/$_video', 'GuestRecordPage(video)'),
        ('/s/record/g_abcdefghijklmnop', 'GuestRecordPage(record)'),
        ('/app/s/record/g_abcdefghijklmnop', 'GuestRecordPage(record)'),
        ('/live/tok123', 'GuestLivePage'),
        ('/app/live/tok123', 'GuestLivePage'),
      ]) {
        expect(guestPageFor(route), page, reason: route);
      }
      expect(guestLiveTokenFromRoute('/app/live/tok123'), 'tok123');
      expect(guestLiveTokenFromRoute('/x/live/tok123'), isNull);
      // a material id is never a video link, nor is a token without its kind marker
      expect(AppLink.parse('/s/video/123'), isNull);
      expect(AppLink.parse('/s/video/g_abcdefghijklmnop'), isNull);
      expect(AppLink.parse('/s/video/v_short'), isNull);
      expect(const AppLink.video(_video).route, '/s/video/$_video');
      expect(AppLink.parse(const AppLink.video(_video).url()), const AppLink.video(_video));
    });

    test('the web start opens a guest link signed out, straight (no login first, no home under it)', () {
      bool isLink(String r) => guestPageFor(r) != null;
      for (final entry in ['/s/video/$_video', '/s/record/g_abcdefghijklmnop', '/live/tok123']) {
        final e = resolveWebEntry(entry, signedIn: false, home: '/login', isLink: isLink);
        expect(e?.route, entry);
        expect(e?.overHome, isFalse);
        expect(needsSignInFirst(entry), isFalse, reason: entry);
      }
      // the browser URL under the web app's folder
      expect(webEntryRouteFromUri(Uri.parse('https://alfheemacademy.com/app/s/video/$_video'), basePath: '/app/'), '/s/video/$_video');
    });
  });

  group('parsing', () {
    test("a course video's card and a record's open link", () {
      final c = GuestRecordCard.fromJson({
        'title': 'Lesson',
        'subtitle': 'فيزياء',
        'subtitle_en': 'Physics',
        'owner': {'name': 'T'},
        'personal': false,
        'kind': 'video',
      });
      expect((c.subtitle, c.personal, c.video), ('Physics', false, true));
      final r = GuestRecordCard.fromJson({'title': 'Rec'});
      expect((r.personal, r.video), (true, false)); // an older server: a personal recording link
      final g = recordGuestsFrom({
        'guests': [
          {'id': 1, 'kind': 'link', 'email': null, 'token': 'g_x1234567890', 'link': 'https://x/s/record/g_x1234567890'},
          {'id': 2, 'kind': 'email', 'email': 'a@b.co', 'token': 'g_y1234567890'},
        ]
      });
      expect([for (final x in g) (x.id, x.openLink)], [(1, true), (2, false)]);
      final l = MaterialGuestLinks.fromJson({
        'links': [
          {'id': 3, 'token': _video, 'link': 'https://alfheemacademy.com/s/video/$_video', 'expires_at': null, 'views': 2},
        ],
        'created': {'id': 3, 'token': _video, 'link': 'https://alfheemacademy.com/s/video/$_video'},
      });
      expect((l.links.single.views, l.created?.id, l.enabled), (2, 3, true));
      expect(guestRecordErrorText(const ApiException(message: 'x', statusCode: 404, code: 'link_not_found')), contains('not available'));
    });

    test('the login redirect is held off while a guest page is open', () {
      final a = Object(), b = Object();
      expect(GuestLinkVisit.active, isFalse);
      GuestLinkVisit.enter(a);
      GuestLinkVisit.enter(b);
      GuestLinkVisit.leave(a);
      expect(GuestLinkVisit.active, isTrue);
      GuestLinkVisit.leave(b);
      expect(GuestLinkVisit.active, isFalse);
    });
  });

  group('the guest page, no session', () {
    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins(accessToken: 'a-stale-token-left-in-this-browser');
    });

    testWidgets('a course video link: only public calls, no Authorization, protected, the card + sign-up', (t) async {
      final calls = <(String, Object?, Object?)>[];
      FakeHandler rec(Object? body) => (o) {
            calls.add(('${o.method} ${o.path}', o.extra['auth'], o.headers['Authorization']));
            return body;
          };
      final fake = FakeApi({
        'GET /api/v1/public/videos/$_video': rec({
          'title': "Newton's laws",
          'subtitle': 'Physics',
          'owner': {'name': 'Course Teacher'},
          'duration_seconds': 95,
          'personal': false,
          'kind': 'video',
        }),
      }, latency: const Duration(milliseconds: 1), fallback: (o) {
        calls.add(('${o.method} ${o.path}', o.extra['auth'], o.headers['Authorization']));
        return const FakeResponse(401, {'detail': 'Not authenticated'});
      })
        ..install();
      addTearDown(fake.uninstall);
      final protectCalls = <String>[];
      ScreenSecurity.instance.debugPlatform = (call, _) async => protectCalls.add(call);
      addTearDown(() => ScreenSecurity.instance.debugPlatform = null);

      await t.pumpWidget(layoutHost(const GuestRecordPage(token: _video, kind: GuestMediaKind.video), scale: 1));
      expect(GuestLinkVisit.active, isTrue);
      expect(ScreenSecurity.instance.isProtected, isTrue);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(find.text("Newton's laws"), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_link.cta')), findsOneWidget);
      expect(calls, isNotEmpty);
      for (final c in calls) {
        expect(c.$1, startsWith('GET /api/v1/public/'), reason: 'an authenticated call: ${c.$1}');
        expect((c.$2, c.$3), (false, null), reason: c.$1);
      }
      await t.pumpWidget(const SizedBox());
      expect((GuestLinkVisit.active, ScreenSecurity.instance.isProtected), (false, false));
    });

    testWidgets('a revoked / unknown link: one calm "not available", no sign-in wall', (t) async {
      final fake = FakeApi({}, latency: const Duration(milliseconds: 1), fallback: (o) => const FakeResponse(404, {
            'detail': {'code': 'link_not_found', 'message': 'x'}
          }))
        ..install();
      addTearDown(fake.uninstall);
      ScreenSecurity.instance.debugPlatform = (_, _) async {};
      addTearDown(() => ScreenSecurity.instance.debugPlatform = null);
      await t.pumpWidget(layoutHost(const GuestRecordPage(token: _video, kind: GuestMediaKind.video, signedIn: true), scale: 1));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(find.text('Link not available'), findsOneWidget);
      expect(find.byKey(const ValueKey('guest_link.cta')), findsNothing); // signed in: no card
      expect(fake.calls.every((c) => c.path.startsWith('/api/v1/public/videos/')), isTrue);
      await t.pumpWidget(const SizedBox());
    });
    group('G2: the course, the teacher and the access code', () {
      setUp(() {
        ScreenSecurity.instance.debugPlatform = (_, _) async {};
      });
      tearDown(() => ScreenSecurity.instance.debugPlatform = null);

      testWidgets('a lesson with a course: the course card and the next row under the player', (t) async {
        final api = _FakeGuestApi(onCard: (_) => GuestRecordCard.fromJson(_json(extra: {
              'course': _course,
              'next_courses': [
                {..._course, 'id': 8, 'name_en': 'Physics 4'},
              ],
              'teacher_username': 'drt',
            })));
        await t.pumpWidget(_page(api));
        await _settle(t);
        expect(find.byWidgetPredicate((w) => w is GuestCourseCard && !w.compact), findsOneWidget);
        expect(find.byType(GuestNextCourses), findsOneWidget);
        expect(find.byType(GuestTeacherLink), findsNothing);
        expect(find.byType(GuestCodeGate), findsNothing);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('no course but a username: the teacher link; neither: nothing; key off or a g_ link: nothing', (t) async {
        Future<void> open(Map<String, dynamic> extra, {String token = _video, GuestMediaKind kind = GuestMediaKind.video}) async {
          final api = _FakeGuestApi(onCard: (_) => GuestRecordCard.fromJson(_json(extra: extra)));
          await t.pumpWidget(_page(api, token: token, kind: kind));
          await _settle(t);
        }

        await open({'teacher_username': 'drt'});
        expect(find.byType(GuestTeacherLink), findsOneWidget);
        expect(find.byType(GuestCourseCard), findsNothing);
        await open({});
        expect((find.byType(GuestTeacherLink).evaluate().length, find.byType(GuestCourseCard).evaluate().length), (0, 0));
        AppConfig.disableList = [kGuestRecommendFeatureKey];
        await open({'course': _course, 'teacher_username': 'drt'});
        expect((find.byType(GuestTeacherLink).evaluate().length, find.byType(GuestCourseCard).evaluate().length), (0, 0));
        AppConfig.disableList = [];
        await open({'course': _course, 'kind': 'record'}, token: 'g_abcdefghijklmnop', kind: GuestMediaKind.record); // a recording: no course block
        expect(find.byType(GuestCourseCard), findsNothing);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('a coded link: the gate only; wrong code, then the right one opens the card; the pass is held after', (t) async {
        var attempts = 0;
        final api = _FakeGuestApi(
          onCard: (pass) => pass == null
              ? GuestRecordCard.fromJson({'title': 'Lesson one', 'owner': {'name': 'Dr. T'}, 'kind': 'video', 'needs_code': true})
              : GuestRecordCard.fromJson(_json(extra: {'course': _course})),
          onUnlock: (code) async {
            attempts++;
            if (code != '123456') throw const ApiException(message: 'x', statusCode: 403, code: 'bad_code');
            return 'PASS1';
          },
        );
        await t.pumpWidget(_page(api));
        await _settle(t);
        expect(find.byType(GuestCodeGate), findsOneWidget);
        expect(find.byType(GuestRecordView), findsNothing); // no card, no player, no course
        expect(find.byKey(const ValueKey('records.guest.play')), findsNothing);
        expect(api.held, isNull);
        await t.enterText(find.byKey(const ValueKey('gv.code.field')), '000000');
        await t.tap(find.byKey(const ValueKey('gv.code.open')));
        await _settle(t);
        expect(find.text('That code is not right. Please try again.'), findsOneWidget);
        expect((api.held, find.byType(GuestCodeGate).evaluate().length), (null, 1));
        await t.enterText(find.byKey(const ValueKey('gv.code.field')), '123456');
        await t.tap(find.byKey(const ValueKey('gv.code.open')));
        await _settle(t);
        expect(attempts, 2);
        expect(api.held, 'PASS1');
        expect(api.seenPass, [null, 'PASS1']); // the reload carried the pass, the first card did not
        expect(find.byType(GuestCodeGate), findsNothing);
        expect(find.byWidgetPredicate((w) => w is GuestCourseCard && !w.compact), findsOneWidget);
        expect(find.text('Lesson one'), findsWidgets);
        await t.pumpWidget(const SizedBox());
        expect(api.held, isNull); // gone with the page
      });

      testWidgets('too many tries: the field locks and says to wait', (t) async {
        final api = _FakeGuestApi(
          onCard: (_) => GuestRecordCard.fromJson({'title': 'Lesson one', 'kind': 'video', 'needs_code': true}),
          onUnlock: (_) async => throw const ApiException(message: 'x', statusCode: 429, code: 'too_many_attempts'),
        );
        await t.pumpWidget(_page(api));
        await _settle(t);
        await t.enterText(find.byKey(const ValueKey('gv.code.field')), '123456');
        await t.tap(find.byKey(const ValueKey('gv.code.open')));
        await _settle(t);
        expect(find.byKey(const ValueKey('gv.code.locked')), findsOneWidget);
        await t.pumpWidget(const SizedBox()); // disposes the page and its 30 s timer
      });

      testWidgets('code_required on Play (the code changed): back to the gate, the pass dropped, "changed" said', (t) async {
        final api = _FakeGuestApi(
          onCard: (pass) => pass == null
              ? GuestRecordCard.fromJson({'title': 'Lesson one', 'kind': 'video', 'needs_code': true})
              : GuestRecordCard.fromJson(_json()),
          onUnlock: (_) async => 'PASS1',
          onPlay: () => throw const ApiException(message: 'x', statusCode: 403, code: 'code_required'),
        );
        await t.pumpWidget(_page(api));
        await _settle(t);
        await t.enterText(find.byKey(const ValueKey('gv.code.field')), '123456');
        await t.tap(find.byKey(const ValueKey('gv.code.open')));
        await _settle(t);
        expect(api.held, 'PASS1');
        await t.tap(find.byKey(const ValueKey('records.guest.play')));
        await _settle(t);
        expect(api.held, isNull);
        expect(find.byType(GuestCodeGate), findsOneWidget);
        expect(find.text('The access code changed. Please enter the new one.'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('an uncoded link never gates, and a g_ link is as before', (t) async {
        final api = _FakeGuestApi(onCard: (_) => GuestRecordCard.fromJson(_json()));
        await t.pumpWidget(_page(api));
        await _settle(t);
        expect(find.byType(GuestCodeGate), findsNothing);
        expect(find.byKey(const ValueKey('records.guest.play')), findsOneWidget);
        final rec = _FakeGuestApi(onCard: (_) => GuestRecordCard.fromJson({'title': 'Rec', 'owner': {'name': 'T'}}));
        await t.pumpWidget(_page(rec, token: 'g_abcdefghijklmnop', kind: GuestMediaKind.record));
        await _settle(t);
        expect(find.byType(GuestCodeGate), findsNothing);
        expect(rec.codes, isEmpty);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('the real API: X-Guest-Pass goes out only after unlock, always auth: false', (t) async {
        final seen = <(String, Object?, String?)>[];
        var unlocked = false;
        final fake = FakeApi({
          'GET /api/v1/public/videos/$_video': (o) {
            seen.add(('GET', o.extra['auth'], o.headers['X-Guest-Pass'] as String?));
            return unlocked ? _json() : {'title': 'Lesson one', 'owner': {'name': 'Dr. T'}, 'kind': 'video', 'needs_code': true};
          },
          'POST /api/v1/public/videos/$_video/unlock': (o) {
            seen.add(('UNLOCK', o.extra['auth'], o.headers['X-Guest-Pass'] as String?));
            unlocked = true;
            return {'pass': 'P-1', 'expires_in': 43200};
          },
        }, latency: const Duration(milliseconds: 1))
          ..install();
        addTearDown(fake.uninstall);
        await t.pumpWidget(layoutHost(const GuestRecordPage(token: _video, kind: GuestMediaKind.video, signedIn: true), scale: 1));
        await _settle(t);
        expect(find.byType(GuestCodeGate), findsOneWidget);
        await t.enterText(find.byKey(const ValueKey('gv.code.field')), '123456');
        await t.tap(find.byKey(const ValueKey('gv.code.open')));
        await _settle(t);
        expect(seen, [('GET', false, null), ('UNLOCK', false, null), ('GET', false, 'P-1')]);
        expect(find.byType(GuestCodeGate), findsNothing);
        await t.pumpWidget(const SizedBox());
      });
    });
  });
}
