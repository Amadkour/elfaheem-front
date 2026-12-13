// lib/features/records/course_merge_api.dart — a course's videos merged in the Studio, and where the result is saved.
// Pure: models, parsing, the pick's rules, code → text, the API and the Studio source. Plain-values widgets:
// course_merge_parts.dart; the pages and the save sheet: course_merge_page.dart.
//
//   GET    /api/v1/courses/{cid}/studio/videos    → CourseMergeVideos {items, sessions, min, max, enabled}
//   POST   /api/v1/courses/{cid}/studio/merge     {ids (the picked order), title?} → the merge draft (a job:
//                                                 job_updated{kind: material_edit}); done → op_params.segments
//   POST   /api/v1/studio/drafts/{did}/frames · GET|PUT …/workdoc · POST …/render   the Studio ON the merged draft
//   POST   /api/v1/studio/drafts/{did}/publish    {mode: new, title, session_id} → saved in the course
//   POST   /api/v1/studio/drafts/{did}/drive      {provider} → drive {status: uploading|done|failed, url, error};
//                                                 job_updated{kind: material_drive, id: did}
//   The rest of a draft's life (get, retry, cancel, play, download) is material_studio_api.dart.
//
// The source videos are only read: a merge makes a DRAFT, and "Save in the course" adds a NEW material. A failed drive
// save changes nothing else (the draft stays, so the course and the device still work). Kill switch `materials.merge`
// (with `materials.studio`). Strings: `vmerge_*` (_sidecar_strings_merge.json). Tests: test/ui/course_merge_test.dart.
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, asMapList, asInt;
import 'package:flutter_education_app/features/live/meeting_recording.dart';
import 'package:flutter_education_app/features/records/material_studio_api.dart';
import 'package:flutter_education_app/features/records/records_api.dart';
import 'package:flutter_education_app/features/records/records_share_api.dart' show RecordFrames, recordFramesCount;
import 'package:flutter_education_app/features/records/records_studio_parts.dart' show StudioTool;
import 'package:flutter_education_app/features/records/studio_source.dart';

/// The kill switch of "Merge videos" on the teacher's course page.
const kMaterialsMergeFeatureKey = 'materials.merge';

/// The entry shows (the server checks who may edit the course).
bool get courseMergeOn =>
    !AppConfig.disableList.contains(kMaterialsMergeFeatureKey) && !AppConfig.disableList.contains(kMaterialsStudioFeatureKey);

