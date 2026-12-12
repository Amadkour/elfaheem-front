// teacher_course_screen_provider.dart
//
// Scoped provider for TeacherSessionsScreen.
// Combines course header data + sessions list in one place so the screen has
// a single ChangeNotifier to watch.  Created with MultiProvider and disposed
// automatically when the route is popped.
//
// CHANGES from original:
//   • joinLive() now passes `apiClient` into JoinArgs (required by the new
//     RoomPage._ClientRecorder for authenticated chunk uploads).
//   • _confirmEndSession() is now fire-and-forget safe (recording stop is
//     handled inside RoomPage._endSessionWithRecording before onEnd fires).
//   • No other logic changed.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/base_provider.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/features/upload/upload_queue_manager.dart';
import 'package:flutter_education_app/features/courses/student/details/session_exam_gate.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/live/room/join_args.dart';
import 'package:flutter_education_app/features/sessions/teacher/model/live_response_model.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_models.dart' show CoursePageState;
import 'package:flutter_education_app/features/live/live_config.dart' show LiveConfig;
import 'package:flutter_education_app/features/live/live_room.dart' show JoinOutcome;
import 'package:flutter_education_app/features/live/live_time_limit.dart' show parseNaiveUtc;
import 'package:flutter_education_app/features/live/live_controls_api.dart' show liveJoinRefusalText;

class TeacherCourseScreenProvider extends BaseProvider {
  TeacherCourseScreenProvider({
    required TeacherCourse initialCourse,
    ApiClient? api,
  }) : _api = api ?? ApiClient(),
        _course = initialCourse {
    // Bridge the global upload queue's notifications into this provider's
    // own notifyListeners(), so widgets that already `watch` this provider
    // (e.g. the session card's progress bar) update as a background video
    // upload progresses, without every one of them needing a second watch
    // on UploadQueueManager directly.
    UploadQueueManager.instance.addListener(notifyListeners);
  }

  final ApiClient _api;

  @override
  void dispose() {
    UploadQueueManager.instance.removeListener(notifyListeners);
    super.dispose();
  }

  // ── Course header ─────────────────────────────────────────────────────────

  TeacherCourse _course;

  TeacherCourse get course => _course;

  /// Optional intro video (عرض أولي) from `reel_url` of GET /courses/{id}.
  String? _reelUrl;

  String? get reelUrl => _reelUrl;

  /// Called by the course form right after a reel upload / removal so the
  /// hero updates immediately (refresh() re-reads it from the server anyway).
  void setReelUrl(String? url) {
    _reelUrl = (url == null || url.isEmpty) ? null : url;
    notifyListeners();
  }

  /// `closed` + `announcements_unread` of the last course payload (D-111); null until it is read.
  CoursePageState? pageState;

  Future<TeacherCourse?> refreshCourse() async {
    final result = await run(() => _api.get('/api/v1/courses/${_course.id}'));
    if (result is Map<String, dynamic>) {
      _course = TeacherCourse.fromJson(result);
      pageState = CoursePageState.fromJson(result);
      final reel = (result['reel_url'] as String?)?.trim();
      _reelUrl = (reel == null || reel.isEmpty) ? null : reel;
      notifyListeners();
      return _course;
    }
    return null;
  }

  // ── Sessions ──────────────────────────────────────────────────────────────

  List<TeacherSessionItem> _sessions = [];

  List<TeacherSessionItem> get sessions => List.unmodifiable(_sessions);

  /// all · lecture · section
  String trackFilter = 'all';
  void setTrackFilter(String v) {
    trackFilter = v;
    notifyListeners();
  }

  List<TeacherSessionItem> get visibleSessions =>
      trackFilter == 'all' ? sessions : sessions.where((s) => s.track == trackFilter).toList();
  bool get hasSections => _sessions.any((s) => s.track == 'section');

  int get sessionCount => _sessions.length;

