// The exam hall's pure logic (PROCTOR_PLAN §2.3, §3.3): the leave countdown counted from the SERVER's `lock_in`,
// the policy actions with their `count` / `max`, the warning counter, the phase of the sitting, and the two pacers
// the spikes fixed (face detection 2 per second, the microphone watchdog of 2 s).
//
// The app never locks by itself: the countdown reaching 0 only means "show the lock screen and ask the server".
// Nothing here touches the network or the widget tree.
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show parseEngineUtc;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show ServerClock;
import 'package:flutter_education_app/features/exams/proctor/proctor_config.dart';

/// Event kinds sent at once rather than with the next batch (the leave and face kinds and the sensors going off).
/// `EventBuffer.urgent` in exam_taking.dart should gain these (integration task).
const proctorUrgentKinds = {
  'tab_switch',
  'background',
  'other_app',
  'screenshot',
  'looking_away',
  'no_face',
  'multiple_faces',
  'camera_off',
  'mic_off',
  'other_voice',
  'second_screen',
};

/// Leave kinds: each one stamps `away_since` on the server and starts the countdown.
const proctorLeaveKinds = {'tab_switch', 'background', 'other_app'};

/// The leave kinds of [config]: in the strict hall leaving full screen is one too (D-2490).
Set<String> proctorLeaveKindsOf(ProctorConfig config) =>
    config.fullscreenIsLeave ? {...proctorLeaveKinds, 'fullscreen_exit'} : proctorLeaveKinds;

/// One action of an events / pulse reply, with the hall's extra fields.
class ProctorAction {
  const ProctorAction(this.consequence, this.category, {this.count, this.max, this.lockIn, this.reason});

  /// `warn` | `flag` | `lock` | `auto_submit`.
  final String consequence;
  final String category;

  /// "Warning [count] of [max]" (with `warn_each`).
  final int? count;
  final int? max;

  /// A leave warning: seconds until the server locks.
  final int? lockIn;

  /// A lock's reason (`leave_timeout`, `policy:<categories>`).
  final String? reason;

  factory ProctorAction.fromJson(dynamic json) {
    final m = asMap(json);
    int? opt(String k) => m[k] == null ? null : asInt(m[k]);
    final reason = m['reason'];
    return ProctorAction(
      '${m['consequence'] ?? ''}',
      '${m['category'] ?? ''}',
      count: opt('count'),
      max: opt('max'),
      lockIn: opt('lock_in'),
      reason: reason == null || '$reason'.isEmpty ? null : '$reason',
    );
  }

  bool get locks => consequence == 'lock';
  bool get submits => consequence == 'auto_submit';
  bool get warns => consequence == 'warn';
  bool get flags => consequence == 'flag';

  /// A counted event under its limit ("1 of 2").
  bool get counted => count != null && max != null;

  /// The leave warning that starts the countdown.
  bool get isLeave => lockIn != null;
}

/// The actions of a reply: its `actions` list, or the reply itself when it is one action.
List<ProctorAction> proctorActionsOf(Map<String, dynamic> reply) {
  if (reply['actions'] is List) return [for (final a in asMapList(reply['actions'])) ProctorAction.fromJson(a)];
  if (reply['consequence'] != null) return [ProctorAction.fromJson(reply)];
  return const [];
}

/// `POST /attempts/{aid}/pulse` → `{state, away_since, lock_in, actions}`.
class PulseReply {
  const PulseReply({required this.state, this.awaySince, this.lockIn, this.awayLeft, this.actions = const []});
  final String state;
  final DateTime? awaySince;
  final int? lockIn;

  /// The strict hall's total: the seconds of time away the sitting still has (null outside `leave.cumulative`).
  final int? awayLeft;
  final List<ProctorAction> actions;

  factory PulseReply.fromJson(Map<String, dynamic> m) => PulseReply(
        state: '${m['state'] ?? ''}',
        awaySince: parseEngineUtc(m['away_since']),
        lockIn: m['lock_in'] == null ? null : asInt(m['lock_in']),
        awayLeft: m['away_left'] == null ? null : asInt(m['away_left']),
        actions: proctorActionsOf(m),
      );

