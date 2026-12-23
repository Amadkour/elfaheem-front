// Grade Cam session store: the covers scanned in one sitting, their audit trail and undo, saved after EVERY change
// so a killed app or a dead phone loses nothing. Pure Dart (plus ChangeNotifier): the disk lives behind [GcStore]
// (grade_cam_store_file.dart for phones, [MemoryGcStore] for tests and the web). Photos and crops are separate blobs,
// so one save is the session JSON only.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'grade_cam_rules.dart';

enum GcMode { entry, review }

enum GcCoverStatus {
  clean,
  corrected,

  /// Review: the sheet is kept, the booklet must be fixed.
  needsCorrection,

  /// A real arithmetic error on the cover.
  coverError,

  /// Review: added to the sheet.
  added,
  ignored,
  duplicate,

  /// Waiting for a person.
  pending,
}

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

class GcUser {
  const GcUser(this.id, this.name);
  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  static GcUser fromJson(Map<String, dynamic> j) => GcUser('${j['id'] ?? ''}', '${j['name'] ?? ''}');
}

/// One scanned cover.
class GcCover {
  GcCover({
    required this.id,
    required this.seq,
    this.seat,
    this.values,
    this.status = GcCoverStatus.pending,
    this.reason,
    this.photoKey,
    Map<String, String>? cropKeys,
    required this.scannedAt,
    this.decidedBy,
    this.sheetRow,
  }) : cropKeys = cropKeys ?? {};

  final String id;
  final int seq;
  String? seat;
  GcValues? values;
  GcCoverStatus status;

  /// Free note / reason for the status.
  String? reason;
  String? photoKey;
  Map<String, String> cropKeys;
  final DateTime scannedAt;
  String? decidedBy;

  /// Review mode: the matched row of the sheet.
  int? sheetRow;

  Map<String, dynamic> toJson() => {
        'id': id,
        'seq': seq,
        'seat': seat,
        'values': values?.toJson(),
        'status': status.name,
        'reason': reason,
        'photo': photoKey,
        'crops': cropKeys,
        'scanned_at': scannedAt.toUtc().toIso8601String(),
        'decided_by': decidedBy,
        'sheet_row': sheetRow,
      };

  static GcCover fromJson(Map<String, dynamic> j) => GcCover(
        id: '${j['id']}',
        seq: (j['seq'] as num).toInt(),
        seat: j['seat'] as String?,
        values: j['values'] == null ? null : GcValues.fromJson((j['values'] as Map).cast<String, dynamic>()),
        status: _enumByName(GcCoverStatus.values, j['status'], GcCoverStatus.pending),
        reason: j['reason'] as String?,
        photoKey: j['photo'] as String?,
        cropKeys: {for (final e in ((j['crops'] ?? {}) as Map).entries) '${e.key}': '${e.value}'},
        scannedAt: DateTime.parse('${j['scanned_at']}').toUtc(),
        decidedBy: j['decided_by'] as String?,
        sheetRow: (j['sheet_row'] as num?)?.toInt(),
      );
}

/// One line of the audit trail.
class GcAuditEntry {
  const GcAuditEntry({
    required this.at,
    required this.by,
    required this.action,
    this.coverId,
    this.field,
    this.oldValue,
    this.newValue,
  });

  /// UTC.
  final DateTime at;
  final GcUser by;

  /// scan, edit_cell, set_status, set_seat, add_to_sheet, apply_sheet_value, ignore, undo, export, sheet_edit, ...
  final String action;
  final String? coverId, field, oldValue, newValue;

  Map<String, dynamic> toJson() => {
        'at': at.toUtc().toIso8601String(),
        'by': by.toJson(),
        'action': action,
        'cover': coverId,
        'field': field,
        'old': oldValue,
        'new': newValue,
      };

  static GcAuditEntry fromJson(Map<String, dynamic> j) => GcAuditEntry(
        at: DateTime.parse('${j['at']}').toUtc(),
        by: GcUser.fromJson((j['by'] as Map).cast<String, dynamic>()),
        action: '${j['action']}',
        coverId: j['cover'] as String?,
        field: j['field'] as String?,
        oldValue: j['old'] as String?,
        newValue: j['new'] as String?,
      );
}

