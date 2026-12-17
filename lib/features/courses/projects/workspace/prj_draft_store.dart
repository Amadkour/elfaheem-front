// lib/features/courses/projects/workspace/prj_draft_store.dart — the workspace's work that is not on the server yet
// (D-2764, D-2766):
//
//   PrjDraftStore     a copy of every unsaved buffer on the device (shared_preferences, ≤ 1 MB in all), keyed by team
//                     and path, with the revision the edit started from. Written on every change, removed when the
//                     server has the text. Survives a closed tab, a lost connection and a crash.
//   PrjAutosaver      one per open file: saves 2 s after the last keystroke (and at once on [flush]: leaving the
//                     file, the page or the app), never two saves of a file at the same time, and tells the page
//                     where it stands ([state]: saved · dirty · saving · offline · conflict · error).
//
// A save that fails for the network keeps the draft and retries on the next change or [flush] (status «غير متصل —
// محفوظ على الجهاز»); a 409 `file_changed` hands the server's copy to [PrjAutosaver.onConflict] and stops saving
// until the person chooses which copy stays (the conflict sheet).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart' show apiErrorDetail;
import 'package:shared_preferences/shared_preferences.dart';

import '../prj_models.dart';

/// One unsaved buffer on the device.
@immutable
class PrjLocalDraft {
  const PrjLocalDraft({required this.teamId, required this.path, required this.content, this.baseRev, required this.at});
  final int teamId;
  final String path;
  final String content;

  /// The server revision the edit started from (null = a file the server does not have yet).
  final int? baseRev;
  final DateTime at;

  Map<String, dynamic> toJson() => {'t': teamId, 'p': path, 'c': content, 'r': baseRev, 'at': at.toUtc().toIso8601String()};

  static PrjLocalDraft? fromJson(dynamic v) {
    if (v is! Map) return null;
    final p = v['p'], c = v['c'];
    if (p is! String || c is! String) return null;
    return PrjLocalDraft(
      teamId: v['t'] is int ? v['t'] as int : 0,
      path: p,
      content: c,
      baseRev: v['r'] is int ? v['r'] as int : null,
      at: DateTime.tryParse('${v['at']}')?.toUtc() ?? DateTime.now().toUtc(),
    );
  }
}

