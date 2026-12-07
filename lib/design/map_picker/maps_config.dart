// lib/design/map_picker/maps_config.dart — can this app show a Google map here, and with which key (D-2230).
//   Android  `--dart-define=GOOGLE_MAPS_KEY_ANDROID=…` (android/app/build.gradle.kts puts it in the manifest)
//   iOS      `--dart-define=GOOGLE_MAPS_KEY_IOS=…` (handed to the SDK by [MapsConfig.ensureReady], AppDelegate.swift)
//   web      `platform_settings.maps.web_key` of the theme response (Super Admin › General settings)
// Without a key, with the super admin's switch off, with the kill switch `profile.map_picker`, or on a desktop app,
// [MapsConfig.available] is false and the map button is not drawn: the address is typed.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';

import 'maps_web_loader_stub.dart' if (dart.library.js_interop) 'maps_web_loader_web.dart';

/// A camera position without the map package.
typedef MapSpot = ({double lat, double lng, double zoom});

class MapsConfig extends ChangeNotifier {
  MapsConfig._();

  static final MapsConfig instance = MapsConfig._();

  static const String featureKey = 'profile.map_picker';
  static const String _androidKey = String.fromEnvironment('GOOGLE_MAPS_KEY_ANDROID');
  static const String _iosKey = String.fromEnvironment('GOOGLE_MAPS_KEY_IOS');
  static const _channel = MethodChannel('com.doubley.nextbrain/maps');

  /// The whole world: where a map opens when the server named no centre.
  static const MapSpot world = (lat: 0, lng: 0, zoom: 2);

  bool _enabled = false;
  String _webKey = '';
  MapSpot _center = world;
  bool _geocoding = false;
  bool _broken = false; // the web script or the iOS SDK refused: hidden until the app restarts
  Future<bool>? _ready;

  bool get enabled => _enabled;
  MapSpot get center => _center;

  /// The server can turn a point into an address. False = the pin still works and the address is typed.
  bool get geocoding => _geocoding;

  /// The `maps` block of the theme response's `platform_settings` (null from a server without it: no map).
  void configure(Object? maps) {
    final m = maps is Map ? maps : const {};
    final c = m['center'];
    final lat = c is Map ? c['lat'] : null, lng = c is Map ? c['lng'] : null, zoom = c is Map ? c['zoom'] : null;
    final center = lat is num && lng is num
        ? (lat: lat.toDouble(), lng: lng.toDouble(), zoom: zoom is num ? zoom.toDouble() : 11.0)
        : world;
    final enabled = maps is Map && m['enabled'] != false;
    final webKey = '${m['web_key'] ?? ''}'.trim();
    final geocoding = m['geocoding'] == true;
    if (enabled == _enabled && webKey == _webKey && geocoding == _geocoding && center == _center) return;
    _enabled = enabled;
    _webKey = webKey;
    _geocoding = geocoding;
    _center = center;
    notifyListeners();
  }

  bool get available => availableFor(
      web: kIsWeb, platform: defaultTargetPlatform, androidKey: debugAndroidKey ?? _androidKey, iosKey: _iosKey);

  @visibleForTesting
  static String? debugAndroidKey;

  @visibleForTesting
  bool availableFor(
      {required bool web, required TargetPlatform platform, String androidKey = '', String iosKey = ''}) {
    if (!_enabled || _broken || AppConfig.disableList.contains(featureKey)) return false;
    if (web) return _webKey.isNotEmpty;
    return switch (platform) {
      TargetPlatform.android => androidKey.isNotEmpty,
      TargetPlatform.iOS => iosKey.isNotEmpty,
      _ => false,
    };
  }

  /// Loads what the first map needs: the Maps script on the web, the key on iOS, nothing on Android. False = it did
  /// not work, and [available] stays false for this run.
  Future<bool> ensureReady() => _ready ??= _prepare();

  Future<bool> _prepare() async {
    var ok = true;
    try {
      if (kIsWeb) {
        ok = await loadGoogleMapsScript(_webKey, AppConfig.lang, onRefused: markBroken);
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        ok = await _channel.invokeMethod<bool>('provideKey', {'key': _iosKey}) ?? false;
      }
    } catch (e) {
      debugPrint('[MapsConfig] not ready: ${e.runtimeType}');
      ok = false;
    }
    if (!ok) markBroken();
    return ok && !_broken;
  }

  /// The provider refused the key (or never answered): no map for the rest of this run.
  void markBroken() {
    if (_broken) return;
    _broken = true;
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _enabled = false;
    _webKey = '';
    _center = world;
    _geocoding = false;
    _broken = false;
    _ready = null;
    debugAndroidKey = null;
  }
}