/// What one undo has to put back: the cover as it was (null = it did not exist), or the sheet state.
class GcUndo {
  GcUndo({required this.action, this.coverId, this.before, this.sheetBefore, this.touchesSheet = false, required this.nextSeq});
  final String action;
  final String? coverId;
  final Map<String, dynamic>? before;
  final Map<String, dynamic>? sheetBefore;
  final bool touchesSheet;
  final int nextSeq;

  Map<String, dynamic> toJson() => {
        'action': action,
        'cover': coverId,
        'before': before,
        'sheet_before': sheetBefore,
        'touches_sheet': touchesSheet,
        'next_seq': nextSeq,
      };

  static GcUndo fromJson(Map<String, dynamic> j) => GcUndo(
        action: '${j['action']}',
        coverId: j['cover'] as String?,
        before: (j['before'] as Map?)?.cast<String, dynamic>(),
        sheetBefore: (j['sheet_before'] as Map?)?.cast<String, dynamic>(),
        touchesSheet: j['touches_sheet'] == true,
        nextSeq: (j['next_seq'] as num).toInt(),
      );
}

/// The cell of a key as written in the audit and the crop map ('q3', 'written', 'totalTable' style names).
GcCell? gcCellOfKey(String key) {
  final q = RegExp(r'^q(\d+)$').firstMatch(key);
  if (q != null) return GcCell(GcField.question, int.parse(q.group(1)!) - 1);
  for (final f in GcField.values) {
    if (f != GcField.question && f.name == key) return GcCell(f);
  }
  return null;
}

class GcSession extends ChangeNotifier {
  GcSession({
    required this.id,
    required this.mode,
    required this.setup,
    required this.title,
    required this.createdBy,
    required this.createdAt,
    required GcStore store,
    DateTime Function()? clock,
    DateTime? updatedAt,
    List<GcCover>? covers,
    List<GcAuditEntry>? audit,
    this.sheetState,
    this.version = 0,
    this.finished = false,
    int nextSeq = 1,
    List<GcUndo>? undo,
  })  : _store = store,
        _clock = clock ?? DateTime.now,
        updatedAt = updatedAt ?? createdAt,
        covers = covers ?? [],
        audit = audit ?? [],
        _nextSeq = nextSeq,
        _undo = undo ?? [],
        actor = createdBy;

  static const maxUndo = 100;

  final String id;
  final GcMode mode;
  final GcSetup setup;
  String title;
  final GcUser createdBy;
  final DateTime createdAt;
  DateTime updatedAt;
  final List<GcCover> covers;
  final List<GcAuditEntry> audit;

  /// The sheet module's own JSON (file name, column map, pending edits).
  Map<String, dynamic>? sheetState;
  int version;
  bool finished;

  /// Who the next operations are recorded as (the signed-in user).
  GcUser actor;

  /// Linked to another device (D-2866): its covers travel one by one (link/gc_link_controller.dart), so the
  /// whole-document background save stays off. Not saved: the page that links it sets it.
  bool linked = false;

  final GcStore _store;
  final DateTime Function() _clock;
  final List<GcUndo> _undo;
  int _nextSeq;
  int _idCounter = 0;

  /// Completes when everything done so far is on disk. A new one after every operation; the caller awaits it
  /// before acknowledging the cover.
  Future<void> saved = Future.value();

  bool get canUndo => _undo.isNotEmpty;

  // ---- counters ----
  int get total => covers.length;
  int _count(bool Function(GcCoverStatus) f) => covers.where((c) => f(c.status)).length;
  int get clean => _count((s) => s == GcCoverStatus.clean);
  int get corrected => _count((s) => s == GcCoverStatus.corrected);
  int get needingAttention =>
      _count((s) => s == GcCoverStatus.pending || s == GcCoverStatus.needsCorrection || s == GcCoverStatus.duplicate);
  int get errors => _count((s) => s == GcCoverStatus.coverError);

