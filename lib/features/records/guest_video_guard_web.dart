// lib/features/records/guest_video_guard_web.dart — the guest video page's guards in a browser (teacher-home C3).
//
// What a browser allows, no more: while the page is open the context menu ("Save video as…", "Copy video address")
// and dragging the picture out are off, and every <video> on the page loses its native controls, its download
// button, picture-in-picture and remote playback. A browser cannot block a screenshot or a screen recording; the
// moving watermark (GuestWatermark) and the short-lived, inline, no-store stream are what stays. The phone apps
// black the screen instead (ScreenSecurity, D-083). The stub for other platforms: guest_video_guard_stub.dart.
import 'dart:js_interop';

import 'package:web/web.dart' as web;

final List<(String, JSFunction)> _listeners = [];

/// The page opened: the context menu and drag are off until [disarmGuestVideoGuard].
void armGuestVideoGuard() {
  disarmGuestVideoGuard();
  void block(String name) {
    final js = ((web.Event e) => e.preventDefault()).toJS;
    web.document.addEventListener(name, js, true.toJS);
    _listeners.add((name, js));
  }

  block('contextmenu');
  block('dragstart');
}

/// A player was made: its <video> elements lose every native control (call it after the controller started).
void hardenGuestVideos() {
  final list = web.document.querySelectorAll('video');
  for (var i = 0; i < list.length; i++) {
    final node = list.item(i);
    if (node == null || !node.isA<web.HTMLVideoElement>()) continue;
    final v = node as web.HTMLVideoElement;
    v.controls = false;
    v.disablePictureInPicture = true;
    v.disableRemotePlayback = true;
    v.setAttribute('controlsList', 'nodownload noplaybackrate noremoteplayback');
    v.setAttribute('draggable', 'false');
  }
}

/// The page closed: the browser's menus come back.
void disarmGuestVideoGuard() {
  for (final (name, js) in _listeners) {
    web.document.removeEventListener(name, js, true.toJS);
  }
  _listeners.clear();
}
