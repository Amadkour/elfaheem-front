// Web: the Google Ads conversion through the page's gtag() (web/index.html loads gtag.js). Alfaheem A-011.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// The localStorage key that holds the transaction ids this browser already reported.
const String _kSentKey = 'alf_ads_sent_tx';

@JS('gtag')
external void _gtag(JSString command, JSString name, JSAny params);

bool get _hasGtag => globalContext.has('gtag');

List<String> _sent() {
  final raw = web.window.localStorage.getItem(_kSentKey);
  if (raw == null || raw.isEmpty) return <String>[];
  return raw.split('\n').where((e) => e.isNotEmpty).toList();
}

/// `gtag('event', 'conversion', {send_to, value, currency, transaction_id})`, once per [transactionId] in this
/// browser: the id is stored before the event is sent, so a reload never sends it again.
void sendConversion({
  required String sendTo,
  required double value,
  required String currency,
  required String transactionId,
}) {
  if (!_hasGtag) return;
  final sent = _sent();
  if (sent.contains(transactionId)) return;
  sent.add(transactionId);
  // the last 200 ids are plenty: one browser makes a handful of purchases
  final keep = sent.length > 200 ? sent.sublist(sent.length - 200) : sent;
  web.window.localStorage.setItem(_kSentKey, keep.join('\n'));
  _gtag(
    'event'.toJS,
    'conversion'.toJS,
    <String, Object>{
      'send_to': sendTo,
      'value': value,
      'currency': currency,
      'transaction_id': transactionId,
    }.jsify()!,
  );
}