  /// sessionId → the published exam(s) attached to that session. Parsed from
  /// the same GET /courses/{id}/sessions response, so no extra request.
  final Map<int, SessionExamGate> _examGates = {};

  Map<int, SessionExamGate> get examGates => Map.unmodifiable(_examGates);

  bool get openCourseDetails => !isLoading && sessionCount == 0;

  Future<void> fetchSessions() async {
    final result = await run(
          // the whole course in one page: without `limit` the server sends its default page (20 sessions);
          // it clamps the limit to 1..500
          () => _api.get('/api/v1/courses/${_course.id}/sessions', queryParams: {'limit': 500}),
    );
    if (result is Map && result['items'] is List) {
      if ((result['items'] as List).isNotEmpty) {
        _sessions =
        (result['items'] as List)
            .map((e) => TeacherSessionItem.fromJson(e))
            .toList()
          ..sort((a, b) {
            int compareOrder = a.order.compareTo(b.order);
            if (compareOrder == 0) {
              return a.createdAt.compareTo(b.createdAt);
            }
            return compareOrder;
          });
      } else {
        _sessions = [];
      }
      _examGates.clear();
      for (final raw
      in (result['items'] as List).whereType<Map<String, dynamic>>()) {
        final gate = SessionExamGate.fromJson(raw['exams']);
        final id = raw['id'];
        if (!gate.isEmpty && id is int) _examGates[id] = gate;
      }
      _materialLoaded.clear();
      _uploadingMaterial.clear();
      notifyListeners();
    }
  }

  /// Drag-and-drop reorder of the course's sessions (same contract as
  /// [reorderMaterials]: optimistic UI, one request, rollback on failure).
  Future<bool> reorderSessions(int oldIndex, int newIndex) async {
    final list = [..._sessions];
    if (oldIndex < 0 || oldIndex >= list.length) return false;
    if (newIndex > oldIndex) newIndex -= 1; // ReorderableListView semantics
    if (newIndex == oldIndex) return true;

    final previous = _sessions;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _sessions = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(order: i),
    ];
    notifyListeners();