/// A `vmerge_*` string with its `{name}` places filled.
String vmergeText(String key, [Map<String, Object> args = const {}]) {
  var s = key.tr;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

/// One video material of the course, as the pick shows it.
class MergeVideo {
  const MergeVideo({required this.id, required this.title, this.sessionId = 0, this.sessionName = '', this.duration = 0, this.size = 0, this.audio = false});
  final int id;
  final String title;
  final int sessionId;
  final String sessionName;
  final double duration;
  final int size;
  final bool audio;

  static MergeVideo? fromJson(Map<String, dynamic> j) {
    final id = asInt(j['id']);
    if (id <= 0 || j['can_edit'] == false) return null;
    return MergeVideo(
      id: id,
      title: '${j['title'] ?? ''}',
      sessionId: asInt(j['session_id']),
      sessionName: '${j['session_name'] ?? ''}',
      duration: _d(j['duration_seconds']),
      size: asInt(j['size']),
      audio: j['media'] == 'audio',
    );
  }
}

/// A session of the course the result can be saved into.
class MergeSession {
  const MergeSession({required this.id, required this.name});
  final int id;
  final String name;
}

class CourseMergeVideos {
  const CourseMergeVideos({this.items = const [], this.sessions = const [], this.min = 2, this.max = 20, this.enabled = true});
  final List<MergeVideo> items;
  final List<MergeSession> sessions;
  final int min;
  final int max;

  /// False: the server has the feature switched off.
  final bool enabled;

  static CourseMergeVideos fromJson(Map<String, dynamic> j) => CourseMergeVideos(
        items: [for (final x in asMapList(j['items'])) ?MergeVideo.fromJson(x)],
        sessions: [
          for (final s in asMapList(j['sessions']))
            if (asInt(s['id']) > 0) MergeSession(id: asInt(s['id']), name: '${s['name'] ?? ''}'),
        ],
        min: asInt(j['min'], 2),
        max: asInt(j['max'], 20),
        enabled: j['enabled'] != false,
      );
}

/// The picked videos, in the order they were picked (that is the order they are merged in). Immutable.
class MergePick {
  const MergePick([this.ids = const []]);
  final List<int> ids;

  int get count => ids.length;

  /// 1-based place of [id] in the merge, 0 when it is not picked.
  int orderOf(int id) => ids.indexOf(id) + 1;

  bool canAdd(int max) => ids.length < max;
  bool ready(int min) => ids.length >= min;

  /// Picks [id] (at the end) or drops it; a pick past [max] changes nothing.
  MergePick toggle(int id, {required int max}) {
    if (ids.contains(id)) return MergePick([for (final x in ids) if (x != id) x]);
    return canAdd(max) ? MergePick([...ids, id]) : this;
  }

  /// "Merge this class's videos": [sessionId]'s videos in the class's order (as [videos] lists them), at most [max].
  static MergePick ofSession(Iterable<MergeVideo> videos, int sessionId, {int max = 20}) =>
      MergePick([for (final v in videos) if (v.sessionId == sessionId) v.id].take(max).toList());

  /// Only what is still in [videos] (the list was loaded again).
  MergePick keep(Iterable<MergeVideo> videos) {
    final have = {for (final v in videos) v.id};
    return MergePick([for (final x in ids) if (have.contains(x)) x]);
  }

  double totalSeconds(Iterable<MergeVideo> videos) {
    final by = {for (final v in videos) v.id: v.duration};
    return ids.fold(0.0, (a, id) => a + (by[id] ?? 0));
  }
}

/// The draft's copy in the person's drive.
class MergeDrive {
  const MergeDrive({required this.status, this.provider, this.url, this.error, this.code});

  /// uploading · done · failed
  final String status;
  final CloudProvider? provider;
  final String? url;
  final String? error;
  final String? code;

  bool get uploading => status == 'uploading';
  bool get done => status == 'done';
  bool get failed => status == 'failed';

  static MergeDrive? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    String? s(String k) {
      final x = '${j[k] ?? ''}'.trim();
      return x.isEmpty ? null : x;
    }

    final st = s('status');
    if (st == null) return null;
    return MergeDrive(status: st, provider: CloudProvider.fromWire(j['provider']), url: s('url'), error: s('error'), code: s('code'));
  }
}

/// A draft with what the merge adds to it: where each merged video starts, its drive copy.
class MergeDraft {
  const MergeDraft({required this.draft, this.segments = const [], this.drive, this.baseDraftId});
  final MaterialDraft draft;

  /// The merged videos' lengths, in order (a merge draft that is done).
  final List<double> segments;
  final MergeDrive? drive;

  /// The merged draft a Studio export was rendered from.
  final int? baseDraftId;

  int get id => draft.id;
  RecordItem get item => draft.item;

  /// Source seconds where one merged video ends and the next starts (the Studio's first cuts).
  List<double> get cuts {
    final out = <double>[];
    var at = 0.0;
    for (var i = 0; i + 1 < segments.length; i++) {
      at += segments[i];
      out.add(at);
    }
    return out;
  }

  static MergeDraft? fromJson(Map<String, dynamic> j) {
    final d = MaterialDraft.fromJson(j);
    if (d == null) return null;
    final base = asInt(j['base_draft_id']);
    return MergeDraft(
      draft: d,
      segments: [for (final s in asMapList(asMap(j['op_params'])['segments'])) _d(s['duration'])],
      drive: MergeDrive.fromJson(j['drive']),
      baseDraftId: base > 0 ? base : null,
    );
  }

