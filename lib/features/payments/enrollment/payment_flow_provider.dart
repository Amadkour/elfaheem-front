/// payment_flow_provider.dart
///
/// Everything the single-course and roadmap flows share: gateway config,
/// hosted checkout (web iframe / mobile WebView), and the result handling.
/// Provider-agnostic — it just opens whatever `checkout_url` the backend returns.
library;

import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment/checkout_callback.dart';
import 'package:flutter_education_app/features/payments/enrollment/checkout_pages.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart';
import 'package:flutter_education_app/features/payments/payer_methods.dart';
import 'package:flutter_education_app/features/payments/ads/ads_conversion.dart' as ads; // Alfaheem A-011
import 'package:flutter_education_app/features/payments/enrollment/checkout_web_impl.dart' if (dart.library.io) 'package:flutter_education_app/features/payments/enrollment/checkout_stub_impl.dart';

enum EnrollStep { method, verifying, pending, success, failed }

/// 409 `course_full` (back, 2026-12-08), never a failed payment.
enum SeatRefusal {
  none,

  /// No seat, nothing was charged.
  full,

  /// The money arrived and the course had filled: the team gives a seat or returns it ([EnrollStep.pending]).
  paidInReview,
}

abstract class PaymentFlowProvider extends BaseProvider {
  PaymentFlowProvider({ApiClient? api}) : api = api ?? ApiClient();

  final ApiClient api;

  EnrollStep _step = EnrollStep.method;
  String? _failureReason;
  GatewayConfig? _gateway;
  bool _disposed = false;

  EnrollStep get step => _step;
  String? get failureReason => _failureReason;
  GatewayConfig? get gateway => _gateway;
  String get currencySymbol => currencySymbolFor(_gateway?.currency);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @protected
  bool get isDisposed => _disposed;

  @protected
  void safeNotify() {
    if (!_disposed) notifyListeners();
  }

  SeatRefusal get seatRefusal => _seatRefusal;
  SeatRefusal _seatRefusal = SeatRefusal.none;

  /// Keeps a `course_full` refusal and shows its step; false = another error. [charged]: the money had already left the
  /// student when the call was made, so it is never "nothing was charged" whatever the answer carries.
  @protected
  bool keepCourseFull(ApiException e, {bool charged = false}) {
    if (e.code != 'course_full') return false;
    if (charged || apiErrorDetail(e)['paid'] == true) {
      showPaidInReview();
    } else {
      _go(courseFullStep, courseFullText, SeatRefusal.full);
    }
    return true;
  }

  @protected
  void showPaidInReview() => _go(EnrollStep.pending, null, SeatRefusal.paidInReview);

  /// Where "the course is full, nothing was charged" is said, and its words.
  @protected
  EnrollStep get courseFullStep => EnrollStep.failed;
  @protected
  String get courseFullText => 'u6_course_full_body'.tr;

  /// [run] for a call the server may refuse with `course_full`; null on any failure (see [seatRefusal]).
  @protected
  Future<T?> runSeat<T>(Future<T> Function() fn, {bool charged = false}) => run(() async {
        try {
          return await fn();
        } on ApiException catch (e) {
          keepCourseFull(e, charged: charged);
          rethrow;
        }
      });

  void setStep(EnrollStep step, {String? reason}) => _go(step, reason, SeatRefusal.none);

  void _go(EnrollStep step, String? reason, SeatRefusal seat) {
    _seatRefusal = seat;
    _step = step;
    _failureReason = reason;
    safeNotify();
  }

  /// Back to the method picker (retry / cancelled checkout).
  void backToMethod() => setStep(EnrollStep.method);

  /// Coded server refusals of the checkout call (e.g. roadmap_prerequisites) — a flow overrides this to keep the
  /// details, and [handledCheckoutError] to show them itself instead of the generic failure page.
  @protected
  void onCheckoutError(ApiException e) {}

  @protected
  bool get handledCheckoutError => false;

  /// The student's first class, once the server told it with the paid payment.
  FirstClass? get firstClass => _firstClass;
  FirstClass? _firstClass;

  /// The success page, then its first class (one read; without it the page simply has no ticket).
  @protected
  Future<void> succeed(int? paymentId) async {
    setStep(EnrollStep.success);
    ads.reportCoursePayments(api, [paymentId]); // Alfaheem A-011: Google Ads conversion of a completed payment
    if (paymentId == null || _firstClass != null) return;
    try {
      final f = FirstClass.maybe(asJsonMap(await api.get('/api/v1/payments/$paymentId'))?['first_class']);
      if (f == null || isDisposed) return;
      _firstClass = f;
      safeNotify();
    } catch (_) {}
  }

  // ── Config ────────────────────────────────────────────────────────────────

