// Integrity signals the PLATFORM can observe during an exam (Phase 5; on-device face / gaze models are Phase 9).
//
// `ExamIntegrity.start(onEvent)` wires what each platform offers and reports event KINDS the server understands
// (FLUTTER_API_CHANGES phase 5): web — visibility / focus (`tab_switch`, then `resumed` on the way back), full-screen
// exit, copy / paste, and in the exam hall a second screen (`second_screen`) and a title warning while the page is
// hidden; mobile — app sent to the background (`background`), and a system sheet or app switcher over the app for
// more than 3 s (`other_app`, PROCTOR_PLAN B7), each followed by `resumed {away_ms}`.
// It never captures content; it only says that something happened. The server decides what a leave costs.
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/features/exams/exam_integrity_stub.dart' if (dart.library.js_interop) 'package:flutter_education_app/features/exams/exam_integrity_web.dart' as platform;

typedef IntegrityEvent = void Function(String kind, Map<String, dynamic> meta);

/// One `tab_switch` per real switch: the browser fires `visibilitychange` AND `blur` for a single Alt-Tab, which would
/// have counted twice against a "max 1" rule. Pure, so it is unit-tested.
class IntegrityDedupe {
  IntegrityDedupe({this.window = const Duration(milliseconds: 1500)});
  final Duration window;
  final Map<String, DateTime> _last = {};
  static const deduped = {'tab_switch', 'fullscreen_exit'};

  bool accept(String kind, DateTime at) {
    if (!deduped.contains(kind)) return true;
    final prev = _last[kind];
    _last[kind] = at;
    return prev == null || at.difference(prev) >= window;
  }
}

/// The mobile `inactive` rule (B7): a notification shade, an incoming call screen or the app switcher puts the app in
/// `inactive` without sending it to the background. A short one (pulling the shade by mistake) is nothing; one that
/// lasts [limit] (3 s) is a leave (`other_app`), and the return after it is a `resumed`. Pure: the caller gives the
/// times, so it is unit-tested.
class InactiveWatch {
  InactiveWatch({this.limit = const Duration(seconds: 3)});
  final Duration limit;
  DateTime? _since;
  bool _reported = false;

  /// The app went `inactive` at [at] (a second call while it already is changes nothing).
  void inactive(DateTime at) => _since ??= at;

  /// True once, when the app has been inactive for [limit] by [now]: report the leave.
  bool due(DateTime now) {
    final since = _since;
    if (since == null || _reported || now.difference(since) < limit) return false;
    _reported = true;
    return true;
  }

  /// The [limit] timer started at [inactive] ran out: the same as [due] at that instant (a timer, not the wall
  /// clock, measured the 3 s, so a clock change cannot shorten it).
  bool fire() {
    final since = _since;
    return since != null && due(since.add(limit));
  }

  /// The app is back in front; returns how long it was away when the leave was reported, else null (nothing to say).
  Duration? back(DateTime now) {
    final since = _since;
    final reported = _reported;
    _since = null;
    _reported = false;
    return since != null && reported ? now.difference(since) : null;
  }

  /// The app went to the background meanwhile: that is its own leave, this one is dropped.
  void reset() {
    _since = null;
    _reported = false;
  }

  bool get reported => _reported;
}

class ExamIntegrity with WidgetsBindingObserver {
  ExamIntegrity(this.onEvent, {this.hall = false});
  final IntegrityEvent onEvent;

  /// The attempt is in the exam hall: the hall's extra signals (`second_screen`, the title warning, `inactive`).
  final bool hall;
  final _dedupe = IntegrityDedupe();
  final _inactive = InactiveWatch();
  Timer? _inactiveTimer;
  bool _started = false;
  DateTime? _hiddenAt;

  void _emit(String kind, Map<String, dynamic> meta) {
    if (_dedupe.accept(kind, DateTime.now())) onEvent(kind, meta);
  }

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    platform.attach(_emit, hall: hall);
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _inactiveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    platform.detach();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = DateTime.now();
    if (state == AppLifecycleState.inactive && hall && platform.watchInactive) {
      _inactive.inactive(now);
      _inactiveTimer?.cancel();
      _inactiveTimer = Timer(_inactive.limit, () {
        if (_inactive.fire()) onEvent('other_app', {'via': 'inactive'});
      });
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _inactiveTimer?.cancel();
      final was = _inactive.reported;
      _inactive.reset();
      // `hidden` then `paused` for one trip: one leave; an `inactive` leave already reported keeps its start
      if (_hiddenAt == null && !was) onEvent('background', {'state': state.name});
      _hiddenAt ??= now;
    } else if (state == AppLifecycleState.resumed) {
      _inactiveTimer?.cancel();
      final inactiveAway = _inactive.back(now);
      if (_hiddenAt != null) {
        onEvent('resumed', {'away_ms': now.difference(_hiddenAt!).inMilliseconds});
        _hiddenAt = null;
      } else if (inactiveAway != null) {
        onEvent('resumed', {'away_ms': inactiveAway.inMilliseconds, 'via': 'inactive'});
      }
    }
  }

  /// What this platform can and cannot do — shown on the consent screen so the student is told the truth.
  static List<String> capabilities() => platform.capabilities();

  /// Web: the page is in full screen right now (phones: always true, there is nothing to leave).
  static bool isFullscreen() => platform.isFullscreen();
}