  GcCover? coverById(String id) {
    for (final c in covers) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ---- duplicates ----
  GcCover? coverForSeat(String code) {
    final k = code.trim();
    if (k.isEmpty) return null;
    for (final c in covers) {
      if (c.seat?.trim() == k && c.status != GcCoverStatus.ignored) return c;
    }
    return null;
  }

  bool isDuplicateSeat(String code, {String? exceptId}) {
    final k = code.trim();
    if (k.isEmpty) return false;
    return covers.any((c) => c.id != exceptId && c.seat?.trim() == k && c.status != GcCoverStatus.ignored);
  }

  // ---- operations ----
  GcCover addCover({
    String? seat,
    GcValues? values,
    GcCoverStatus status = GcCoverStatus.pending,
    String? reason,
    String? photoKey,
    Map<String, String>? cropKeys,
    int? sheetRow,
    String? decidedBy,
  }) {
    final now = _clock().toUtc();
    final seq = _nextSeq;
    final c = GcCover(
      id: '$id-$seq-${(++_idCounter).toRadixString(36)}${now.microsecondsSinceEpoch.toRadixString(36)}',
      seq: seq,
      seat: seat,
      values: values,
      status: status,
      reason: reason,
      photoKey: photoKey,
      cropKeys: cropKeys,
      scannedAt: now,
      decidedBy: decidedBy,
      sheetRow: sheetRow,
    );
    _push(GcUndo(action: 'scan', coverId: c.id, nextSeq: _nextSeq));
    _nextSeq = seq + 1;
    covers.add(c);
    _log('scan', cover: c.id, field: 'status', newValue: status.name);
    _commit();
    return c;
  }

  /// Sets one cell ([cellKey] 'q1'.., 'written', 'coursework', 'practical', 'totalTable', 'totalBox') to [newValue]
  /// (null = empty). Recomputes nothing: the caller re-decides and calls [setStatus].
  void updateCoverValues(String coverId, String cellKey, num? newValue) {
    final c = _need(coverId);
    final cell = gcCellOfKey(cellKey);
    if (cell == null) throw ArgumentError.value(cellKey, 'cellKey');
    final base = c.values ??
        GcValues(questions: List<num?>.filled(setup.questions, null), written: null, coursework: null, totalTable: null);
    if (cell.field == GcField.question && cell.index >= base.questions.length) {
      throw RangeError.index(cell.index, base.questions);
    }
    final old = base.valueOf(cell);
    _pushCover('edit_cell', c);
    c.values = base.withCell(cell, newValue);
    _log('edit_cell', cover: c.id, field: cellKey, oldValue: _s(old), newValue: _s(newValue));
    _commit();
  }

  void setStatus(String coverId, GcCoverStatus status, {String? reason, String? action}) {
    final c = _need(coverId);
    final old = c.status;
    _pushCover('set_status', c);
    c.status = status;
    if (reason != null) c.reason = reason;
    c.decidedBy = actor.id;
    final a = action ??
        switch (status) {
          GcCoverStatus.ignored => 'ignore',
          GcCoverStatus.added => 'add_to_sheet',
          _ => 'set_status',
        };
    _log(a, cover: c.id, field: 'status', oldValue: old.name, newValue: status.name);
    _commit();
  }

  void setSeat(String coverId, String? code) {
    final c = _need(coverId);
    final old = c.seat;
    _pushCover('set_seat', c);
    c.seat = code;
    _log('set_seat', cover: c.id, field: 'seat', oldValue: old, newValue: code);
    _commit();
  }

  /// Photo and per-cell crop keys of a cover (the blobs are already in the store).
  void setMedia(String coverId, {String? photoKey, Map<String, String>? cropKeys}) {
    final c = _need(coverId);
    _pushCover('set_media', c);
    if (photoKey != null) c.photoKey = photoKey;
    if (cropKeys != null) c.cropKeys = {...cropKeys};
    _log('set_media', cover: c.id, field: 'photo', newValue: c.photoKey);
    _commit();
  }

  /// Review mode: the sheet row this cover matches.
  void setSheetRow(String coverId, int? row) {
    final c = _need(coverId);
    final old = c.sheetRow;
    _pushCover('match_sheet', c);
    c.sheetRow = row;
    _log('match_sheet', cover: c.id, field: 'sheet_row', oldValue: _s(old), newValue: _s(row));
    _commit();
  }

  /// A change to apply to the sheet later (the sheet module defines the keys; 'cover' may name a cover id).
  void attachSheetEdit(Map<String, dynamic> edit) {
    _push(GcUndo(
        action: 'sheet_edit', coverId: edit['cover'] as String?, sheetBefore: _copyMap(sheetState), touchesSheet: true, nextSeq: _nextSeq));
    final s = _copyMap(sheetState) ?? <String, dynamic>{};
    s['edits'] = [...((s['edits'] as List?) ?? const []), _copyMap(edit)];
    sheetState = s;
    _log('sheet_edit', cover: edit['cover'] as String?, field: '${edit['field'] ?? ''}', newValue: _s(edit['value']));
    _commit();
  }

  /// Replaces the sheet module's state (file name, column map, ...).
  void setSheetState(Map<String, dynamic>? state) {
    _push(GcUndo(action: 'sheet_state', sheetBefore: _copyMap(sheetState), touchesSheet: true, nextSeq: _nextSeq));
    sheetState = _copyMap(state);
    _log('sheet_state');
    _commit();
  }

  /// An export happened (kept in the audit; not undoable).
  void recordExport(String what) {
    _log('export', newValue: what);
    _commit();
  }

  void finish() {
    finished = true;
    _log('finish');
    _commit();
  }

  /// Reverts exactly the last operation and logs an `undo` entry.
  void undo() {
    if (_undo.isEmpty) return;
    final u = _undo.removeLast();
    if (u.touchesSheet) {
      sheetState = _copyMap(u.sheetBefore);
    } else if (u.coverId != null) {
      final i = covers.indexWhere((c) => c.id == u.coverId);
      if (u.before == null) {
        if (i >= 0) covers.removeAt(i);
        _nextSeq = u.nextSeq;
      } else if (i >= 0) {
        covers[i] = GcCover.fromJson(u.before!);
      }
    }
    _log('undo', cover: u.coverId, field: u.action);
    _commit();
  }

  /// A linked session (D-2866): a cover as the other device saved it. Replaces the local one (its photo and crops
  /// stay: they never leave the device that took them) or adds it. No undo step and no audit line: the device
  /// that made the change logged it, and an undo here must never take back the other device's work.
  void applyRemoteCover(GcCover incoming) {
    final i = covers.indexWhere((c) => c.id == incoming.id);
    if (i >= 0) {
      final old = covers[i];
      incoming.photoKey ??= old.photoKey;
      if (incoming.cropKeys.isEmpty) incoming.cropKeys = old.cropKeys;
      covers[i] = incoming;
    } else {
      covers.add(incoming);
      covers.sort((a, b) => a.seq.compareTo(b.seq));
    }
    if (incoming.seq >= _nextSeq) _nextSeq = incoming.seq + 1;
    _commit();
  }

  /// A linked session: the other device removed [coverId] (an undone scan). Nothing to undo here either.
  void removeRemoteCover(String coverId) {
    final before = covers.length;
    covers.removeWhere((c) => c.id == coverId);
    if (covers.length != before) _commit();
  }

  // ---- internals ----
  GcCover _need(String coverId) {
    final c = coverById(coverId);
    if (c == null) throw StateError('no cover $coverId');
    return c;
  }

  void _push(GcUndo u) {
    _undo.add(u);
    if (_undo.length > maxUndo) _undo.removeAt(0);
  }

  void _pushCover(String action, GcCover c) => _push(GcUndo(action: action, coverId: c.id, before: c.toJson(), nextSeq: _nextSeq));

  void _log(String action, {String? cover, String? field, String? oldValue, String? newValue}) {
    audit.add(GcAuditEntry(
      at: _clock().toUtc(),
      by: actor,
      action: action,
      coverId: cover,
      field: field,
      oldValue: oldValue,
      newValue: newValue,
    ));
  }

  void _commit() {
    version++;
    updatedAt = _clock().toUtc();
    // Encoded now (a snapshot), written in order: a later save never overtakes an earlier one.
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(toJson())));
    saved = saved.catchError((_) {}).then((_) => _store.saveSession(id, bytes));
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'mode': mode.name,
        'setup': setup.toJson(),
        'title': title,
        'created_by': createdBy.toJson(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'version': version,
        'finished': finished,
        'next_seq': _nextSeq,
        'covers': [for (final c in covers) c.toJson()],
        'audit': [for (final a in audit) a.toJson()],
        'sheet_state': sheetState,
        'undo': [for (final u in _undo) u.toJson()],
      };

