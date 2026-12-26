// QA round 2, fix group F4 (core routing of the course packages): the teacher's badge follows the booking event
// (F03), a notification tap opens the bookings on the right filter (F15) and the parent on the child the link names
// (B3 #3), `/packages/<id>` is a page of its own so a reload reopens it (F17), and a sign-in by a role that never
// opens the booking sheet drops the remembered package (F17).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show kDeferredQuietTime;
import 'package:flutter_education_app/core/routing/pending_intent.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

class _Pushes extends NavigatorObserver {
  final names = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name ?? '<unnamed>');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Pushes pushes;
  late MyAuthProvider auth;

  Future<void> pumpApp(WidgetTester tester, String role) async {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    await storage.saveUser({'id': 7, 'name': 'Test', 'gmail': 'u@example.com', 'role': role});
    await ApiClient.instance.saveTokens(access: 'a', refresh: 'r');
    auth = MyAuthProvider(storage: storage);
    pushes = _Pushes();
    final theme = ThemeConfigProvider(api: ApiClient());
    await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(
      value: auth,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        navigatorObservers: [pushes],
        builder: (_, w) => ThemeConfigScope(provider: theme, child: w!), // the progress bar of a loading part reads its colours
        onGenerateRoute: (s) => MaterialPageRoute(settings: s, builder: (_) => const SizedBox()),
      ),
    ));
    pushes.names.clear();
  }

  /// Runs [open] up to its first push, records where it went, and pops back before any page is built.
  Future<List<String>> landing(WidgetTester tester, FutureOr<void> Function() open) async {
    pushes.names.clear();
    unawaited(Future.sync(open));
    for (var i = 0; i < 10; i++) {
      await tester.idle();
    }
    final out = List.of(pushes.names);
    navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await tester.pump();
    await tester.pump(kDeferredQuietTime); // a tap that loads a part waits this long before its progress bar
    return out;
  }

  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    PendingIntent.clock = DateTime.now;
  });

  test('1 (F03): the badges reload on a package booking event, and on what they already followed', () {
    expect(AttentionService.refreshEvents, contains(LiveEvents.packageRequestUpdated));
    expect(AttentionService.refreshEvents, contains(LiveEvents.attentionChanged));
    expect(AttentionService.refreshEvents, containsAll(LiveEvents.silentTypes));
  });

  group('2 (F15): the bookings filter a tap opens', () {
    test('a request, or a link with no status (the «طلبات حجز» item) → the waiting requests', () {
      expect(AppNavigator.packageBookingsFilterOf({'status': 'requested'}), 'requested');
      expect(AppNavigator.packageBookingsFilterOf(const {}), 'requested');
      expect(AppNavigator.packageBookingsFilterOf({'module': 'course_packages', 'course_id': 4}), 'requested');
      expect(AppNavigator.packageBookingsFilterOf({'data': {'status': 'requested'}}), 'requested');
    });

    test('a payment, a cancellation, an expiry → every open booking (course_packages included)', () {
      for (final s in ['active', 'pending_payment', 'cancelled', 'expired', 'approved']) {
        expect(AppNavigator.packageBookingsFilterOf({'module': 'course_packages', 'status': s}), 'open', reason: s);
      }
      expect(AppNavigator.packageBookingsFilterOf({'data': {'status': 'active'}}), 'open', reason: 'a push payload');
    });

    test("the parent's child: child_id as sent, else student_id; none = every child", () {
      expect(AppNavigator.parentChildOf({'child_id': 5, 'student_id': 9}), 5);
      expect(AppNavigator.parentChildOf({'student_id': '9'}), 9);
      expect(AppNavigator.parentChildOf({'action': {'child_id': 11}}), 11);
      expect(AppNavigator.parentChildOf({'child_id': ''}), isNull);
      expect(AppNavigator.parentChildOf(const {}), isNull);
    });
  });

  group('2: where a parent lands', () {
    testWidgets('the target answer (child_id) and a package push (student_id) open that child', (tester) async {
      await pumpApp(tester, 'parent');
      expect(await landing(tester, () => AppNavigator.openModule('parent_packages', targetId: 4, data: {'child_id': 5, 'course_id': 4})),
          ['/parent/children/5/packages']);
      expect(
          await landing(tester,
              () => AppNavigator.openModule('package', targetId: 3, data: {'type': 'package_request_updated', 'package_id': 3, 'student_id': 9})),
          ['/parent/children/9/packages']);
      expect(await landing(tester, () => AppNavigator.openModule('parent_packages', data: const {})), ['/parent/packages']);
    });
  });

  group('3 (F17): /packages/<id> is a page of its own', () {
    test('the URL matches the package page (stable id), the id is read back', () {
      final m = AppRoutes.match('/packages/12')!;
      expect(m.id, 'package.page');
      expect(m.intParam('packageId'), 12);
      expect(AppRoutes.location('package.page', {'packageId': 12}), '/packages/12');
      expect(AppRoutes.locationOf('/packages/12', null), '/packages/12', reason: 'a pushed package page keeps its URL');
    });

    test('other /packages shapes still fall back to the teachers hub', () {
      expect(AppRoutes.match('/packages'), isNull);
      expect(AppRoutes.match('/packages/12/x'), isNull);
      expect(AppRoutes.hubTabOf('/packages/12/x'), 'teachers');
      expect(AppRoutes.hubTabOf('/packages/3'), 'teachers');
    });
  });

  group('4 (F17): a non-student sign-in drops the remembered package', () {
    for (final role in ['teacher', 'parent', 'admin']) {
      testWidgets(role, (tester) async {
        await pumpApp(tester, role);
        await PendingIntent.save(PendingIntent.forPackage('7', 3));
        await landing(tester, () => auth.resumePendingIntent(navigatorKey.currentState!));
        expect(PendingIntent.takeResumedPackage('7'), isNull, reason: 'nothing stays in memory');
        expect(await PendingIntent.peek(), isNull);
      });
    }

    testWidgets('a student keeps it for the course page that opens', (tester) async {
      await pumpApp(tester, 'student');
      await PendingIntent.save(PendingIntent.forPackage('7', 3));
      expect(await landing(tester, () => auth.resumePendingIntent(navigatorKey.currentState!)), ['/courses/7']);
      expect(PendingIntent.takeResumedPackage('7'), 3);
    });
  });
}
