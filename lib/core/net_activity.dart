// lib/core/net_activity.dart — which API requests are still on the way (D-2862, the visible reload).
//
// ApiClient wraps every JSON request in [NetActivity.track]. A reload ([AppReloadScope] in lib/design/app_reload.dart)
// takes a [NetActivity.mark] when the person taps refresh and waits on [NetActivity.settled] after the page's callback
// returns: a callback that only STARTS its loads (a fire-and-forget `provider.load()`, a VoidCallback) still keeps the
// loading look on screen until the answers are in. Only requests started after the mark count, so a stream or a
// request that was already running never holds a reload; the wait is capped.
library;

abstract final class NetActivity {
  static int _seq = 0;
  static final Set<int> _open = {};

  /// The id of the last request started; requests after this one are "newer than the mark".
  static int get mark => _seq;

  /// Runs [call] as one tracked request.
  static Future<T> track<T>(Future<T> Function() call) async {
    final id = ++_seq;
    _open.add(id);
    try {
      return await call();
    } finally {
      _open.remove(id);
    }
  }

  /// Whether a request started after [since] is still open.
  static bool openSince(int since) => _open.any((id) => id > since);

  /// Completes once every request started after [since] has its answer and no new one has started for one [step]
  /// (a load that awaits one answer and then asks the next), or after [cap] at the latest.
  static Future<void> settled(
    int since, {
    Duration step = const Duration(milliseconds: 50),
    Duration cap = const Duration(seconds: 8),
  }) async {
    if (!openSince(since) && _seq == since) return; // the callback made no request at all
    var seen = -1;
    final rounds = cap.inMilliseconds ~/ step.inMilliseconds;
    for (var i = 0; i < rounds; i++) {
      if (!openSince(since) && seen == _seq) return;
      seen = _seq;
      await Future<void>.delayed(step);
    }
  }
}
