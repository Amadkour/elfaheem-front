/// Not a browser: there is no script to load (maps_web_loader_web.dart is the real one).
Future<bool> loadGoogleMapsScript(String key, String lang, {required void Function() onRefused}) async => false;