/// The device copy of unsaved buffers (shared_preferences). [maxBytes] in all: past it the oldest drafts go first
/// (the one being written always stays).
class PrjDraftStore {
  PrjDraftStore({this.maxBytes = 1024 * 1024, Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  /// The app-wide store.
  static final PrjDraftStore instance = PrjDraftStore();

  final int maxBytes;
  final Future<SharedPreferences> Function() _prefs;

  static const _prefix = 'prj.draft.';
  static const _indexKey = 'prj.draft.index';

  static String _key(int teamId, String path) => '$_prefix$teamId/$path';

  // every operation runs after the one before (a remove must never be overtaken by an earlier put)
  Future<void> _tail = Future<void>.value();
  Future<T> _serial<T>(Future<T> Function() f) {
    final r = _tail.then((_) => f());
    _tail = r.then((_) {}, onError: (Object _) {});
    return r;
  }

  Future<List<String>> _index(SharedPreferences p) async => p.getStringList(_indexKey) ?? const [];

  /// The draft of [path] in [teamId]'s workspace, or null.
  Future<PrjLocalDraft?> read(int teamId, String path) => _serial(() => _read(teamId, path));

  Future<PrjLocalDraft?> _read(int teamId, String path) async {
    final p = await _prefs();
    final raw = p.getString(_key(teamId, path));
    if (raw == null) return null;
    try {
      return PrjLocalDraft.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  /// Every draft of [teamId] (a page opening after a crash resyncs them).
  Future<List<PrjLocalDraft>> all(int teamId) => _serial(() async {
    final p = await _prefs();
    final out = <PrjLocalDraft>[];
    for (final k in await _index(p)) {
      if (!k.startsWith('$_prefix$teamId/')) continue;
      final raw = p.getString(k);
      if (raw == null) continue;
      try {
        final d = PrjLocalDraft.fromJson(jsonDecode(raw));
        if (d != null) out.add(d);
      } catch (_) {}
    }
    return out;
  });

  /// Writes [draft] (newest at the end of the index) and drops the oldest others while the total passes [maxBytes].
  /// A single draft larger than [maxBytes] is not kept (the server's 200 KB file limit makes that rare).
  Future<void> put(PrjLocalDraft draft) => _serial(() => _put(draft));

  Future<void> _put(PrjLocalDraft draft) async {
    final p = await _prefs();
    final key = _key(draft.teamId, draft.path);
    final raw = jsonEncode(draft.toJson());
    final index = [...await _index(p)]..remove(key);
    if (raw.length > maxBytes) {
      await p.remove(key);
      await p.setStringList(_indexKey, index);
      return;
    }
    var total = raw.length;
    final sizes = <String, int>{};
    for (final k in index) {
      final s = p.getString(k)?.length ?? 0;
      sizes[k] = s;
      total += s;
    }
    while (total > maxBytes && index.isNotEmpty) {
      final oldest = index.removeAt(0);
      total -= sizes[oldest] ?? 0;
      await p.remove(oldest);
    }
    await p.setString(key, raw);
    await p.setStringList(_indexKey, [...index, key]);
  }

  Future<void> remove(int teamId, String path) => _serial(() => _remove(teamId, path));

  Future<void> _remove(int teamId, String path) async {
    final p = await _prefs();
    final key = _key(teamId, path);
    await p.remove(key);
    final index = [...await _index(p)];
    if (index.remove(key)) await p.setStringList(_indexKey, index);
  }

  /// Moves a draft to [newPath] (after a rename).
  Future<void> rename(int teamId, String path, String newPath) => _serial(() async {
        final d = await _read(teamId, path);
        await _remove(teamId, path);
        if (d != null) {
          await _put(PrjLocalDraft(teamId: teamId, path: newPath, content: d.content, baseRev: d.baseRev, at: d.at));
        }
      });
}

/// Where a file's saving stands.
enum PrjSaveState {
  /// The server has the text ([PrjAutosaver.savedAt]).
  saved,

  /// Changed, the save is waiting for the pause after typing.
  dirty,
  saving,

  /// The last save failed for the network: the text is on the device, it is sent on the next try.
  offline,

  /// A teammate saved this file meanwhile: nothing is sent until the person chooses.
  conflict,

  /// The server refused the save (too large, closed project, …): [PrjAutosaver.error] says why.
  error,
}

/// Saves ONE file: [changed] on every edit, a PUT [delay] after the last one, [flush] to save now.
class PrjAutosaver {
  PrjAutosaver({
    required this.teamId,
    required this.path,
    required int? rev,
    required this.save,
    PrjDraftStore? store,
    this.delay = const Duration(seconds: 2),
    this.onConflict,
    this.onSaved,
  })  : _rev = rev,
        _store = store ?? PrjDraftStore.instance;

  final int teamId;
  String path;
  final Future<PrjFileSaved> Function(String path, String content, int? baseRev) save;
  final PrjDraftStore _store;
  final Duration delay;

  /// A 409 `file_changed`: the server's copy (the page opens the conflict sheet).
  final void Function(PrjFileConflict theirs, String mine)? onConflict;
  final void Function(PrjFileSaved saved)? onSaved;

  /// The page listens: a save state, a time, an error.
  final ValueNotifier<PrjSaveState> state = ValueNotifier(PrjSaveState.saved);

  int? _rev;
  int? get rev => _rev;
  String? _pending;
  Future<void>? _inFlight;
  Timer? _timer;
  DateTime? savedAt;
  ApiException? error;
  bool _disposed = false;

  bool get hasUnsaved => _pending != null;

  /// The person typed: the text goes to the device now, to the server after [delay].
  void changed(String content) {
    if (_disposed) return;
    _pending = content;
    unawaited(_store.put(PrjLocalDraft(teamId: teamId, path: path, content: content, baseRev: _rev, at: DateTime.now().toUtc())));
    if (state.value == PrjSaveState.conflict) return; // waits for the person's choice
    if (state.value != PrjSaveState.offline) state.value = PrjSaveState.dirty;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(flush()));
  }

  /// Saves the pending text now (leaving the file / page, Ctrl+S, before a run or a submit). Resolves when the
  /// server answered (or the save failed and the draft stays).
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (_disposed) return;
    while (_inFlight != null) {
      await _inFlight;
    }
    final text = _pending;
    if (text == null || state.value == PrjSaveState.conflict) return;
    final run = _send(text);
    _inFlight = run;
    try {
      await run;
    } finally {
      _inFlight = null;
    }
  }

  Future<void> _send(String text) async {
    state.value = PrjSaveState.saving;
    try {
      final r = await save(path, text, _rev);
      _rev = r.rev;
      savedAt = DateTime.now();
      error = null;
      if (identical(_pending, text) || _pending == text) {
        _pending = null;
        await _store.remove(teamId, path);
        if (!_disposed) state.value = PrjSaveState.saved;
      } else if (!_disposed) {
        // typed again while saving: the newer text goes after the pause
        state.value = PrjSaveState.dirty;
        _timer?.cancel();
        _timer = Timer(delay, () => unawaited(flush()));
      }
      onSaved?.call(r);
    } on ApiException catch (e) {
      if (_disposed) return;
      error = e;
      if (e.code == 'file_changed') {
        state.value = PrjSaveState.conflict;
        onConflict?.call(PrjFileConflict.fromDetail(apiErrorDetail(e)), _pending ?? text);
      } else if (e.isNetwork || e.type == ApiErrorType.timeout || e.statusCode == 0) {
        state.value = PrjSaveState.offline;
      } else {
        state.value = PrjSaveState.error;
      }
    }
  }

  /// The person chose after a conflict: [keepMine] re-sends their text on top of the server's [theirsRev];
  /// otherwise the server's copy wins and the draft is dropped.
  Future<void> resolve({required bool keepMine, required int theirsRev}) async {
    _rev = theirsRev == 0 ? null : theirsRev; // 0 = the teammate deleted it: mine is a new file again
    state.value = PrjSaveState.dirty;
    if (keepMine) {
      await flush();
    } else {
      _pending = null;
      await _store.remove(teamId, path);
      state.value = PrjSaveState.saved;
    }
  }

  /// The server copy was reloaded (a teammate's save with nothing typed here): the new base revision.
  void rebase(int rev) {
    if (_pending == null) _rev = rev;
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    state.dispose();
  }
}
