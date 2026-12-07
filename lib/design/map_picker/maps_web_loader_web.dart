// The Maps JavaScript API, loaded when the first map opens (never from web/index.html: most visits open no map, and
// the key comes from the server).
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

const _readyCallback = '__appMapsReady';

/// True once `google.maps` is usable. False after a network error, a blocked script or 10 seconds. [onRefused] runs
/// when Google rejects the key (wrong referrer, API not enabled, billing off), which it reports only after the load.
/// The map's language is the one of the first load: the script cannot be loaded twice in a page.
Future<bool> loadGoogleMapsScript(String key, String lang, {required void Function() onRefused}) {
  final done = Completer<bool>();
  void finish(bool ok) {
    if (!done.isCompleted) done.complete(ok);
  }

  globalContext.setProperty(_readyCallback.toJS, (() => finish(true)).toJS);
  globalContext.setProperty('gm_authFailure'.toJS, (() {
    onRefused();
    finish(false);
  }).toJS);
  final script = web.HTMLScriptElement()
    ..async = true
    ..src = Uri.https('maps.googleapis.com', '/maps/api/js', {
      'key': key,
      'language': lang,
      'loading': 'async',
      'callback': _readyCallback,
    }).toString();
  script.onerror = ((JSAny? _) => finish(false)).toJS;
  web.document.head!.append(script);
  return done.future.timeout(const Duration(seconds: 10), onTimeout: () => false);
}