  bool get locked => state == 'locked' || actions.any((a) => a.locks);
  bool get away => awaySince != null;
}

/// The leave countdown. The SERVER's `lock_in` is the truth: the app may start a provisional count the moment it
/// sees the leave (from `leave.seconds`, without the server's grace, so it never shows more than the server allows),
/// and every later `lock_in` replaces it, larger or smaller. The time is counted with [ServerClock] (the smaller of
/// the monotonic and the wall delta), so a device clock set by hand changes nothing.
class LeaveCountdown {
  LeaveCountdown._(this._clock, {required this.confirmed});

  /// Started by the app before the server answered. With a TOTAL time away (strict hall, `leave.cumulative`) it starts
  /// from what the sitting still has ([awayLeft], the server's last word), never from the full allowance.
  factory LeaveCountdown.provisional(ProctorLeave leave,
          {int? awayLeft, DateTime? receivedAt, Duration Function()? elapsed, DateTime Function()? now}) =>
      LeaveCountdown._(
          _clockOf(leave.cumulative && awayLeft != null && awayLeft < leave.seconds ? awayLeft : leave.seconds, receivedAt, elapsed, now),
          confirmed: false);

  /// From a server reply's `lock_in`, counted from the moment the reply arrived ([receivedAt]).
  factory LeaveCountdown.fromServer(int lockIn, {DateTime? receivedAt, Duration Function()? elapsed, DateTime Function()? now}) =>
      LeaveCountdown._(_clockOf(lockIn, receivedAt, elapsed, now), confirmed: true);

  /// From `attempt.proctoring` on a resume: null when the server does not count a leave.
  static LeaveCountdown? fromConfig(ProctorConfig config, {DateTime? receivedAt, Duration Function()? elapsed, DateTime Function()? now}) {
    final lockIn = config.lockIn;
    if (lockIn == null) return null;
    return LeaveCountdown.fromServer(lockIn, receivedAt: receivedAt, elapsed: elapsed, now: now);
  }

  static ServerClock _clockOf(int seconds, DateTime? receivedAt, Duration Function()? elapsed, DateTime Function()? now) {
    final clockNow = now ?? DateTime.now;
    return ServerClock(remainingSeconds: seconds < 0 ? 0 : seconds, receivedAt: receivedAt ?? clockNow(), elapsed: elapsed, now: now);
  }

  final ServerClock _clock;

  /// The count comes from the server (not the app's own guess).
  final bool confirmed;

  /// Seconds left, never below 0.
  int remaining() => _clock.remaining() ?? 0;

  /// The count reached 0: show the lock screen and ask the server (never lock locally).
  bool get expired => remaining() <= 0;

  /// A later server `lock_in` replaces this count, whatever it says.
  LeaveCountdown adopt(int lockIn, {DateTime? receivedAt, Duration Function()? elapsed, DateTime Function()? now}) =>
      LeaveCountdown.fromServer(lockIn, receivedAt: receivedAt, elapsed: elapsed, now: now);
}

/// The latest "n of max" per category, from the server's warn actions.
class WarnCounter {
  final Map<String, ({int count, int max})> _byCategory = {};
  ProctorAction? _last;

  /// Takes a reply's actions; returns the counted ones (the ones to show as a warning banner).
  List<ProctorAction> apply(Iterable<ProctorAction> actions) {
    final shown = <ProctorAction>[];
    for (final a in actions) {
      if (!a.counted) continue;
      final prev = _byCategory[a.category];
      // a late reply never moves a count back
      if (prev != null && prev.count > a.count!) continue;
      _byCategory[a.category] = (count: a.count!, max: a.max!);
      _last = a;
      shown.add(a);
    }
    return shown;
  }

  ({int count, int max})? of(String category) => _byCategory[category];

  /// The newest counted warning.
  ProctorAction? get last => _last;

