// The home first (D-1930): right after a sign-in (or an app start with a session) the home's ONE call,
// GET /me/home, goes out alone. The side calls that only fill later corners (admin dialogs, the ads feed, the
// marketing feeds, pending requests, device status, display prefs, …) `await StartupGate.ready` before their
// request, so on a phone they neither queue in front of the home nor encrypt / decrypt beside it.
//
// The gate opens when the home answers (MeHomeService, success or failure) or after [maxWait], whichever is
// first, so a home that never asks (a role without /me/home) costs the side calls at most that delay. Once
// open, `ready` is an already-completed future: a later caller (a tab opened by hand) never waits.
import 'dart:async';

class StartupGate {
  StartupGate._();

  /// The longest a side call waits for the home.
  static const Duration maxWait = Duration(milliseconds: 2500);

  /// Off in widget tests (test/flutter_test_config.dart: its timer would outlive most of them); the home request
  /// budgets (test/perf) turn it back on, because the order it gives is what they measure.
  static bool enabled = true;

  static Completer<void>? _gate;
  static Timer? _timer;

  /// Completes once the home has answered (or [maxWait] passed). Already complete when no gate is armed.
  static Future<void> get ready => _gate?.future ?? Future<void>.value();

  /// Whether side calls are being held right now.
  static bool get holding => _gate != null && !_gate!.isCompleted;

  /// A sign-in / an app start with a session: hold the side calls until the home answers.
  static void arm() {
    if (!enabled || holding) return;
    _gate = Completer<void>();
    _timer?.cancel();
    _timer = Timer(maxWait, open);
  }

  /// The home answered: let the side calls go.
  static void open() {
    _timer?.cancel();
    _timer = null;
    final g = _gate;
    if (g != null && !g.isCompleted) g.complete();
  }
}
