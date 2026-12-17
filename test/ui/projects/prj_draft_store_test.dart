// The workspace's device drafts and autosave (lib/features/courses/projects/workspace/prj_draft_store.dart, F4):
// a draft is kept per team and path with its base revision, the store stays under its size cap (oldest first), and
// the autosaver sends ONE save 2 s after the last keystroke, keeps the draft while offline, and stops on a 409.
// The timers run inside testWidgets (its fake clock); shared_preferences is the in-memory mock.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_draft_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PrjLocalDraft _d(String path, String content, {int team = 9, int? rev = 3}) =>
    PrjLocalDraft(teamId: team, path: path, content: content, baseRev: rev, at: DateTime.utc(2026, 12, 17));

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
  });

  group('PrjDraftStore', () {
    test('put / read / all / remove, per team', () async {
      final s = PrjDraftStore();
      await s.put(_d('main.py', 'print(1)'));
      await s.put(_d('main.py', 'print(2)', team: 10));
      final r = await s.read(9, 'main.py');
      expect(r?.content, 'print(1)');
      expect(r?.baseRev, 3);
      expect((await s.all(9)).map((d) => d.path), ['main.py']);
      await s.remove(9, 'main.py');
      expect(await s.read(9, 'main.py'), isNull);
      expect((await s.read(10, 'main.py'))?.content, 'print(2)');
    });

    test('a new file keeps a null base revision; rename moves the draft', () async {
      final s = PrjDraftStore();
      await s.put(_d('a.py', 'x', rev: null));
      await s.rename(9, 'a.py', 'b.py');
      expect(await s.read(9, 'a.py'), isNull);
      final b = await s.read(9, 'b.py');
      expect(b?.content, 'x');
      expect(b?.baseRev, isNull);
    });

    test('over the cap the oldest drafts go first, the newest stays', () async {
      final s = PrjDraftStore(maxBytes: 400);
      await s.put(_d('one.py', 'a' * 150));
      await s.put(_d('two.py', 'b' * 150));
      await s.put(_d('three.py', 'c' * 150));
      expect(await s.read(9, 'one.py'), isNull);
      expect((await s.read(9, 'three.py'))?.content, 'c' * 150);
      final all = (await s.all(9)).map((d) => d.path).toList();
      expect(all.contains('three.py'), isTrue);
      expect(all.length, lessThan(3));
    });

    test('a draft larger than the cap is not kept', () async {
      final s = PrjDraftStore(maxBytes: 100);
      await s.put(_d('big.py', 'x' * 500));
      expect(await s.read(9, 'big.py'), isNull);
    });
  });

  group('PrjAutosaver', () {
    testWidgets('typing three times inside 2 s sends ONE save, after the pause', (tester) async {
      final store = PrjDraftStore();
      final sent = <String>[];
      final a = PrjAutosaver(
        teamId: 9,
        path: 'main.py',
        rev: 3,
        store: store,
        save: (p, c, base) async {
          sent.add('$p@$base:$c');
          return PrjFileSaved(path: p, rev: (base ?? 0) + 1);
        },
      );
      a.changed('p');
      await tester.pump(const Duration(milliseconds: 500));
      a.changed('pr');
      await tester.pump(const Duration(milliseconds: 500));
      a.changed('pri');
      expect(a.state.value, PrjSaveState.dirty);
      expect((await store.read(9, 'main.py'))?.content, 'pri'); // on the device at once
      await tester.pump(const Duration(milliseconds: 1900));
      expect(sent, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(sent, ['main.py@3:pri']);
      expect(a.state.value, PrjSaveState.saved);
      expect(a.rev, 4);
      expect(await store.read(9, 'main.py'), isNull); // the server has it
      a.dispose();
    });

    testWidgets('flush saves at once; the next save starts from the new revision', (tester) async {
      final bases = <int?>[];
      final a = PrjAutosaver(
        teamId: 9,
        path: 'main.py',
        rev: 3,
        store: PrjDraftStore(),
        save: (p, c, base) async {
          bases.add(base);
          return PrjFileSaved(path: p, rev: (base ?? 0) + 1);
        },
      );
      a.changed('one');
      await a.flush();
      a.changed('two');
      await a.flush();
      expect(bases, [3, 4]);
      expect(a.hasUnsaved, isFalse);
      a.dispose();
    });

    testWidgets('offline: the draft stays on the device and the next change retries', (tester) async {
      final store = PrjDraftStore();
      var online = false;
      final a = PrjAutosaver(
        teamId: 9,
        path: 'main.py',
        rev: 3,
        store: store,
        save: (p, c, base) async {
          if (!online) throw const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network);
          return PrjFileSaved(path: p, rev: 4);
        },
      );
      a.changed('x = 1');
      await a.flush();
      expect(a.state.value, PrjSaveState.offline);
      expect((await store.read(9, 'main.py'))?.content, 'x = 1');
      online = true;
      a.changed('x = 2');
      expect(a.state.value, PrjSaveState.offline); // still says offline until a save gets through
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(a.state.value, PrjSaveState.saved);
      expect(await store.read(9, 'main.py'), isNull);
      a.dispose();
    });

    testWidgets('a 409 file_changed hands the server copy over and stops saving', (tester) async {
      PrjFileConflict? got;
      String? mine;
      var calls = 0;
      final a = PrjAutosaver(
        teamId: 9,
        path: 'main.py',
        rev: 3,
        store: PrjDraftStore(),
        onConflict: (theirs, m) => (got, mine) = (theirs, m),
        save: (p, c, base) async {
          calls++;
          if (base == 3) {
            throw const ApiException(statusCode: 409, message: 'changed', code: 'file_changed', body: {
              'detail': {
                'code': 'file_changed',
                'rev': 5,
                'by': {'id': 2, 'name': 'Mariam'},
                'content': 'theirs',
              },
            });
          }
          return PrjFileSaved(path: p, rev: (base ?? 0) + 1);
        },
      );
      a.changed('mine');
      await a.flush();
      expect(a.state.value, PrjSaveState.conflict);
      expect(got?.rev, 5);
      expect(got?.by?.name, 'Mariam');
      expect(got?.content, 'theirs');
      expect(mine, 'mine');
      a.changed('mine 2');
      await tester.pump(const Duration(seconds: 3));
      expect(calls, 1); // nothing sent while the person has not chosen
      await a.resolve(keepMine: true, theirsRev: 5);
      expect(calls, 2);
      expect(a.state.value, PrjSaveState.saved);
      expect(a.rev, 6);
      a.dispose();
    });

    testWidgets('taking the teammate\'s copy drops the draft', (tester) async {
      final store = PrjDraftStore();
      final a = PrjAutosaver(
        teamId: 9,
        path: 'main.py',
        rev: 3,
        store: store,
        save: (p, c, base) async => throw const ApiException(statusCode: 409, message: 'x', code: 'file_changed', body: {
          'detail': {'code': 'file_changed', 'rev': 5, 'content': 'theirs'},
        }),
      );
      a.changed('mine');
      await a.flush();
      await a.resolve(keepMine: false, theirsRev: 5);
      expect(a.state.value, PrjSaveState.saved);
      expect(a.rev, 5);
      expect(await store.read(9, 'main.py'), isNull);
      a.dispose();
    });
  });
}
