// Phones and desktop: documents/grade_cam/SESSION_ID/session.json (+ .bak) and blobs/KEY.bin, all sealed with
// AES-GCM. session.json is written atomically: .tmp, flush, previous file kept as .bak, rename.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'grade_cam_session.dart';

class FileGcStore implements GcStore {
  /// [rootPath] replaces documents/grade_cam (tests).
  FileGcStore({required GcKeyProvider keys, String? rootPath}) : _crypto = GcCrypto(keys), _rootPath = rootPath;

  final GcCrypto _crypto;
  final String? _rootPath;
  Directory? _root;

  Future<Directory> _rootDir() async {
    if (_root != null) return _root!;
    final path = _rootPath ?? '${(await getApplicationDocumentsDirectory()).path}${Platform.pathSeparator}grade_cam';
    return _root = await Directory(path).create(recursive: true);
  }

  static String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  Future<Directory> _dir(String id) async {
    final d = Directory('${(await _rootDir()).path}${Platform.pathSeparator}${_safe(id)}');
    return d.create(recursive: true);
  }

  File _f(Directory d, String name) => File('${d.path}${Platform.pathSeparator}$name');

  @override
  Future<void> saveSession(String id, Uint8List json) async {
    final d = await _dir(id);
    final sealed = await _crypto.seal(json);
    final tmp = _f(d, 'session.json.tmp');
    final raf = await tmp.open(mode: FileMode.write);
    try {
      await raf.writeFrom(sealed);
      await raf.flush();
    } finally {
      await raf.close();
    }
    final main = _f(d, 'session.json');
    if (await main.exists()) {
      await main.copy(_f(d, 'session.json.bak').path);
    }
    await tmp.rename(main.path);
  }

  Future<Uint8List?> _tryRead(File f) async {
    try {
      if (!await f.exists()) return null;
      final plain = await _crypto.open(await f.readAsBytes());
      jsonDecode(utf8.decode(plain));
      return plain;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> loadSession(String id) async {
    final d = await _dir(id);
    return await _tryRead(_f(d, 'session.json')) ?? await _tryRead(_f(d, 'session.json.bak'));
  }

  @override
  Future<List<String>> listSessions() async {
    final out = <String>[];
    await for (final e in (await _rootDir()).list()) {
      if (e is Directory && (await _f(e, 'session.json').exists() || await _f(e, 'session.json.bak').exists())) {
        out.add(e.uri.pathSegments.where((s) => s.isNotEmpty).last);
      }
    }
    return out;
  }

  @override
  Future<void> deleteSession(String id) async {
    final d = Directory('${(await _rootDir()).path}${Platform.pathSeparator}${_safe(id)}');
    if (await d.exists()) await d.delete(recursive: true);
  }

  Future<File> _blob(String sessionId, String key) async {
    final d = Directory('${(await _dir(sessionId)).path}${Platform.pathSeparator}blobs');
    await d.create(recursive: true);
    return _f(d, '${_safe(key)}.bin');
  }

  @override
  Future<void> putBlob(String sessionId, String key, Uint8List bytes) async =>
      (await _blob(sessionId, key)).writeAsBytes(await _crypto.seal(bytes), flush: true);

  @override
  Future<Uint8List?> getBlob(String sessionId, String key) async {
    final f = await _blob(sessionId, key);
    if (!await f.exists()) return null;
    try {
      return await _crypto.open(await f.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteBlob(String sessionId, String key) async {
    final f = await _blob(sessionId, key);
    if (await f.exists()) await f.delete();
  }
}
