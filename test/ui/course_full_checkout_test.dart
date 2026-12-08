// Hubs U6: 409 `course_full` at checkout is never "payment failed". `paid: true` (the money arrived after the course
// filled) → "we received your payment, the team is reviewing it"; without it → the course is full, nothing was charged.
// Over FakeApi, through the real EnrollmentScreen and its provider.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_screen.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_widgets.dart' show EnrollScaffold;
import 'package:flutter_education_app/features/payments/enrollment/roadmap_enrollment_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

const _session = '/api/v1/payments/create-web-session';

FakeApi courseFullApi({bool paid = false, String path = _session}) => FakeApi({
      'GET /api/v1/payments/transfer-status': (_) => <String, dynamic>{},
      'GET /api/v1/config': (_) => {
            'provider': 'paymob',
            'currency': 'EGP',
            'payment_methods': [
              {'type': 'card', 'label': 'Card', 'enabled': true},
            ],
          },
      'GET /api/v1/payments/price-options': (_) => {
            'currency': 'EGP',
            'default_plan': 'yearly',
            'options': path == _session
                ? [
                    {'plan': 'yearly', 'duration_days': 365, 'price': 300, 'final_price': 300},
                  ]
                : <Object>[],
          },
      'GET /api/v1/me/notify-me': (_) => {'items': <Object>[]},
      'GET /api/v1/payments/fees/preview': (_) => {'course_price': 300, 'total': 300},
      'POST $path':
          (_) => FakeResponse(409, {
                'detail': {'code': 'course_full', 'message': 'اكتملت', 'message_en': 'Full', if (paid) 'paid': true},
              }),
    }, latency: const Duration(milliseconds: 10));

CourseModel _course(bool paid) => CourseModel.fromJson({'id': 41, 'name': 'النحو من البداية', 'name_ar': 'النحو من البداية', 'name_en': 'Grammar from the start', 'fees': paid ? 300 : 0, 'is_enrolled': false, 'is_published': true});

Future<(EnrollmentProvider, BuildContext)> _open(WidgetTester tester, {required bool paid}) async {
  await tester.pumpWidget(layoutHost(EnrollmentScreen(course: _course(paid)), scale: 1));
  await _frames(tester, 10);
  final ctx = tester.element(find.byType(EnrollScaffold));
  return (ctx.read<EnrollmentProvider>(), ctx);
}

Future<void> _frames(WidgetTester tester, [int n = 20]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The paid course's checkout and the press of its button (also used by the review renders).
Widget courseFullScreen() => EnrollmentScreen(course: _course(true));

Future<void> confirmCheckout(WidgetTester tester) async {
  await _frames(tester, 6);
  final ctx = tester.element(find.byType(EnrollScaffold));
  unawaited(ctx.read<EnrollmentProvider>().confirm(ctx));
  await _frames(tester, 10);
  expect(ctx.read<EnrollmentProvider>().seatRefusal, isNot(SeatRefusal.none));
}

void _neverFailed() {
  for (final k in ['payment_failed_title', 'payment_failed_message_generic', 'payment_session_create_failed', 'try_again_payment']) {
    expect(find.text(k.tr), findsNothing, reason: k);
  }
}

void main() {
  setUpAll(() => translation = {
        ...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>,
        if (File('docs/hubs/strings/new_u6.json').existsSync()) ...jsonDecode(File('docs/hubs/strings/new_u6.json').readAsStringSync()) as Map<String, dynamic>,
      });

  for (final lang in const ['ar', 'en']) {
    for (final free in const [false, true]) {
      testWidgets('${free ? 'free enrol' : 'card checkout'} refused ($lang): full, nothing charged, no "failed"', (tester) async {
        SharedPreferences.setMockInitialValues({});
        mockRequestPlugins();
        final prev = AppConfig.lang;
        AppConfig.lang = lang;
        addTearDown(() => AppConfig.lang = prev);
        final path = free ? '/api/v1/courses/41/enroll' : _session;
        final api = courseFullApi(path: path)..install();
        addTearDown(api.uninstall);
        final (p, ctx) = await _open(tester, paid: !free);
        unawaited(p.confirm(ctx));
        await _frames(tester);
        expect(api.calls.where((c) => c.method == 'POST' && c.path == path), hasLength(1), reason: 'asked once, not retried');
        expect(p.seatRefusal, SeatRefusal.full);
        expect(find.text('u6_course_full_body'.tr), findsOneWidget);
        expect(find.byKey(const ValueKey('notify_me.course_seat')), findsOneWidget);
        _neverFailed();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    testWidgets('paid: true ($lang): we have your payment, the team is reviewing it', (tester) async {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      final prev = AppConfig.lang;
      AppConfig.lang = lang;
      addTearDown(() => AppConfig.lang = prev);
      final api = courseFullApi(paid: true)..install();
      addTearDown(api.uninstall);
      final (p, ctx) = await _open(tester, paid: true);
      unawaited(p.confirm(ctx));
      await _frames(tester);
      expect(p.seatRefusal, SeatRefusal.paidInReview);
      expect(p.step, EnrollStep.pending);
      expect(find.text('u6_paid_full_title'.tr), findsOneWidget);
      expect(find.text('u6_paid_full_body'.tr), findsOneWidget);
      expect(find.text('u6_course_full_body'.tr), findsNothing);
      _neverFailed();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a whole path: a full course in it, unpaid and paid', (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    for (final paid in const [false, true]) {
      final api = FakeApi({
        ...courseFullApi().routes,
        'GET /api/v1/payments/roadmap/41/quote': (_) => FakeResponse(409, {
              'detail': {'code': 'course_full', 'message': 'x', if (paid) 'paid': true},
            }),
      }, latency: const Duration(milliseconds: 10))
        ..install();
      await tester.pumpWidget(layoutHost(RoadmapEnrollmentScreen(key: ValueKey(paid), courseId: 41, courseName: 'Path'), scale: 1));
      await _frames(tester);
      expect(find.text((paid ? 'u6_paid_full_body' : 'u6_course_full_path').tr), findsOneWidget);
      _neverFailed();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      api.uninstall();
    }
  });

  testWidgets('both pages: no layout errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    for (final paid in const [true, false]) {
      final api = courseFullApi(paid: paid)..install();
      await expectNoLayoutErrors(tester, courseFullScreen, frames: 6, act: confirmCheckout);
      api.uninstall();
    }
  });
}
