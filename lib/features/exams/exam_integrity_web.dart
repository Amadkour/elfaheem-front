// Web: Page Visibility, focus / blur, full-screen and copy / paste events → integrity signals.
// In the exam hall (B7) it also says when the student comes back (`resumed {away_ms}`), shows a warning in the tab's
// title while the page is hidden, and reports a second screen (`second_screen`, Chrome's `screen.isExtended`).
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// The web reports its own focus changes; the phone's `inactive` rule is not used here.
const bool watchInactive = false;

final List<(String, JSFunction)> _docListeners = [];
final List<(String, JSFunction)> _winListeners = [];
DateTime? _awaySince;
String? _title;
bool _secondScreenSent = false;

bool _extended() {
  try {
    final v = (web.window.screen as JSObject).getProperty<JSAny?>('isExtended'.toJS);
    return v.isA<JSBoolean>() && (v as JSBoolean).toDart;
  } catch (_) {
    return false;
  }
}

void attach(void Function(String kind, Map<String, dynamic> meta) onEvent, {bool hall = false}) {
  detach();
  void doc(String name, void Function(web.Event) fn) {
    final js = fn.toJS;
    web.document.addEventListener(name, js);
    _docListeners.add((name, js));
  }
  void win(String name, void Function(web.Event) fn) {
    final js = fn.toJS;
    web.window.addEventListener(name, js);
    _winListeners.add((name, js));
  }

  // one leave, one return: blur + visibilitychange for a single Alt-Tab is one `tab_switch` (and the dedupe in
  // exam_integrity.dart still guards the count)
  void away(String via) {
    if (_awaySince != null) return;
    _awaySince = DateTime.now();
    if (hall) {
      _title = web.document.title;
      web.document.title = '(!) ${t('عُد إلى الاختبار', 'Return to the exam')}';
    }
    onEvent('tab_switch', {'via': via});
  }
  void back(String via) {
    final since = _awaySince;
    if (since == null || web.document.hidden || !web.document.hasFocus()) return;
    _awaySince = null;
    if (_title != null) {
      web.document.title = _title!;
      _title = null;
    }
    onEvent('resumed', {'away_ms': DateTime.now().difference(since).inMilliseconds, 'via': via});
  }

  doc('visibilitychange', (_) {
    if (web.document.hidden) {
      away('visibility');
    } else {
      back('visibility');
    }
  });
  win('blur', (_) => away('blur'));
  win('focus', (_) => back('focus'));
  doc('fullscreenchange', (_) {
    if (web.document.fullscreenElement == null) onEvent('fullscreen_exit', {});
  });
  doc('copy', (_) => onEvent('copy_paste', {'op': 'copy'}));
  doc('paste', (_) => onEvent('copy_paste', {'op': 'paste'}));
  doc('cut', (_) => onEvent('copy_paste', {'op': 'cut'}));
  if (hall) {
    void screens() {
      if (_secondScreenSent || !_extended()) return;
      _secondScreenSent = true;
      onEvent('second_screen', {});
    }
    screens();
    try {
      final js = ((web.Event _) => screens()).toJS;
      (web.window.screen as JSObject).callMethod<JSAny?>('addEventListener'.toJS, 'change'.toJS, js);
      _screenListener = js;
    } catch (_) {}
  }
}

JSFunction? _screenListener;

void detach() {
  for (final (name, js) in _docListeners) {
    web.document.removeEventListener(name, js);
  }
  for (final (name, js) in _winListeners) {
    web.window.removeEventListener(name, js);
  }
  final s = _screenListener;
  if (s != null) {
    try {
      (web.window.screen as JSObject).callMethod<JSAny?>('removeEventListener'.toJS, 'change'.toJS, s);
    } catch (_) {}
  }
  _screenListener = null;
  if (_title != null) web.document.title = _title!;
  _title = null;
  _awaySince = null;
  _secondScreenSent = false;
  _docListeners.clear();
  _winListeners.clear();
}

bool isFullscreen() => web.document.fullscreenElement != null;

List<String> capabilities() => [
      t('يُسجَّل تبديل النوافذ أو التبويبات والخروج من ملء الشاشة', 'Switching tabs or windows and leaving full screen are recorded'),
      t('تُسجَّل محاولات النسخ واللصق', 'Copy and paste attempts are recorded'),
      t('لا يمكن منع لقطات الشاشة في المتصفح — تُسجَّل الإشارات فقط', 'Screenshots cannot be prevented in a browser — only the signals are recorded'),
    ];