  bool get isEmpty => _byCategory.isEmpty;
}

/// Where the sitting stands for the hall.
enum ProctorPhase {
  /// No hall rules (an older engine or an unproctored exam).
  off,

  /// The device check before the start.
  deviceCheck,

  /// Sitting the exam under the hall rules.
  sitting,

  /// Away from the exam page: the countdown is running.
  away,

  /// Locked: only the teacher can reopen it.
  locked,

  /// Submitted / finalised.
  finished,
}

/// The phase from the screen's flags; the server's lock wins over everything but the end.
ProctorPhase proctorPhase({
  required ProctorConfig config,
  required bool started,
  bool deviceChecked = false,
  bool away = false,
  bool locked = false,
  bool finished = false,
}) {
  if (finished) return ProctorPhase.finished;
  if (locked) return ProctorPhase.locked;
  if (!config.active) return ProctorPhase.off;
  if (!started) return config.deviceCheck && !deviceChecked ? ProctorPhase.deviceCheck : ProctorPhase.sitting;
  if (away && config.leave.enabled) return ProctorPhase.away;
  return ProctorPhase.sitting;
}

/// Face detection pacing (S1): at most [ProctorRates.faceDetectsPerSecond] and never two at once.
class FacePacer {
  FacePacer({this.interval = ProctorRates.faceDetectInterval});
  final Duration interval;
  DateTime? _lastStart;
  bool _busy = false;

  /// A detection may start now.
  bool due(DateTime now) => !_busy && (_lastStart == null || now.difference(_lastStart!) >= interval);

  /// Starts one when due; false when it is not time yet or one is still running.
  bool begin(DateTime now) {
    if (!due(now)) return false;
    _busy = true;
    _lastStart = now;
    return true;
  }

  void end() => _busy = false;
}

/// What the microphone watchdog saw.
enum MicWatch {
  ok,

  /// No chunk for the timeout: report `mic_off` once and restart the stream.
  lost,

  /// Chunks came back after a loss.
  back,
}

/// The microphone watchdog (S3): no audio chunk for [timeout] (2 s) means the microphone is lost (a call, Siri,
/// a route change). One loss is reported once; after [restartsBeforeTelling] failed restarts the student is told.
class MicWatchdog {
  MicWatchdog({this.timeout = ProctorRates.micWatchdog, this.restartsBeforeTelling = ProctorRates.micRestartsBeforeTelling});
  final Duration timeout;
  final int restartsBeforeTelling;

  DateTime? _lastChunk;
  DateTime? _lostSince;
  int _failures = 0;

  /// The stream started (counts as a chunk, so the first-chunk delay has the same timeout).
  void start(DateTime now) => _lastChunk = now;

  /// A chunk arrived.
  MicWatch chunk(DateTime now) {
    _lastChunk = now;
    if (_lostSince == null) return MicWatch.ok;
    _lostSince = null;
    _failures = 0;
    return MicWatch.back;
  }

  /// Called on a timer; [MicWatch.lost] only on the transition.
  MicWatch check(DateTime now) {
    final last = _lastChunk;
    if (last == null || _lostSince != null) return MicWatch.ok;
    if (now.difference(last) < timeout) return MicWatch.ok;
    _lostSince = last;
    return MicWatch.lost;
  }

  bool get lost => _lostSince != null;

  /// Whole seconds without audio so far (0 when not lost).
  int lostSeconds(DateTime now) => _lostSince == null ? 0 : now.difference(_lostSince!).inSeconds;

  /// The `mic_off` event for the server (kinds of §3.4; the spike's "mic_lost" is this kind).
  Map<String, dynamic> event(DateTime now) => {'kind': 'mic_off', 'meta': {'seconds': lostSeconds(now)}};

  /// A restart of the stream failed.
  void restartFailed() => _failures++;

  /// Tell the student the microphone stopped.
  bool get tellStudent => _failures >= restartsBeforeTelling;

  int get failures => _failures;
}
