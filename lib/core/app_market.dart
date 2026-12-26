// The market the platform sells in, as the server states it (`platform_settings.default_country` of the theme
// response): what a NEW price starts in. A price that exists keeps its own currency: this is only the starting value
// of a form and the reading of a row that came without a currency.
//
//   AppMarket.country       'SA'
//   AppMarket.currencyCode  'SAR'   (a course is priced in SAR / EGP / USD)

class AppMarket {
  AppMarket._();

  static const String _fallbackCountry = 'SA';

  /// [currencyCode] before the server answers, as a constant (default values of const constructors).
  static const String fallbackCurrency = 'SAR';

  /// The course currencies each market starts in; a country that is not listed starts in the fallback's.
  static const Map<String, String> _currencyOf = {'SA': 'SAR', 'EG': 'EGP'};

  static String? _country;

  /// Called with the theme response's `default_country` (and with the cached one at start-up).
  static void configure(Object? country) {
    final code = '${country ?? ''}'.trim().toUpperCase();
    if (code.length == 2) _country = code;
  }

  static String get country => _country ?? _fallbackCountry;

  /// The currency a new course, package or price starts in.
  static String get currencyCode => _currencyOf[country] ?? fallbackCurrency;

  /// The dial code an empty phone field starts on (null when the market's is not known here).
  static String? get dialCode => const {'SA': '+966', 'EG': '+20', 'AE': '+971'}[country];

  /// The first day of the week in the market's calendar (DateTime.sunday = 7), null when it follows the language.
  static int? get weekStart => _country == 'SA' ? DateTime.sunday : null;

  /// A phone number written as an example in a hint, in the market's own shape.
  static String get phoneExample => country == 'SA' ? '+966501234567' : '+201001234567';

  /// Tests only.
  static void resetForTest() => _country = null;
}
