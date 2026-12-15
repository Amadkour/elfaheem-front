// lib/features/live/companion/companion_health.dart
//
// How well the phone and the other device hear each other (plan §4.4), the pure part: ping bookkeeping, the four
// link levels, the phone's resume backoff, the dim timer and the charger hint. No timers here: the screen drives
// these with its own ticks and passes the time in, so every rule is testable.
library;

/// What the person sees: `good` · `weak` (2 pings unanswered) · `reconnecting` (the media layer is retrying) ·
/// `lost` (4 pings unanswered, or the server says so).
enum CompanionLinkLevel { good, weak, reconnecting, lost }

abstract final class CompanionTimings {
  static const Duration pingEvery = Duration(seconds: 3);
  static const int weakAfterMissed = 2;
  static const int lostAfterMissed = 4;
  static const Duration beatEvery = Duration(seconds: 15);
  static const Duration dimAfter = Duration(seconds: 20);

  /// A meeting gives the devices back only when the phone has been lost longer than this.
  static const Duration meetingGiveBack = Duration(seconds: 20);
  static const int chargerHintBelow = 30;
}

/// Counts the pings sent and the last one answered. `missed` is how many went unanswered: a pong for ping 5 also
/// answers every older one.
class CompanionHealth {
  int _sent = 0;
  int _answered = 0;
  bool _mediaReconnecting = false;
  bool _serverLost = false;

  int get missed => _sent - _answered;

  /// The next ping's number; the caller sends `companionPingPacket(n)`.
  int nextPing() => ++_sent;

  /// A pong with counter [n] arrived. An old or repeated one changes nothing.
  void pong(int n) {
    if (n > _answered && n <= _sent) _answered = n;
    if (n >= _sent) _serverLost = false;
  }

  /// The media layer's own word (`RoomReconnectingEvent` / `RoomReconnectedEvent`).
  void mediaReconnecting(bool v) => _mediaReconnecting = v;

  /// The server said `lost` (an event or a beat answer) even if pings still arrive.
  void serverSaysLost(bool v) => _serverLost = v;

  /// A new connection: start counting again.
  void reset() {
    _sent = 0;
    _answered = 0;
    _mediaReconnecting = false;
    _serverLost = false;
  }

  CompanionLinkLevel get level {
    if (_serverLost || missed >= CompanionTimings.lostAfterMissed) return CompanionLinkLevel.lost;
    if (_mediaReconnecting) return CompanionLinkLevel.reconnecting;
    if (missed >= CompanionTimings.weakAfterMissed) return CompanionLinkLevel.weak;
    return CompanionLinkLevel.good;
  }

  bool get isGood => level == CompanionLinkLevel.good;
}

/// The wait before the n-th resume try (0-based): 1, 2, 4, 8, 15, 15 … seconds.
Duration companionResumeDelay(int attempt) {
  const steps = [1, 2, 4, 8, 15];
  return Duration(seconds: attempt < 0 ? steps.first : (attempt >= steps.length ? steps.last : steps[attempt]));
}

/// The phone's resume tries: [next] gives the wait for this try, [reset] after a success.
class CompanionBackoff {
  int _tries = 0;
  int get tries => _tries;
  Duration next() => companionResumeDelay(_tries++);
  void reset() => _tries = 0;
}

/// The phone's screen dims after [CompanionTimings.dimAfter] without a touch; a touch wakes it.
class CompanionDim {
  CompanionDim(DateTime now) : _last = now;
  DateTime _last;
  void touch(DateTime now) => _last = now;
  bool dimmed(DateTime now) => now.difference(_last) >= CompanionTimings.dimAfter;
}

/// One charger hint per session: battery known, low, not charging.
class CompanionChargerHint {
  bool _shown = false;
  bool shouldShow({int? battery, bool? charging}) {
    if (_shown || battery == null || charging != false) return false;
    if (battery >= CompanionTimings.chargerHintBelow) return false;
    return _shown = true;
  }
}

/// A meeting hands the camera / mic back to this device once the phone has been lost this long.
bool companionGiveBackDue(Duration lostFor) => lostFor > CompanionTimings.meetingGiveBack;