  static MergeDraft? first(dynamic json) {
    final list = json is List ? asMapList(json) : asMapList(asMap(json)['items']);
    return list.isEmpty ? null : fromJson(list.first);
  }
}

/// A refusal of the merge calls in the person's language (the Studio's own codes fall through).
String courseMergeErrorText(Object e) {
  final ex = ApiException.from(e);
  return switch (ex.code) {
    'merge_other_course' => 'vmerge_err_other_course'.tr,
    'session_other_course' => 'vmerge_err_session_other_course'.tr,
    'bad_merge' => 'vmerge_err_bad_merge'.tr,
    'material_not_found' => 'vmerge_err_video_gone'.tr,
    'material_not_video' => 'vmerge_err_not_video'.tr,
    'feature_disabled' => 'vmerge_err_off'.tr,
    'cloud_not_connected' => 'vmerge_err_drive_not_linked'.tr,
    'cloud_provider_unconfigured' || 'cloud_provider_unavailable' => 'vmerge_err_drive_unavailable'.tr,
    'records_busy' => 'vmerge_err_busy'.tr,
    _ => ex.statusCode == 403 && ex.code == null ? 'vmerge_err_not_allowed'.tr : materialStudioErrorText(e),
  };
}

abstract class CourseMergeApi {
  Future<CourseMergeVideos> videos(int courseId);
  Future<MergeDraft?> start(int courseId, List<int> ids, {String? title});
  Future<MergeDraft?> draft(int draftId);
  Future<RecordFrames> frames(int draftId, {int n = recordFramesCount});
  Future<Map<String, dynamic>?> loadProject(int draftId);
  Future<void> saveProject(int draftId, Map<String, dynamic>? doc, {int? base});
  Future<List<MaterialDraft>> render(int draftId, Map<String, dynamic> params);

  /// A NEW material named [title] at the end of [sessionId]. (the draft, the new material's id)
  Future<(MergeDraft?, int)> saveToCourse(int draftId, {required String title, required int sessionId});
  Future<MergeDraft?> saveToDrive(int draftId, {CloudProvider provider = CloudProvider.googleDrive});

  /// The person's Google Drive as the server sees it (null: the server does not know the provider).
  Future<CloudAccount?> drive();
}

class RemoteCourseMergeApi implements CourseMergeApi {
  RemoteCourseMergeApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  static const _d = '/api/v1/studio/drafts';
  String _c(int courseId) => '/api/v1/courses/$courseId/studio';

  @override
  Future<CourseMergeVideos> videos(int courseId) async => CourseMergeVideos.fromJson(asMap(await _api.get('${_c(courseId)}/videos')));

  @override
  Future<MergeDraft?> start(int courseId, List<int> ids, {String? title}) async => MergeDraft.first(await _api.post('${_c(courseId)}/merge', body: {
        'ids': ids,
        if ((title ?? '').trim().isNotEmpty) 'title': title!.trim(),
      }));

  @override
  Future<MergeDraft?> draft(int draftId) async => MergeDraft.fromJson(asMap(await _api.get('$_d/$draftId')));

  @override
  Future<RecordFrames> frames(int draftId, {int n = recordFramesCount}) async =>
      RecordFrames.fromJson(asMap(await _api.post('$_d/$draftId/frames', body: {'n': n})), base: _api.baseUrl);

  @override
  Future<Map<String, dynamic>?> loadProject(int draftId) async {
    final d = asMap(await _api.get('$_d/$draftId/workdoc'))['doc'];
    return d is Map ? asMap(d) : null;
  }

  @override
  Future<void> saveProject(int draftId, Map<String, dynamic>? doc, {int? base}) async =>
      _api.put('$_d/$draftId/workdoc', body: {'doc': doc, 'base': ?base});

  @override
  Future<List<MaterialDraft>> render(int draftId, Map<String, dynamic> params) async =>
      materialDraftsFrom(await _api.post('$_d/$draftId/render', body: params..remove('delete_source')));

