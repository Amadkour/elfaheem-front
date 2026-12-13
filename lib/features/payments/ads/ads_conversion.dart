/// ads_conversion.dart — Alfaheem only (A-011, docs/DECISIONS_ALFAHEEM.md): the Google Ads purchase conversion.
///
/// Fired on the web app once per purchase the SERVER confirmed (a course payment `completed`, a store card order
/// `paid`, a card points top-up approved), never on a click, an opened checkout, a failed or cancelled payment.
/// The tag itself (gtag.js, AW-11410197948) is in web/index.html; this file only sends the conversion event.
/// A transaction id is sent once per browser: the sent ids are kept in localStorage (ads_gtag_web.dart), so a
/// reload or a revisit of the success page never counts it twice. Phones and desktop builds do nothing.
///
/// Called from one-line hooks in shared files (sync/hooks.py); this file is in sync/keep_paths.txt.
library;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/payments/enrollment/enrollment_models.dart' show asJsonMap;
import 'ads_gtag_stub.dart' if (dart.library.js_interop) 'ads_gtag_web.dart' as gtag;

/// The purchase conversion's `send_to` (exact, from Google Ads).
const String kAdsPurchaseSendTo = 'AW-11410197948/aJURCI6-rvYYELyb58Aq';

/// Sends one purchase conversion for [transactionId] unless this browser already sent it. Skipped when the amount
/// is not a positive number or the currency is unknown (nothing real to report).
void reportPurchase({required String transactionId, required double value, required String currency}) {
  if (!kIsWeb) return;
  final cur = currency.trim().toUpperCase();
  if (transactionId.isEmpty || !(value > 0) || cur.length != 3) return;
  try {
    gtag.sendConversion(
      sendTo: kAdsPurchaseSendTo,
      value: double.parse(value.toStringAsFixed(2)),
      currency: cur,
      transactionId: transactionId,
    );
  } catch (_) {} // an ad blocker or a missing tag never breaks the payment page
}

/// The course payments [paymentIds] of one checkout, read again from `GET /api/v1/payments/{id}`: one conversion
/// for the checkout (the sum of the amounts) only when EVERY payment says `completed`. Never awaited by the caller.
Future<void> reportCoursePayments(ApiClient api, List<int?> paymentIds) async {
  if (!kIsWeb) return;
  final ids = <int>[for (final id in paymentIds) ?id];
  if (ids.isEmpty) return;
  try {
    var total = 0.0;
    String? currency;
    for (final id in ids) {
      final j = asJsonMap(await api.get('/api/v1/payments/$id'));
      if (j == null || '${j['status']}'.toLowerCase() != 'completed') return;
      total += (j['amount'] is num) ? (j['amount'] as num).toDouble() : double.tryParse('${j['amount']}') ?? 0;
      currency ??= j['currency']?.toString();
    }
    reportPurchase(transactionId: 'pay-${ids.join('-')}', value: total, currency: currency ?? '');
  } catch (_) {}
}