  static GcSession fromJson(Map<String, dynamic> j, GcStore store, {DateTime Function()? clock}) => GcSession(
        id: '${j['id']}',
        mode: _enumByName(GcMode.values, j['mode'], GcMode.entry),
        setup: GcSetup.fromJson((j['setup'] as Map).cast<String, dynamic>()),
        title: '${j['title'] ?? ''}',
        createdBy: GcUser.fromJson((j['created_by'] as Map).cast<String, dynamic>()),
        createdAt: DateTime.parse('${j['created_at']}').toUtc(),
        updatedAt: DateTime.parse('${j['updated_at']}').toUtc(),
        store: store,
        clock: clock,
        covers: [for (final c in (j['covers'] as List)) GcCover.fromJson((c as Map).cast<String, dynamic>())],
        audit: [for (final a in (j['audit'] as List)) GcAuditEntry.fromJson((a as Map).cast<String, dynamic>())],
        sheetState: (j['sheet_state'] as Map?)?.cast<String, dynamic>(),
        version: (j['version'] as num?)?.toInt() ?? 0,
        finished: j['finished'] == true,
        nextSeq: (j['next_seq'] as num?)?.toInt() ?? 1,
        undo: [for (final u in ((j['undo'] ?? const []) as List)) GcUndo.fromJson((u as Map).cast<String, dynamic>())],
      );

