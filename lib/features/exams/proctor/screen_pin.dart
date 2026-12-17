// The strict exam hall's pinned phone screen (D-2492) over `com.doubley.nextbrain/exam_pin` (native side:
// android/.../ExamPinChannel.kt, ios/Runner/AppDelegate.swift `registerExamPinChannel`). What each platform does:
//
//   - Android: `startLockTask()`. Outside a managed device this is Android's screen pinning: the system asks the
//     student once, then Home, Recents and the notification shade do nothing until the exam ends. Android always
//     lets a person unpin (hold Back + Recents); the app then goes to the background and the leave rule counts it.
//   - iOS: Autonomous Single App Mode through `requestGuidedAccessSession`, which only a SUPERVISED device whose
//     profile allows this app grants. Everywhere else iOS cannot pin an app from inside it: Back is blocked by the
//     sitting (PopScope) and leaving the app counts against the leave rule, which locks after the allowance.
//   - Web / desktop: nothing (full screen is the web's rule).
//
// [ScreenPin] is one owner's pin: `start` once when the sitting opens, `stop` when it is submitted, locked or closed.
// A failure is never an error for the student: the exam goes on, and the server's leave rule still stands.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the platform did with the request.
enum PinState {
  /// Nothing is pinned (web, desktop, a refused or unanswered request, an older app build).
  none,

  /// Android screen pinning (the student accepted) or iOS Guided Access started by the student.
  pinned,

  /// Android lock task on a managed device, or iOS Autonomous Single App Mode.
  locked;

  static PinState parse(Object? v) => switch ('${v ?? ''}') {
        'pinned' || 'guided' => PinState.pinned,
        'locked' || 'single_app' => PinState.locked,
        _ => PinState.none,
      };
}

/// The pin is asked for on this platform.
bool screenPinSupported({bool? web, TargetPlatform? platform}) {
  if (web ?? kIsWeb) return false;
  final p = platform ?? defaultTargetPlatform;
  return p == TargetPlatform.android || p == TargetPlatform.iOS;
}

class ScreenPin {
  ScreenPin({MethodChannel? channel, bool? supported}) : _ch = channel ?? const MethodChannel(kScreenPinChannel), _supported = supported;

  static const kScreenPinChannel = 'com.doubley.nextbrain/exam_pin';
  final MethodChannel _ch;
  final bool? _supported;
  bool _started = false;

  bool get supported => _supported ?? screenPinSupported();

  /// Asks the platform to pin the screen; true when the request was made. Never throws.
  Future<bool> start() async {
    if (!supported || _started) return _started;
    try {
      _started = await _ch.invokeMethod<bool>('start') ?? false;
    } catch (_) {
      _started = false; // an app build without the channel: Back is still blocked, the leave rule still stands
    }
    return _started;
  }

  /// Unpins when this owner pinned. Never throws.
  Future<void> stop() async {
    if (!_started) return;
    _started = false;
    try {
      await _ch.invokeMethod<bool>('stop');
    } catch (_) {}
  }

  Future<PinState> state() async {
    if (!supported) return PinState.none;
    try {
      return PinState.parse(await _ch.invokeMethod<String>('state'));
    } catch (_) {
      return PinState.none;
    }
  }

  bool get started => _started;
}