  /// Pass [courseId] so the server applies that course's own gateway and allowed methods
  /// (without it you get the global settings, and a method the admin closed for this course
  /// would still be offered).
  Future<void> loadGatewayConfig({Object? courseId}) async {
    // lang → the admin's method names in the app's language; course_id → that course's own settings.
    final path = '/api/v1/config?lang=${AppConfig.lang}${courseId == null ? '' : '&course_id=$courseId'}';
    final json = asJsonMap(await run(() async => api.get(path)));
    if (json == null) return;
    _gateway = GatewayConfig.fromJson(json).forPayer(await payerMethodKeys(api, courseId: courseId));
    safeNotify();
  }

  // ── Hosted checkout ───────────────────────────────────────────────────────

  Future<void> openHostedCheckout(
      BuildContext context,
      String path, {
        Map<String, dynamic>? body,
      }) async {
    makeLoading();
    safeNotify();
    try {
      final session = asJsonMap(await run(() async {
        try {
          return body == null ? await api.post(path) : await api.post(path, body: body);
        } on ApiException catch (e) {
          if (!keepCourseFull(e)) onCheckoutError(e);
          rethrow;
        }
      }));
      if (session == null && (handledCheckoutError || _seatRefusal != SeatRefusal.none)) return;

      if (session == null) {
        setStep(EnrollStep.failed, reason: 'payment_session_create_failed'.tr);
        return;
      }
      if (session['already_paid'] == true || session['status'] == 'enrolled') {
        setStep(EnrollStep.success);
        return;
      }

      final url = session['checkout_url'] as String?;
      if (url == null || url.isEmpty) {
        setStep(EnrollStep.failed, reason: 'payment_session_incomplete'.tr);
        return;
      }

      stopLoading();
      safeNotify();
      if (!context.mounted) return;

      final Widget page =
      kIsWeb ? IFrameCheckoutPage(url: url) : MobileCheckoutPage(url: url);
      final result = await Navigator.of(context).push<String>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => page),
      );
      await handleCheckoutResult(result ?? 'cancelled', checkoutPaymentIds(session));
    } catch (e) {
      setStep(EnrollStep.failed, reason: '${'payment_open_failed'.tr}: ${apiErrorText(ApiException.from(e))}');
    } finally {
      stopLoading();
      safeNotify();
    }
  }

  /// How many times a "paid" result page is checked against the server, and the wait between two reads (the
  /// provider's webhook can land a moment after the redirect). Tests set the wait to zero.
  @visibleForTesting
  int confirmTries = 3;
  @visibleForTesting
  Duration confirmEvery = const Duration(milliseconds: 1500);

  /// The result page's status → the step. "paid" is the page's word only (S6): success is shown once
  /// `GET /api/v1/payments/{id}` says `completed` for every payment of the checkout; an unconfirmed or unreadable
  /// payment shows the pending step (the enrolment follows the server's verified callback), a failed one the failure.
  Future<void> handleCheckoutResult(String status, List<int> paymentIds) async {
    switch (status) {
      case 'paid':
        setStep(EnrollStep.verifying);
        final check = await confirmPaid(paymentIds);
        if (isDisposed) return;
        switch (check) {
          case PaidCheck.confirmed:
            setStep(EnrollStep.success);
            ads.reportCoursePayments(api, paymentIds); // Alfaheem A-011: Google Ads conversion of the checkout
          case PaidCheck.pending:
            setStep(EnrollStep.pending);
          case PaidCheck.failed:
            setStep(EnrollStep.failed, reason: 'payment_failed_message_generic'.tr);
        }
      case 'initiated':
        setStep(EnrollStep.pending);
      case 'cancelled':
        setStep(EnrollStep.method); // user closed the sheet — not an error
      default:
        setStep(EnrollStep.failed, reason: 'payment_failed_message_generic'.tr);
    }
  }

  /// Reads every payment of the checkout until it is settled ([confirmTries] reads at most).
  @visibleForTesting
  Future<PaidCheck> confirmPaid(List<int> paymentIds) async {
    if (paymentIds.isEmpty) return PaidCheck.pending;
    var check = PaidCheck.pending;
    for (var i = 0; i < confirmTries; i++) {
      if (i > 0) await Future<void>.delayed(confirmEvery);
      if (isDisposed) return PaidCheck.pending;
      final statuses = <String?>[];
      for (final id in paymentIds) {
        try {
          final j = asJsonMap(await api.get('/api/v1/payments/$id'));
          statuses.add(j?['status']?.toString());
          _firstClass ??= FirstClass.maybe(j?['first_class']);
        } catch (_) {
          statuses.add(null); // unreadable now: not a success, maybe the next read
        }
      }
      check = paymentStatusStep(statuses);
      if (check != PaidCheck.pending) return check;
    }
    return check;
  }
}