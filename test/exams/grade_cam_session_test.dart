import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_store_file.dart';
import 'package:flutter_test/flutter_test.dart';

const _setup = GcSetup(questions: 3, questionMax: [10], courseworkMax: 20, subject: 'Math');
const _user = GcUser('u1', 'Sara');
final _keys = FixedGcKeyProvider(List<int>.generate(32, (i) => i + 1));

GcValues _vals([num total = 50]) =>
    GcValues(questions: const [10, 10, 10], written: 30, coursework: 20, totalTable: total, totalBox: total);

void main() {
  late MemoryGcStore store;
  late GcSessionRepo repo;
  late GcSession s;
  var tick = 0;
  DateTime clock() => DateTime.utc(2026, 1, 1).add(Duration(seconds: tick++));

  setUp(() async {
    tick = 0;
    store = MemoryGcStore();
    repo = GcSessionRepo(store, clock: clock);
    s = await repo.create(GcMode.entry, _setup, _user);
  });

  test('addCover + undo removes it and reuses the seq', () async {
    final c = s.addCover(seat: '1001', values: _vals(), status: GcCoverStatus.clean);
    expect(c.seq, 1);
    expect(s.total, 1);
    expect(s.clean, 1);
    expect(s.audit.last.action, 'scan');
    s.undo();
    expect(s.total, 0);
    expect(s.audit.last.action, 'undo');
    expect(s.audit.last.coverId, c.id);
    expect(s.addCover(seat: '1002').seq, 1);
    await s.saved;
  });

  test('updateCoverValues, audit old/new and undo', () {
    final c = s.addCover(seat: '1', values: _vals());
    s.updateCoverValues(c.id, 'q2', 7.5);
    expect(c.values!.questions[1], 7.5);
    final a = s.audit.last;
    expect((a.action, a.field, a.oldValue, a.newValue), ('edit_cell', 'q2', '10', '7.5'));
    s.updateCoverValues(c.id, 'totalBox', 47);
    expect(s.coverById(c.id)!.values!.totalBox, 47);
    s.undo();
    expect(s.coverById(c.id)!.values!.totalBox, 50);
    s.undo();
    expect(s.coverById(c.id)!.values!.questions[1], 10);
  });

  test('setStatus, setSeat, setMedia, setSheetRow: audit and undo', () {
    final c = s.addCover(seat: '5');
    s.setStatus(c.id, GcCoverStatus.coverError, reason: 'sum');
    expect(s.errors, 1);
    expect(s.audit.last.newValue, 'coverError');
    s.setStatus(c.id, GcCoverStatus.ignored);
    expect(s.audit.last.action, 'ignore');
    s.setStatus(c.id, GcCoverStatus.added);
    expect(s.audit.last.action, 'add_to_sheet');
    s.undo();
    s.undo();
    expect(s.coverById(c.id)!.status, GcCoverStatus.coverError);
    expect(s.coverById(c.id)!.reason, 'sum');
    s.undo();
    expect(s.coverById(c.id)!.status, GcCoverStatus.pending);
    expect(s.coverById(c.id)!.reason, isNull);

    s.setSeat(c.id, '6');
    expect(s.audit.last.oldValue, '5');
    s.undo();
    expect(c.seat, '5');

    s.setMedia(c.id, photoKey: 'p1', cropKeys: {'q1': 'c1'});
    expect(s.coverById(c.id)!.cropKeys['q1'], 'c1');
    s.undo();
    expect(s.coverById(c.id)!.photoKey, isNull);

    s.setSheetRow(c.id, 12);
    expect(s.coverById(c.id)!.sheetRow, 12);
    s.undo();
    expect(s.coverById(c.id)!.sheetRow, isNull);
  });

  test('attachSheetEdit and sheet state undo', () {
    s.setSheetState({'file': 'a.xlsx'});
    s.attachSheetEdit({'row': 3, 'field': 'total', 'value': 44});
    s.attachSheetEdit({'row': 4, 'field': 'total', 'value': 41});
    expect((s.sheetState!['edits'] as List).length, 2);
    expect(s.audit.last.action, 'sheet_edit');
    s.undo();
    expect((s.sheetState!['edits'] as List).length, 1);
    s.undo();
    expect(s.sheetState, {'file': 'a.xlsx'});
    s.undo();
    expect(s.sheetState, isNull);
    expect(s.canUndo, isFalse);
    s.undo();
    expect(s.audit.where((a) => a.action == 'undo').length, 3);
  });

  test('duplicates and counters', () {
    final a = s.addCover(seat: '2001', status: GcCoverStatus.clean);
    expect(s.coverForSeat('2001')?.id, a.id);
    expect(s.isDuplicateSeat('2001'), isTrue);
    expect(s.isDuplicateSeat('2001', exceptId: a.id), isFalse);
    expect(s.isDuplicateSeat('9'), isFalse);
    final b = s.addCover(seat: '2001', status: GcCoverStatus.duplicate);
    s.addCover(seat: '2002', status: GcCoverStatus.pending);
    s.addCover(seat: '2003', status: GcCoverStatus.coverError);
    expect((s.total, s.clean, s.needingAttention, s.errors), (4, 1, 2, 1));
    s.setStatus(b.id, GcCoverStatus.ignored);
    expect(s.isDuplicateSeat('2001', exceptId: a.id), isFalse);
  });

  test('every operation completes its save before the next', () async {
    final c = s.addCover(seat: '77', values: _vals());
    await s.saved;
    s.setStatus(c.id, GcCoverStatus.clean);
    await s.saved;
    final back = await repo.open(s.id);
    expect(back!.coverById(c.id)!.status, GcCoverStatus.clean);
    expect(back.version, s.version);
  });

  test('500 covers: JSON round trip under 400 ms', () {
    for (var i = 0; i < 500; i++) {
      s.addCover(seat: '${3000 + i}', values: _vals(), status: GcCoverStatus.clean, photoKey: 'p$i', cropKeys: {'q1': 'c$i'});
    }
    // Best of three, so a busy machine (parallel test run) does not fail it.
    late GcSession back;
    var best = 1 << 30;
    for (var run = 0; run < 3; run++) {
      final sw = Stopwatch()..start();
      back = GcSession.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>, store);
      sw.stop();
      if (sw.elapsedMilliseconds < best) best = sw.elapsedMilliseconds;
    }
    expect(back.total, 500);
    expect(back.covers.last.seat, '3499');
    expect(back.audit.length, s.audit.length);
    expect(best, lessThan(400));
  });

  test('resume after a simulated crash, with undo history', () async {
    final c = s.addCover(seat: '11', values: _vals(), status: GcCoverStatus.clean);
    s.updateCoverValues(c.id, 'written', 25);
    s.attachSheetEdit({'row': 1});
    await s.saved;

    final again = GcSessionRepo(store, clock: clock);
    final r = await again.resumeLatest();
    expect(r!.id, s.id);
    expect(jsonEncode(r.toJson()), jsonEncode(s.toJson()));
    r.undo();
    r.undo();
    expect(r.coverById(c.id)!.values!.written, 30);
    expect(r.addCover(seat: '12').seq, 2);
    await r.saved;

    await again.finish(s.id);
    expect(await again.resumeLatest(), isNull);
    expect((await again.list()).length, 1);
    await again.delete(s.id);
    expect(await again.list(), isEmpty);
  });

  test('encryption round trip and no plain seat in the stored bytes', () async {
    final enc = MemoryGcStore(crypto: GcCrypto(_keys));
    final r = GcSessionRepo(enc, clock: clock);
    final es = await r.create(GcMode.review, _setup, _user, title: 'T');
    es.addCover(seat: '8675309', values: _vals());
    await es.saved;
    final raw = enc.sessions[es.id]!;
    expect(utf8.decode(raw, allowMalformed: true).contains('8675309'), isFalse);
    expect(utf8.decode(raw, allowMalformed: true).contains('seat'), isFalse);
    final back = await r.open(es.id);
    expect(back!.covers.single.seat, '8675309');
    expect(back.mode, GcMode.review);
    await es.putBlob('p', Uint8List.fromList([1, 2, 3]));
    expect(await es.getBlob('p'), [1, 2, 3]);
    expect(enc.blobs.values.single, isNot([1, 2, 3]));
    // wrong key cannot open it
    final bad = MemoryGcStore(crypto: GcCrypto(FixedGcKeyProvider(List<int>.filled(32, 9))))..sessions.addAll(enc.sessions);
    expect(await bad.loadSession(es.id), isNull);
  });

  group('FileGcStore', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('gc_test'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('atomic save, encrypted on disk, corrupt main falls back to .bak', () async {
      final fs = FileGcStore(keys: _keys, rootPath: tmp.path);
      final r = GcSessionRepo(fs, clock: clock);
      final fsess = await r.create(GcMode.entry, _setup, _user);
      final c = fsess.addCover(seat: '4242424', values: _vals(), status: GcCoverStatus.clean);
      await fsess.saved;
      fsess.setStatus(c.id, GcCoverStatus.corrected);
      await fsess.saved;

      final dir = Directory('${tmp.path}/${fsess.id}');
      final main = File('${dir.path}/session.json');
      expect(File('${dir.path}/session.json.bak').existsSync(), isTrue);
      expect(File('${dir.path}/session.json.tmp').existsSync(), isFalse);
      expect(utf8.decode(main.readAsBytesSync(), allowMalformed: true).contains('4242424'), isFalse);

      main.writeAsBytesSync([1, 2, 3, 4, 5]);
      final back = await GcSessionRepo(FileGcStore(keys: _keys, rootPath: tmp.path)).open(fsess.id);
      // the .bak is the state before the last change
      expect(back!.coverById(c.id)!.status, GcCoverStatus.clean);

      await fsess.putBlob('photo', Uint8List.fromList([9, 8, 7]));
      expect(await fs.getBlob(fsess.id, 'photo'), [9, 8, 7]);
      expect(await fs.listSessions(), [fsess.id]);
      await fs.deleteSession(fsess.id);
      expect(await fs.listSessions(), isEmpty);
    });
  });
}