  @override
  Future<(MergeDraft?, int)> saveToCourse(int draftId, {required String title, required int sessionId}) async {
    final j = asMap(await _api.post('$_d/$draftId/publish', body: {'mode': 'new', 'title': title.trim(), 'session_id': sessionId}));
    return (MergeDraft.fromJson(asMap(j['draft'])), asInt(j['material_id']));
  }

  @override
  Future<MergeDraft?> saveToDrive(int draftId, {CloudProvider provider = CloudProvider.googleDrive}) async =>
      MergeDraft.fromJson(asMap(await _api.post('$_d/$draftId/drive', body: {'provider': provider.wire})));

  @override
  Future<CloudAccount?> drive() async {
    final list = await RemoteMeetingRecordingApi(_api).cloud();
    for (final a in list) {
      if (a.provider == CloudProvider.googleDrive) return a;
    }
    return null;
  }
}

/// The Studio's source for a MERGED draft: the timeline, the preview and the filmstrip are the merged file's; an
/// export renders a new draft from it ([latest] keeps the latest of each, for the job card's "Save…").
class MergeStudioSource with StudioAssetCalls implements StudioSource {
  MergeStudioSource({required this.baseDraftId, CourseMergeApi? api, MaterialStudioApi? drafts})
      : api = api ?? RemoteCourseMergeApi(),
        draftApi = drafts ?? RemoteMaterialStudioApi();

  final int baseDraftId;
  final CourseMergeApi api;

  /// A draft's own calls (get, retry, cancel, play, download).
  final MaterialStudioApi draftApi;
  final latest = <int, MaterialDraft>{};

  List<RecordItem> _keep(Iterable<MaterialDraft> ds) => [
        for (final d in ds) (latest[d.id] = d).item,
      ];

  RecordItem? _one(MaterialDraft? d) => d == null ? null : _keep([d]).first;

  @override
  ApiClient get assetClient => draftApi.client;

  /// No Merge (it is one already) and no Cover.
  @override
  List<StudioTool> get tools => const [StudioTool.edit, StudioTool.text, StudioTool.image, StudioTool.history, StudioTool.quality, StudioTool.split];
  @override
  bool get drafts => true;
  @override
  String get jobEventKind => 'material_edit';
  @override
  String get framesEventKind => 'material_draft_frames';

  @override
  Future<RecordPlay> play(int sourceId) => draftApi.playDraft(sourceId);
  @override
  Future<RecordFrames> frames(int sourceId) => api.frames(sourceId);
  @override
  Future<List<RecordItem>> edit(int sourceId, RecordEdit edit) async => const [];
  @override
  Future<List<RecordItem>> merge(List<int> sourceIds, {String? title, bool deleteSources = false}) async => const [];
  @override
  Future<RecordItem?> get(int jobId) async => _one(await draftApi.draft(jobId));
  @override
  Future<RecordItem?> retry(int jobId) async => _one(await draftApi.retry(jobId));
  @override
  Future<RecordItem?> setCover(int sourceId, Uint8List bytes, {String fileName = 'cover.jpg'}) async => null;
  @override
  Future<RecordItem?> clearCover(int sourceId) async => null;
  @override
  Future<List<RecordItem>> render(int sourceId, Map<String, dynamic> params) async => _keep(await api.render(sourceId, params));
  @override
  Future<Map<String, dynamic>?> loadProject(int sourceId) => api.loadProject(sourceId);
  @override
  Future<void> saveProject(int sourceId, Map<String, dynamic>? doc, {int? base}) => api.saveProject(sourceId, doc, base: base);
  @override
  Future<Map<String, dynamic>?> jobProject(int jobId) => draftApi.draftProject(jobId);
  @override
  Future<RecordItem?> cancel(int jobId) async => _one(await draftApi.cancel(jobId));
  @override
  Future<StudioDownload> download(int sourceId) => draftApi.downloadDraft(sourceId);
  @override
  Future<StudioDownload> downloadJob(int jobId) => draftApi.downloadDraft(jobId);
}