    final r = await run(
          () => _api.put(
        '/api/v1/courses/${_course.id}/reorder-sessions',
        body: {'session_ids': list.map((s) => s.id).toList()},
      ),
      makLoading: false,
    );
    if (r == null) {
      _sessions = previous;
      notifyListeners();
      return false;
    }
    return true;
  }

  bool openMoreDetailsForAddSession = false;

  void onToggleOpenDetails() {
    openMoreDetailsForAddSession = !openMoreDetailsForAddSession;
    notifyListeners();
  }

  // ── Form submission (create / update session) ────────────────────────────
  // A dedicated flag instead of BaseProvider.isLoading. `isLoading` is
  // flipped by *every* run() call this provider makes — fetching sessions,
  // fetching materials, uploading a file, starting a live session, etc.
  // A widget watching the shared flag for its own submit-button spinner
  // (e.g. SessionFormSheet) would show a spinner triggered by something
  // completely unrelated happening elsewhere on the same screen while the
  // sheet is open (a background refresh, another session's material
  // upload...). This flag is set ONLY around createSession/updateSession.
  bool _submitLoading = false;

  bool get submitLoading => _submitLoading;

  Future<TeacherSessionItem?> createSession({
    required String name,
    required String type,
    String? description,
    String? scheduledAt,
    int durationMinutes = 60,
    int order = 0,
    String track = 'lecture',
    bool? recordEnabled,
  }) async {
    _submitLoading = true;
    notifyListeners();
    final result = await run(
          () => _api.post(
        '/api/v1/sessions',
        body: {
      'course_id': _course.id,
      'name': name,
      'type': type,
      'description': ?description,
      'scheduled_at': ?scheduledAt,
      'duration_minutes': durationMinutes,
      'order': order,
      'track': track,
      'record_enabled': ?recordEnabled,
      },
      ),
      makLoading: false,
    );
    _submitLoading = false;
    if (result is Map<String, dynamic>) {
      final s = TeacherSessionItem.fromJson(result);
      _sessions = [s, ..._sessions]..sort((a, b) => a.order.compareTo(b.order));
      notifyListeners();
      return s;
    }
    notifyListeners();
    return null;
  }

  Future<TeacherSessionItem?> quickSession({required int courseId}) async {
    final result = await run(
          () => _api.post('/api/v1/quick_session', body: {'course_id': _course.id}),
    );
    if (result is Map<String, dynamic>) {
      final s = TeacherSessionItem.fromJson(result);
      _sessions = [s, ..._sessions]..sort((a, b) => a.order.compareTo(b.order));
      notifyListeners();
      return s;
    }
    return null;
  }

  Future<TeacherSessionItem?> updateSession(
      int sessionId, {
        String? name,
        String? description,
        String? type,
        String? scheduledAt,
        int? durationMinutes,
        int? order,
        String? track,
        bool? recordEnabled,
      }) async {
    _submitLoading = true;
    notifyListeners();
    final result = await run(
          () => _api.put(
        '/api/v1/sessions/$sessionId',
        body: {
      'name': ?name,
      'description': ?description,
      'type': ?type,
      'scheduled_at': ?scheduledAt,
      'duration_minutes': ?durationMinutes,
      'order': ?order,
      'track': ?track,
      'record_enabled': ?recordEnabled,
      },
      ),
      makLoading: false,
    );
    _submitLoading = false;
    if (result is Map<String, dynamic>) {
      final updated = TeacherSessionItem.fromJson(result);
      _sessions = _sessions
          .map((s) => s.id == sessionId ? updated : s)
          .toList();
      notifyListeners();
      return updated;
    }
    notifyListeners();
    return null;
  }

  /// D-1110: a session's attendance switch changed on the server — mirror it here (no reload).
  void setSessionAttendanceLocal(int sessionId, bool enabled) {
    _sessions = [for (final s in _sessions) s.id == sessionId ? s.copyWith(attendanceEnabled: enabled) : s];
    notifyListeners();
  }

  Future<bool> deleteSession(int sessionId) async {
    await run(() => _api.delete('/api/v1/sessions/$sessionId'));
    if (state == ProviderState.success) {
      _sessions = _sessions.where((s) => s.id != sessionId).toList();
      _materials.remove(sessionId);
      _examGates.remove(sessionId);
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Full refresh (called by pull-to-refresh & post-edit) ──────────────────
  bool loadingAllPage = false;

  Future<void> refresh() async {
    loadingAllPage = true;
    notifyListeners();
    await Future.wait([refreshCourse(), fetchSessions()]);
    loadingAllPage = false;
    notifyListeners();
  }

  // ── Materials ─────────────────────────────────────────────────────────────
  final Map<int, List<SessionMaterialModel>> _materials = {};
  final Map<int, bool> _materialLoaded = {};
  final Map<int, bool> _uploadingMaterial = {};

  Map<int, bool> get materialLoaded => Map.unmodifiable(_materialLoaded);

  List<SessionMaterialModel> materialsFor(int sessionId) =>
      List.unmodifiable(_materials[sessionId] ?? []);

  bool isUploadingMaterial(int sessionId) =>
      (_uploadingMaterial[sessionId] ?? false) ||
          UploadQueueManager.instance.isUploadingForSession(sessionId);

  /// 0..1 progress for a background (video) upload on this session, or null
  /// when nothing is uploading via the background queue — the session
  /// card uses this to switch its progress bar from indeterminate (the old
  /// bytes-based image/PDF flow below) to determinate.
  double? uploadProgressForSession(int sessionId) =>
      UploadQueueManager.instance.progressForSession(sessionId);

  /// Loads [session]'s materials again even when the cache looks complete (a Studio draft was published, D-315).
  Future<void> reloadMaterials(TeacherSessionItem session) {
    _materialLoaded[session.id] = false;
    return fetchMaterials(session);
  }

  Future<void> fetchMaterials(TeacherSessionItem session) async {
    if ((_materialLoaded[session.id] ?? false) &&
        (_materials[session.id]?.length ?? 0) == session.totalMaterial) {
      return;
    }
    final r = await run(
          () => _api.get('/api/v1/sessions/${session.id}/materials'),
    );
    if (r is List) {
      _materials[session.id] =
      r
          .map(
            (e) => SessionMaterialModel.fromJson(e as Map<String, dynamic>),
      )
          .toList()
        ..sort(_byOrder);
      _materialLoaded[session.id] = true;
      notifyListeners();
    }
  }

  /// Uploads STRAIGHT to MinIO (presign → PUT → confirm) instead of routing
  /// the file through this API server — works for every material type
  /// (video / pdf / image / document / anything else), not just video.
  /// Previously this called `_api.postMultipart(.../from-upload, ...)`
  /// directly, but that endpoint only ever accepted a JSON body
  /// ({object_key, name, description, order}); posting multipart form data to
  /// it made FastAPI reject the request with 422 before any of our code ran —
  /// which is why every non-video file (pptx, txt, py, pdf, ...) failed.
  Future<SessionMaterialModel?> uploadFileMaterial({
    required int sessionId,
    required String fileName,
    required String name,
    String? description,
    int order = 0,
    int? durationSeconds,
    required Uint8List fileBytes,
  }) async {
    _uploadingMaterial[sessionId] = true;
    notifyListeners();
    try {
      // 1) Ask the API for a short-lived signed MinIO PUT url for this file.
      final presign = await _api.post(
        '/api/v1/sessions/$sessionId/materials/presign',
        queryParams: {'filename': fileName},
      );
      if (presign is! Map<String, dynamic>) return null;
      final uploadUrl = presign['upload_url'] as String;
      final objectKey = presign['object_key'] as String;
      final contentType =
          presign['content_type'] as String? ?? 'application/octet-stream';

      // 2) PUT the bytes DIRECTLY to MinIO. A bare Dio() on purpose: the
      //    presigned URL's own signature is the only credential MinIO
      //    checks, this isn't our API host, and reusing `_api.dio` would
      //    also run its 401-refresh / device-header interceptors against a
      //    request they were never meant to see.
      try {
        final put = await Dio().put(
          uploadUrl,
          data: fileBytes,
          options: Options(
            contentType: contentType,
            headers: {'Content-Length': fileBytes.length},
          ),
        );
        if (put.statusCode == null || put.statusCode! >= 300) {
          throw ApiException(
            statusCode: put.statusCode ?? 0,
            message: AppConfig.lang == 'ar' ? 'تعذّر رفع الملف، حاول مرة أخرى' : 'The file could not be uploaded, try again',
          );
        }
      } on DioException catch (e) {
        throw ApiException(
          statusCode: e.response?.statusCode ?? 0,
          message: AppConfig.lang == 'ar' ? 'تعذّر رفع الملف، حاول مرة أخرى' : 'The file could not be uploaded, try again',
        );
      }

      // 3) Confirm with the API: it re-verifies the file server-side (real
      //    size / real type straight from MinIO, never trusting what the
      //    client claims) and creates the SessionMaterial row.
      final result = await _api.post(
        '/api/v1/sessions/$sessionId/materials/from-upload',
        body: {
          'object_key': objectKey,
          'duration_seconds': ?durationSeconds,
          'name': name,
          if (description != null && description.isNotEmpty)
            'description': description,
          'order': order,
        },
      );
      if (result is Map<String, dynamic>) {
        final mat = SessionMaterialModel.fromJson(result);
        _materials[sessionId] = [...(_materials[sessionId] ?? []), mat]
          ..sort((a, b) => a.order.compareTo(b.order));
        _bumpMaterialCount(sessionId, 1);
        notifyListeners();
        return mat;
      }
    } finally {
      _uploadingMaterial[sessionId] = false;
      notifyListeners();
    }
    return null;
  }

  /// ANY material file (video / pdf / image / document): streams the file
  /// straight from disk (never loads the whole thing into memory) through
  /// the app-wide [UploadQueueManager], so the sheet that started it can
  /// close immediately and progress shows in [UploadProgressFooter] on any
  /// screen — not just this one.
  Future<SessionMaterialModel?> uploadFileMaterialInBackground({
    required int sessionId,
    required String filePath,
    required String fileName,
    final Uint8List? bytes,
    required String name,
    String? description,
    int order = 0,
    int? durationSeconds,
  }) async {
    final json = await UploadQueueManager.instance.enqueueFileUpload(
      dio: _api.dio,
      sessionId: sessionId,
      path: filePath,
      bytes: bytes, // null → streamed from disk by the queue
      fileName: fileName,
      endpoint: '/api/v1/sessions/$sessionId/materials/from-upload',
      contentType: _guessContentType(fileName),
      fields: {
        'name': name,
        if (description != null && description.isNotEmpty)
          'description': description,
        'order': order.toString(),
        if (durationSeconds != null) 'duration_seconds': durationSeconds.toString(),
      },
    );
    if (json == null) return null;

    final mat = SessionMaterialModel.fromJson(json);
    _materials[sessionId] = [...(_materials[sessionId] ?? []), mat]
      ..sort((a, b) => a.order.compareTo(b.order));
    _bumpMaterialCount(sessionId, 1);
    notifyListeners();
    return mat;
  }

  /// Only a FALLBACK: the presign response's `content_type` (derived
  /// server-side from the extension) always wins inside the queue manager.
  MediaType? _guessContentType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'mp4' || 'm4v' => MediaType('video', 'mp4'),
      'mov' => MediaType('video', 'quicktime'),
      'mkv' => MediaType('video', 'x-matroska'),
      'webm' => MediaType('video', 'webm'),
      'avi' => MediaType('video', 'x-msvideo'),
      'pdf' => MediaType('application', 'pdf'),
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'png' => MediaType('image', 'png'),
      _ => null, // queue falls back to application/octet-stream
    };
  }

  Future<SessionMaterialModel?> addLinkMaterial({
    required int sessionId,
    required String name,
    required String url,
    String? description,
    int order = 0,
  }) async {
    final r = await run(
          () => _api.post(
        '/api/v1/sessions/$sessionId/materials/link',
        body: {
      'session_id': sessionId,
      'name': name,
      'url': url,
      'type': 'link',
      'description': ?description,
      'order': order,
      },
      ),
    );
    if (r is Map<String, dynamic>) {
      final mat = SessionMaterialModel.fromJson(r);
      _materials[sessionId] = [...(_materials[sessionId] ?? []), mat]
        ..sort((a, b) => a.order.compareTo(b.order));
      _bumpMaterialCount(sessionId, 1);
      notifyListeners();
      return mat;
    }
    return null;
  }

  /// Keeps SessionItem.totalMaterial in step with add / delete. Without this
  /// the card's "N materials" chip (hidden while totalMaterial == 0) and the
  /// fetchMaterials() cache check stay stale until the next full refresh.
  /// Caller must notifyListeners().
  void _bumpMaterialCount(int sessionId, int delta) {
    _sessions = _sessions
        .map(
          (s) => s.id == sessionId
          ? s.copyWith(
        totalMaterial: (s.totalMaterial + delta).clamp(0, 1 << 30),
      )
          : s,
    )
        .toList();
  }

  /// order first, then id (stable & matches the backend ORDER BY).
  static int _byOrder(SessionMaterialModel a, SessionMaterialModel b) {
    final c = a.order.compareTo(b.order);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  /// Drag-and-drop reorder. Updates the UI immediately, then persists the
  /// whole new sequence with ONE request; rolls back + refetches on failure.
  Future<bool> reorderMaterials(
      int sessionId,
      int oldIndex,
      int newIndex,
      ) async {
    final list = [...(_materials[sessionId] ?? const <SessionMaterialModel>[])];
    if (oldIndex < 0 || oldIndex >= list.length) return false;
    if (newIndex > oldIndex) newIndex -= 1; // ReorderableListView semantics
    if (newIndex == oldIndex) return true;

    final previous = _materials[sessionId] ?? const <SessionMaterialModel>[];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _materials[sessionId] = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(order: i),
    ];
    notifyListeners();

    final r = await run(
          () => _api.put(
        '/api/v1/sessions/$sessionId/reorder-materials',
        body: {'material_ids': list.map((m) => m.id).toList()},
      ),
      makLoading: false,
    );
    if (r == null) {
      _materials[sessionId] = [...previous];
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<bool> updateMaterial(
      int sessionId,
      int materialId, {
        String? name,
        String? description,
        String? url,
        int? order,
      }) async {
    final r = await run(
          () => _api.put(
        '/api/v1/sessions/$sessionId/materials/$materialId',
        body: {
      'name': ?name,
      'description': ?description,
      'url': ?url,
      'order': ?order,
      },
      ),
    );
    if (r is Map<String, dynamic>) {
      // Merge into the existing model: the PUT response carries no
      // completion / rating / requires_play data, so replacing the whole
      // object would wipe them.
      _materials[sessionId] = (_materials[sessionId] ?? [])
          .map(
            (m) => m.id == materialId
            ? m.copyWith(
          name: r['name'] as String? ?? name,
          description: r['description'] as String? ?? description,
          order: (r['order'] as num?)?.toInt() ?? order,
        )
            : m,
      )
          .toList()
        ..sort(_byOrder);
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Attach a WebVTT captions file to a video / recording material
  /// (`POST …/materials/{id}/captions`, replaces the previous one).
  Future<bool> uploadCaptions(
      int sessionId,
      int materialId, {
        required String fileName,
        String? filePath,
        Uint8List? fileBytes,
      }) async {
    final r = await run(
          () => _api.postMultipart(
        '/api/v1/sessions/$sessionId/materials/$materialId/captions',
        fields: const {},
        fileField: 'file',
        fileName: fileName,
        filePath: filePath,
        fileBytes: fileBytes,
      ),
      makLoading: false,
    );
    if (r is Map<String, dynamic>) {
      final url = r['captions_url'] as String?;
      _materials[sessionId] = (_materials[sessionId] ?? [])
          .map((m) => m.id == materialId ? m.copyWith(captionsUrl: url) : m)
          .toList();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// The video image changed (D-1960, `video_thumbnail.dart`): keep the list's copy in step.
  void applyThumbnail(int sessionId, SessionMaterialModel m) {
    _materials[sessionId] = (_materials[sessionId] ?? [])
        .map((x) => x.id == m.id
            ? x.copyWith(thumbnailUrl: m.thumbnailUrl, thumbnailCustom: m.thumbnailCustom, clearThumbnail: m.thumbnailUrl == null)
            : x)
        .toList();
    notifyListeners();
  }

  /// `DELETE …/materials/{id}/captions` (idempotent on the server).
  Future<bool> removeCaptions(int sessionId, int materialId) async {
    await run(
          () => _api.delete(
          '/api/v1/sessions/$sessionId/materials/$materialId/captions'),
      makLoading: false,
    );
    if (state == ProviderState.success) {
      _materials[sessionId] = (_materials[sessionId] ?? [])
          .map((m) => m.id == materialId ? m.copyWith(clearCaptions: true) : m)
          .toList();
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> deleteMaterial(int sessionId, int materialId) async {
    await run(
          () => _api.delete('/api/v1/sessions/$sessionId/materials/$materialId'),
    );
    if (state == ProviderState.success) {
      _materials[sessionId] = (_materials[sessionId] ?? [])
          .where((m) => m.id != materialId)
          .toList();
      _bumpMaterialCount(sessionId, -1);
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Live ──────────────────────────────────────────────────────────────────
  int joinSessionId = -1;
  int startSessionId = -1;

  /// The session's own recording switch (`record_enabled`), false when unknown (D-1503).
  bool recordEnabledFor(int sessionId) {
    for (final s in _sessions) {
      if (s.id == sessionId) return s.recordEnabled;
    }
    return false;
  }

  Future<LiveResponseModel?> startLive(
      int sessionId, {
        bool? enableRecording,
        int durationHours = 24,
      }) async {
    startSessionId = sessionId;
    notifyListeners();
    // The session's switch decides; the server refuses to record a session
    // whose switch is off anyway, and answers `recording_enabled` either way.
    final record = enableRecording ?? recordEnabledFor(sessionId);
    final result = await run(
          () => _api.post(
        '/api/v1/live-sessions/start',
        queryParams: {
          'session_id': sessionId,
          'enable_recording': record,
          'duration_hours': durationHours,
        },
      ),
      makLoading: false,
    );
    startSessionId = -1;
    if (result is Map<String, dynamic>) {
      final live = LiveResponseModel(
        sessionId: sessionId,
        url: result['ws_url'] as String? ?? '',
        token: result['token'] as String? ?? '',
        recordingEnabled: result['recording_enabled'] as bool? ?? record,
        liveStartedAt: parseNaiveUtc(result['live_started_at']), // the session's start (spec Part 3 §16)
        liveConfig: LiveConfig.fromPayload(result), // D-090
      );
      _updateSessionLiveState(sessionId, isLive: true, roomUrl: live.url);
      return live;
    }
    return null;
  }

  Future<bool> endLive(int sessionId, {bool saveRecording = true}) async {
    startSessionId = sessionId;
    notifyListeners();
    final result = await run(
          () => _api.post(
        '/api/v1/live-sessions/$sessionId/end',
        queryParams: {'save_recording': saveRecording},
      ),
      makLoading: false,
    );
    if (result != null) {
      _updateSessionLiveState(
        sessionId,
        isLive: false,
        roomUrl: null,
        recordingStatus: saveRecording ? 'pending' : null,
      );
      startSessionId = -1;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Navigate to PreJoinPage with the correct JoinArgs.
  ///
  /// The key change vs the original: [apiClient] is now forwarded into
  /// [JoinArgs] so that [RoomPage._ClientRecorder] can authenticate its
  /// chunk-upload POSTs with the teacher's Bearer token.
  Future<void> joinLive(
      BuildContext context,
      int sessionId,
      int courseId,
      int maxParticipants,
      bool liveNow,
      ) async {
    final MyAuthProvider provider = context.read<MyAuthProvider>();
    final s = _sessions.where((x) => x.id == sessionId).firstOrNull;
    final starts = s?.scheduledAt;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => deferredPreJoin(
          args: JoinArgs(
            sessionName: s?.name,
            startsAt: starts,
            endsAt: starts == null || s!.durationMinutes <= 0 ? null : starts.add(Duration(minutes: s.durationMinutes)),
            classLine: switch ((AppConfig.lang == 'ar' ? course.titleAr : course.titleEn) ?? course.titleAr ?? '') {
              final String name when name.isNotEmpty && course.id == courseId => name,
              _ => null,
            },
            isTeacher: provider.isTeacher,
            userId: provider.currentUser?.id ?? -1,
            userName: provider.currentUser?.name ?? '--',
            sessionId: sessionId,
            courseId: courseId,
            maxStudents: maxParticipants,
            // ── Pass the authenticated ApiClient ───────────────────────────
            // _ClientRecorder in RoomPage needs baseUrl + authToken to POST
            // chunks to /api/v1/live-sessions/{id}/recording-chunk.
            apiClient: _api,
            onEnd: () =>
                _confirmEndSession(provider.currentUser, sessionId, context),
            // Teachers start the room; students fetch a personal join token.
            onStart: provider.isTeacher && !liveNow
                ? () => _onStartLive(provider.currentUser, sessionId, context)
                : () => _onJoinLiveAsStudent(sessionId, context),
            // Students: automatically mark live session complete when they leave
            onComplete: provider.isTeacher
                ? null
                : () => markSessionComplete(sessionId),
          ),
        ),
      ),
    );
  }

  Future<void> markMaterialComplete(int sessionId, int materialId) async {
    if (ViewAsState.active) return; // view-as is read-only
    // Fire-and-forget background signal (called when a student opens a
    // material) — must not flip the shared isLoading, or an unrelated
    // spinner elsewhere on screen could appear because of it.
    await run(
          () => _api.post(
        '/api/v1/sessions/$sessionId/materials/$materialId/complete',
      ),
      makLoading: false,
    );
  }

  Future<void> markSessionComplete(int sessionId) async {
    if (ViewAsState.active) return;
    await run(
          () => _api.post('/api/v1/sessions/$sessionId/complete'),
      makLoading: false,
    );
  }

  Future<String?> fetchRecordingUrl(int sessionId) async {
    final result = await run(
          () => _api.get('/api/v1/live-sessions/$sessionId/recording'),
    );
    if (result is Map<String, dynamic>) {
      final url = result['recording_url'] as String?;
      if (url != null) {
        _sessions = _sessions
            .map(
              (s) => s.id == sessionId
              ? s.copyWith(recordingUrl: url, recordingStatus: 'uploaded')
              : s,
        )
            .toList();
        notifyListeners();
      }
      return url;
    }
    return null;
  }

  void _updateSessionLiveState(
      int sessionId, {
        required bool isLive,
        String? roomUrl,
        String? recordingStatus,
      }) {
    _sessions = _sessions
        .map(
          (s) => s.id == sessionId
          ? s.copyWith(
        isLiveActive: isLive,
        roomUrl: roomUrl,
        recordingStatus: recordingStatus,
      )
          : s,
    )
        .toList();
    notifyListeners();
  }

  /// Called when the teacher taps End Session in the room.
  ///
  /// NOTE: recording is stopped inside RoomPage._endSessionWithRecording
  /// BEFORE onEnd() is called, so by the time we reach here all chunks have
  /// already been uploaded.  This method simply calls endLive() on the server.
  Future<void> _confirmEndSession(
      dynamic user,
      int sessionId,
      BuildContext context,
      ) async {
    await endLive(sessionId);
  }

  Future<LiveResponseModel?> _onStartLive(
      dynamic user,
      int sessionId,
      BuildContext context,
      ) async {
    return await startLive(sessionId);
  }

  /// Student join: GET /api/v1/live-sessions/{sessionId}/join.
  /// A 202 `{status: waiting, request_id, poll_after}` (the teacher asks for approval, live-rooms-spec §4)
  /// comes back as a [JoinOutcome]: PreJoinPage then shows "Waiting for the host…" and polls.
  Future<dynamic> _onJoinLiveAsStudent(
      int sessionId,
      BuildContext context,
      ) async {
    // A join the host's controls refused (423 room_locked, 403 participant_removed) is thrown to the pre-join page,
    // which says why (liveJoinRefusalText); run() would turn it into a bare null.
    Object? refused;
    final result = await run(() async {
      try {
        return await _api.get('/api/v1/live-sessions/$sessionId/join');
      } on ApiException catch (e) {
        if (liveJoinRefusalText(e) == null) rethrow;
        refused = e;
        return null;
      }
    });
    if (refused case final e?) throw e;
    if (result is Map<String, dynamic>) {
      final outcome = JoinOutcome.parse(result);
      if (!outcome.isAdmitted) return outcome;
      return LiveResponseModel(
        sessionId: sessionId,
        url: result['ws_url'] as String? ?? '',
        token: result['token'] as String? ?? '',
        recordingEnabled: result['recording_enabled'] == true, // D-1503
        liveStartedAt: outcome.liveStartedAt,
        liveConfig: outcome.liveConfig, // D-090
      );
    }
    return null;
  }
}