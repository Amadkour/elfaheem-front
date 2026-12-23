// Grade Cam: everything the screens reach outside of themselves, in one place with real defaults, so a widget test
// hands in fakes (no camera, no server, no disk, no file dialog).
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/exams/paper/scan/omr_camera.dart';
import 'package:provider/provider.dart';

import 'grade_cam_api.dart';
import 'grade_cam_feedback.dart';
import 'grade_cam_frames.dart';
import 'grade_cam_reader.dart';
import 'grade_cam_vision_isolate_stub.dart' if (dart.library.io) 'grade_cam_vision_isolate.dart';
import 'grade_cam_session.dart';
import 'grade_cam_store_file.dart';
import 'link/gc_link_api.dart';
import 'vision/capture_gate.dart';

/// A file the person picked.
class GcPickedFile {
  const GcPickedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

class GradeCamDeps {
  GradeCamDeps({
    Future<GcAccessResult> Function()? access,
    Future<GcSessionRepo> Function()? repo,
    OmrCamera Function()? camera,
    GcFrameSource Function(OmrCamera)? frames,
    GcVision? vision,
    GcCellReader Function()? reader,
    GcFeedback Function()? feedback,
    GcSync? Function()? sync,
    GcCaptureGate Function()? gate,
    GcUser Function(BuildContext)? user,
    Future<GcPickedFile?> Function()? pickSheet,
    Future<bool> Function(String name, Uint8List bytes)? save,
    GcLinkApi? Function()? linkApi,
    this.keepAwake = true,
  })  : linkApi = linkApi ?? (access == null ? GcHttpLinkApi.new : _noLink),
        access = access ?? gcFetchAccess,
        repo = repo ?? gcDefaultRepo,
        camera = camera ?? createOmrCamera,
        frames = frames ?? GcOmrFrames.new,
        vision = vision ?? createGcWorkerVision(),
        reader = reader ?? createGcCellReader,
        feedback = feedback ?? GcSystemFeedback.new,
        sync = sync ?? GcApiSync.new,
        gate = gate ?? GcCaptureGate.new,
        user = user ?? gcCurrentUser,
        pickSheet = pickSheet ?? gcPickSheetFile,
        save = save ?? gcSaveFile;

  final Future<GcAccessResult> Function() access;
  final Future<GcSessionRepo> Function() repo;
  final OmrCamera Function() camera;
  final GcFrameSource Function(OmrCamera) frames;
  final GcVision vision;
  final GcCellReader Function() reader;
  final GcFeedback Function() feedback;
  final GcSync? Function() sync;
  final GcCaptureGate Function() gate;
  final GcUser Function(BuildContext) user;
  final Future<GcPickedFile?> Function() pickSheet;
  final Future<bool> Function(String name, Uint8List bytes) save;

  /// The phone link's calls (D-2866). The real one only when the access is the real one too: a test that fakes the
  /// access gets no network unless it hands a fake here.
  final GcLinkApi? Function() linkApi;

  static GcLinkApi? _noLink() => null;

  /// Keep the screen awake while scanning.
  final bool keepAwake;
}

/// The web keeps sessions in memory only (no files there): they are gone when the tab closes.
final MemoryGcStore _webStore = MemoryGcStore();
GcSessionRepo? _repo;

Future<GcSessionRepo> gcDefaultRepo() async => _repo ??= GcSessionRepo(kIsWeb ? _webStore : FileGcStore(keys: SecureGcKeyProvider()));

/// The signed-in account, as the audit trail names it.
GcUser gcCurrentUser(BuildContext context) {
  final u = Provider.of<MyAuthProvider>(context, listen: false).currentUser;
  return GcUser(u == null ? '' : '${u.id}', u?.name ?? '');
}

Future<GcPickedFile?> gcPickSheetFile() async {
  final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['xlsx', 'csv']);
  if (f == null) return null;
  return GcPickedFile(f.name, await f.readAsBytes());
}

/// Saves [bytes] as a file: a download on the web, the device's save flow on a phone.
Future<bool> gcSaveFile(String name, Uint8List bytes) async {
  try {
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : 'xlsx';
    await FileSaver.instance.saveFile(
      name: (dot > 0 ? name.substring(0, dot) : name).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_'),
      bytes: bytes,
      fileExtension: ext,
      mimeType: ext == 'csv' ? MimeType.csv : MimeType.microsoftExcel,
    );
    showAppNotice('gc_deps_file_saved'.tr);
    return true;
  } catch (_) {
    showAppNotice('gc_deps_could_not_save_the_file'.tr, error: true);
    return false;
  }
}

/// Whether sessions survive closing the app (a phone or desktop) or not (the web).
bool get gcSessionsAreKept => !kIsWeb;