  /// Blobs of this session (photos, crops).
  Future<void> putBlob(String key, Uint8List bytes) => _store.putBlob(id, key, bytes);
  Future<Uint8List?> getBlob(String key) => _store.getBlob(id, key);
  Future<void> deleteBlob(String key) => _store.deleteBlob(id, key);
}

String? _s(Object? v) => v?.toString();

Map<String, dynamic>? _copyMap(Map? m) => m == null ? null : (jsonDecode(jsonEncode(m)) as Map).cast<String, dynamic>();

// ---------------------------------------------------------------------------------------------------------------
// Storage

/// Where sessions live. Bytes in, bytes out; encryption and the .bak fallback are the implementation's business.
abstract class GcStore {
  Future<void> saveSession(String id, Uint8List json);

  /// null when there is no readable copy.
  Future<Uint8List?> loadSession(String id);
  Future<List<String>> listSessions();
  Future<void> deleteSession(String id);
  Future<void> putBlob(String sessionId, String key, Uint8List bytes);
  Future<Uint8List?> getBlob(String sessionId, String key);
  Future<void> deleteBlob(String sessionId, String key);
}

/// The at-rest key.
abstract class GcKeyProvider {
  Future<List<int>> key();
}

class FixedGcKeyProvider implements GcKeyProvider {
  const FixedGcKeyProvider(this._key);
  final List<int> _key;
  @override
  Future<List<int>> key() async => _key;
}

/// A random 32-byte key made once and kept in the platform's secure storage under 'grade_cam_key'.
class SecureGcKeyProvider implements GcKeyProvider {
  SecureGcKeyProvider({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
            );
  static const storageKey = 'grade_cam_key';
  final FlutterSecureStorage _storage;
  List<int>? _cached;
  Future<List<int>>? _pending;

  @override
  Future<List<int>> key() => _cached != null ? Future.value(_cached) : (_pending ??= _load());

  Future<List<int>> _load() async {
    final have = await _storage.read(key: storageKey);
    if (have != null) {
      final k = base64Decode(have);
      if (k.length == 32) return _cached = k;
    }
    final rnd = math.Random.secure();
    final k = List<int>.generate(32, (_) => rnd.nextInt(256));
    await _storage.write(key: storageKey, value: base64Encode(k));
    return _cached = k;
  }
}

/// AES-256-GCM: nonce (12) + ciphertext + tag (16).
class GcCrypto {
  GcCrypto(this.keys);
  final GcKeyProvider keys;
  static final _aes = AesGcm.with256bits();

