// Non-web builds: no Google tag, nothing to send (the web build: ads_gtag_web.dart). Alfaheem A-011.

/// Does nothing outside the browser.
void sendConversion({
  required String sendTo,
  required double value,
  required String currency,
  required String transactionId,
}) {}
