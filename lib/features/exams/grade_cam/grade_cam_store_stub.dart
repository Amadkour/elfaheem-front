// Web: no files. Callers use MemoryGcStore there.
import 'dart:typed_data';

import 'grade_cam_session.dart';

class FileGcStore implements GcStore {
  FileGcStore({required GcKeyProvider keys, String? rootPath}) {
    throw UnsupportedError('FileGcStore needs dart:io');
  }

  @override
  Future<void> saveSession(String id, Uint8List json) => throw UnsupportedError('no files');
  @override
  Future<Uint8List?> loadSession(String id) => throw UnsupportedError('no files');
  @override
  Future<List<String>> listSessions() => throw UnsupportedError('no files');
  @override
  Future<void> deleteSession(String id) => throw UnsupportedError('no files');
  @override
  Future<void> putBlob(String sessionId, String key, Uint8List bytes) => throw UnsupportedError('no files');
  @override
  Future<Uint8List?> getBlob(String sessionId, String key) => throw UnsupportedError('no files');
  @override
  Future<void> deleteBlob(String sessionId, String key) => throw UnsupportedError('no files');
}