  Future<Uint8List> seal(Uint8List plain) async {
    final box = await _aes.encrypt(plain, secretKey: SecretKey(await keys.key()));
    return Uint8List.fromList(box.concatenation());
  }

  /// Throws when the key or the bytes are wrong (the tag is checked).
  Future<Uint8List> open(Uint8List sealed) async {
    final box = SecretBox.fromConcatenation(sealed, nonceLength: 12, macLength: 16);
    return Uint8List.fromList(await _aes.decrypt(box, secretKey: SecretKey(await keys.key())));
  }
}

/// Tests and the web. Keeps bytes (sealed when a [GcCrypto] is given), the previous copy too, like the file store.
class MemoryGcStore implements GcStore {
  MemoryGcStore({this.crypto});
  final GcCrypto? crypto;
  final Map<String, Uint8List> sessions = {};
  final Map<String, Uint8List> backups = {};
  final Map<String, Uint8List> blobs = {};

  Future<Uint8List> _seal(Uint8List b) async => crypto == null ? b : crypto!.seal(b);

  Future<Uint8List?> _open(Uint8List? b) async {
    if (b == null) return null;
    try {
      final plain = crypto == null ? b : await crypto!.open(b);
      jsonDecode(utf8.decode(plain));
      return plain;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSession(String id, Uint8List json) async {
    final sealed = await _seal(json);
    final old = sessions[id];
    if (old != null) backups[id] = old;
    sessions[id] = sealed;
  }

  @override
  Future<Uint8List?> loadSession(String id) async => await _open(sessions[id]) ?? await _open(backups[id]);

  @override
  Future<List<String>> listSessions() async => sessions.keys.toList();

  @override
  Future<void> deleteSession(String id) async {
    sessions.remove(id);
    backups.remove(id);
    blobs.removeWhere((k, _) => k.startsWith('$id/'));
  }

  @override
  Future<void> putBlob(String sessionId, String key, Uint8List bytes) async => blobs['$sessionId/$key'] = await _seal(bytes);

  @override
  Future<Uint8List?> getBlob(String sessionId, String key) async {
    final b = blobs['$sessionId/$key'];
    if (b == null) return null;
    try {
      return crypto == null ? b : await crypto!.open(b);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteBlob(String sessionId, String key) async => blobs.remove('$sessionId/$key');
}

// ---------------------------------------------------------------------------------------------------------------

/// Create, resume, list, open, finish, delete.
class GcSessionRepo {
  GcSessionRepo(this.store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;
  final GcStore store;
  final DateTime Function() _clock;

  Future<GcSession> create(GcMode mode, GcSetup setup, GcUser user, {String title = ''}) async {
    final now = _clock().toUtc();
    final id = '${now.microsecondsSinceEpoch.toRadixString(36)}${math.Random().nextInt(1 << 20).toRadixString(36)}';
    final s = GcSession(
      id: id,
      mode: mode,
      setup: setup,
      title: title.isEmpty ? setup.subject : title,
      createdBy: user,
      createdAt: now,
      store: store,
      clock: _clock,
    );
    await store.saveSession(id, Uint8List.fromList(utf8.encode(jsonEncode(s.toJson()))));
    return s;
  }

  Future<GcSession?> open(String id) async {
    final bytes = await store.loadSession(id);
    if (bytes == null) return null;
    try {
      return GcSession.fromJson((jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>(), store, clock: _clock);
    } catch (_) {
      return null;
    }
  }

  /// Every readable session, newest change first.
  Future<List<GcSession>> list() async {
    final out = <GcSession>[];
    for (final id in await store.listSessions()) {
      final s = await open(id);
      if (s != null) out.add(s);
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  /// The most recently changed session that is not finished.
  Future<GcSession?> resumeLatest() async {
    for (final s in await list()) {
      if (!s.finished) return s;
    }
    return null;
  }

  Future<void> finish(String id) async {
    final s = await open(id);
    if (s == null) return;
    s.finish();
    await s.saved;
  }

  Future<void> delete(String id) => store.deleteSession(id);
}
