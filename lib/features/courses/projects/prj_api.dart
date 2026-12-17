// lib/features/courses/projects/prj_api.dart — the course projects' API (D-2760 …): one interface, the real client over
// `ApiClient` and an in-memory fake the widget tests use. Every route is under `/api/v1/courses/{cid}/projects`
// (contract: D:/platform/PROJECTS_CONTRACT.md). Errors are `ApiException` with the server's `code`; their sentences are
// `prjErrorText` (prj_texts.dart).
//
//   GET    …/projects                          → PrjList (student cards or staff rows, by role)
//   GET    …/projects/{pid}                    → PrjProject (staff); ?as=student[&locked=1] → PrjMe
//   POST   …/projects                          → PrjProject (draft); PUT …/{pid} (whole object + version)
//   POST   …/{pid}/publish|close|reopen|archive → PrjProject;   DELETE …/{pid}
//   POST   …/{pid}/attachments (multipart) / DELETE …/attachments/{aid} → PrjProject;  GET …/attachments/{aid}/link
//   POST   …/{pid}/unlock {student_id}
//   GET|POST …/{pid}/teams, PUT|DELETE …/teams/{tid}, POST …/teams/random|lock
//   GET    …/{pid}/grading, GET …/teams/{tid}/review, PUT …/teams/{tid}/grade, POST …/teams/{tid}/return,
//          POST …/{pid}/grades/publish
//   GET    …/{pid}/me, POST …/me/team|team/join|team/leave, POST …/me/submit
//   workspace (B2, the caller's OWN team): GET|PUT|DELETE …/me/files[?path=], POST …/me/files/rename,
//          GET …/me/files/link, POST …/me/uploads (multipart) | uploads/presign → PUT the bytes → uploads/confirm,
//          GET|POST …/me/versions, GET …/me/versions/{vid}[?path=], POST …/me/versions/{vid}/restore
//   run (B3): POST …/{pid}/me/run (student) · POST …/{pid}/teams/{tid}/run (staff); 503 `runner_unavailable` until the
//          server's runner is installed (PrjRunner maps it to «غير متاح الآن»)
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap;

import 'prj_models.dart';

abstract class PrjApi {
  // ── both roles
  Future<PrjList> list(int courseId);

  // ── staff: projects
  Future<PrjProject> get(int courseId, int projectId);

  /// The project as a student would see it (no team, no submissions); [locked] = the locked card.
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false});
  Future<PrjProject> create(int courseId, PrjDraft draft);

  /// A PUT replaces the WHOLE object: [draft] carries every field; [version] is the one last read (409 `stale_version`).
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version});

  /// [action]: `publish` | `close` | `reopen` | `archive`.
  Future<PrjProject> transition(int courseId, int projectId, String action);
  Future<void> delete(int courseId, int projectId);
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes});
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId);
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId);
  Future<void> unlock(int courseId, int projectId, int studentId);

  // ── staff: teams
  Future<PrjTeamsBody> teams(int courseId, int projectId);
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds});

  /// The PUT replaces the team: send every field. A warning code (`membership_after_submission`) comes back in [PrjTeamSaved].
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
      {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt});
  Future<void> deleteTeam(int courseId, int projectId, int teamId);
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size);
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId);

  // ── staff: grading
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor});
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId});

  /// [same] = one grade for the whole team ([teamScores]); otherwise each member's own scores. [version] is the review's.
  Future<PrjReview> saveGrade(
    int courseId,
    int projectId,
    int teamId, {
    required bool same,
    Map<String, double>? teamScores,
    List<PrjMemberGrade> members = const [],
    String feedback = '',
    required int version,
  });

  /// Sends the team back to edit (a [note] is required); [reopenUntil] null = the server's 7 days.
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil});

  /// Publishes the grades of [teamIds] (null = every graded team).
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds});

  // ── student
  Future<PrjMe> me(int courseId, int projectId);
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name);
  Future<PrjMe> joinTeam(int courseId, int projectId, String code);
  Future<PrjMe> leaveTeam(int courseId, int projectId);
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note});

  // ── student: workspace (B2)
  Future<PrjFilesBody> files(int courseId, int projectId);
  Future<PrjFileContent> file(int courseId, int projectId, String path);

  /// [baseRev] is the revision the edit started from (null = a NEW file). 409 `file_changed` →
  /// `PrjFileConflict.fromDetail(apiErrorDetail(e))`.
  Future<PrjFileSaved> saveFile(int courseId, int projectId, {required String path, required String content, int? baseRev, String? language});
  Future<void> deleteFile(int courseId, int projectId, String path);
  Future<PrjWorkspaceFile> renameFile(int courseId, int projectId, {required String path, required String newPath, int? baseRev});
  Future<PrjFileLink> fileLink(int courseId, int projectId, String path);

  /// ≤ 25 MB through the server; a larger file goes through [presignUpload] → PUT → [confirmUpload] ([uploadLarge]).
  Future<PrjWorkspaceFile> upload(int courseId, int projectId, {required String fileName, required Uint8List bytes});
  Future<PrjPresign> presignUpload(int courseId, int projectId, {required String fileName, required String contentType, required int size});
  Future<PrjWorkspaceFile> confirmUpload(int courseId, int projectId, {required String objectKey, required String fileName});
  Future<PrjVersionsBody> versions(int courseId, int projectId);
  Future<PrjVersion> saveVersion(int courseId, int projectId, {String? label});
  Future<PrjVersionDetail> version(int courseId, int projectId, int versionId);
  Future<PrjVersionFile> versionFile(int courseId, int projectId, int versionId, String path);

  /// A NEW save of the old files; returns how many files it wrote.
  Future<int> restoreVersion(int courseId, int projectId, int versionId);

  // ── run (B3)
  Future<PrjRunResult> run(int courseId, int projectId, PrjRunRequest request);

  /// Staff: any team of the project ([PrjRunRequest.onlyOverrides] runs exactly the files sent).
  Future<PrjRunResult> runTeam(int courseId, int projectId, int teamId, PrjRunRequest request);
}

/// Presign → PUT the bytes straight to storage (a bare Dio: the signed URL is its own credential, and the
/// `Content-Type` must be EXACTLY the presigned one) → confirm. Throws [ApiException] on the API steps.
Future<PrjWorkspaceFile> prjUploadLarge(PrjApi api, int courseId, int projectId,
    {required String fileName, required Uint8List bytes, required String contentType, void Function(double)? onProgress}) async {
  final pre = await api.presignUpload(courseId, projectId, fileName: fileName, contentType: contentType, size: bytes.length);
  final put = await Dio().put(pre.uploadUrl,
      data: bytes,
      options: Options(contentType: pre.contentType, headers: {Headers.contentLengthHeader: bytes.length}),
      onSendProgress: (sent, total) => onProgress?.call(total > 0 ? sent / total : 0));
  if ((put.statusCode ?? 0) >= 300) {
    throw ApiException(statusCode: put.statusCode ?? 0, message: 'upload failed (${put.statusCode})', type: ApiErrorType.server);
  }
  return api.confirmUpload(courseId, projectId, objectKey: pre.objectKey, fileName: fileName);
}

/// A team save: the team and the server's optional warning code.
class PrjTeamSaved {
  const PrjTeamSaved(this.team, {this.warning});
  final PrjTeam team;
  final String? warning;
}

class RemotePrjApi implements PrjApi {
  RemotePrjApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  static String _base(int cid) => '/api/v1/courses/$cid/projects';
  static String _p(int cid, int pid) => '${_base(cid)}/$pid';
  static String _t(int cid, int pid, int tid) => '${_p(cid, pid)}/teams/$tid';

  @override
  Future<PrjList> list(int courseId) async => PrjList.fromJson(await _api.get(_base(courseId)));

  @override
  Future<PrjProject> get(int courseId, int projectId) async => PrjProject.fromJson(await _api.get(_p(courseId, projectId)));

  @override
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false}) async => PrjMe.fromJson(
      await _api.get(_p(courseId, projectId), queryParams: {'as': 'student', if (locked) 'locked': 1}));

  @override
  Future<PrjProject> create(int courseId, PrjDraft draft) async =>
      PrjProject.fromJson(await _api.post(_base(courseId), body: draft.toBody()));

  @override
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version}) async =>
      PrjProject.fromJson(await _api.put(_p(courseId, projectId), body: draft.toBody(version: version)));

  @override
  Future<PrjProject> transition(int courseId, int projectId, String action) async {
    assert(const {'publish', 'close', 'reopen', 'archive'}.contains(action));
    return PrjProject.fromJson(await _api.post('${_p(courseId, projectId)}/$action'));
  }

  @override
  Future<void> delete(int courseId, int projectId) async {
    await _api.delete(_p(courseId, projectId));
  }

  @override
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      PrjProject.fromJson(await _api.postMultipart('${_p(courseId, projectId)}/attachments',
          fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes));

  @override
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId) async =>
      PrjProject.fromJson(await _api.delete('${_p(courseId, projectId)}/attachments/$attachmentId'));

  @override
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId) async =>
      PrjFileLink.fromJson(await _api.get('${_p(courseId, projectId)}/attachments/$attachmentId/link'));

  @override
  Future<void> unlock(int courseId, int projectId, int studentId) async {
    await _api.post('${_p(courseId, projectId)}/unlock', body: {'student_id': studentId});
  }

  @override
  Future<PrjTeamsBody> teams(int courseId, int projectId) async =>
      PrjTeamsBody.fromJson(await _api.get('${_p(courseId, projectId)}/teams'));

  PrjTeam _team(dynamic r) => PrjTeam.fromJson(asMap(r)) ?? const PrjTeam(id: 0);

  @override
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds}) async =>
      _team(await _api.post('${_p(courseId, projectId)}/teams', body: {'name': name.trim(), 'student_ids': studentIds}));

  @override
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
      {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt}) async {
    final r = asMap(await _api.put(_t(courseId, projectId, teamId), body: {
      'name': name.trim(),
      'student_ids': studentIds,
      'locked': locked,
      'due_override_at': dueOverrideAt?.toUtc().toIso8601String(),
    }));
    final w = r['warning'];
    return PrjTeamSaved(_team(r), warning: w == null ? null : '$w');
  }

  @override
  Future<void> deleteTeam(int courseId, int projectId, int teamId) async {
    await _api.delete(_t(courseId, projectId, teamId));
  }

  @override
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size) async =>
      PrjTeamsBody.fromJson(await _api.post('${_p(courseId, projectId)}/teams/random', body: {'size': size}));

  @override
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId) async =>
      PrjTeamsBody.fromJson(await _api.post('${_p(courseId, projectId)}/teams/lock'));

  @override
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor}) async =>
      PrjQueue.fromJson(await _api.get('${_p(courseId, projectId)}/grading',
          queryParams: {if (state != null) 'state': state.wire, if (cursor != null) 'cursor': cursor}));

  @override
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId}) async => PrjReview.fromJson(
      await _api.get('${_t(courseId, projectId, teamId)}/review', queryParams: {if (submissionId != null) 'submission': submissionId}));

  @override
  Future<PrjReview> saveGrade(
    int courseId,
    int projectId,
    int teamId, {
    required bool same,
    Map<String, double>? teamScores,
    List<PrjMemberGrade> members = const [],
    String feedback = '',
    required int version,
  }) async =>
      PrjReview.fromJson(await _api.put('${_t(courseId, projectId, teamId)}/grade', body: {
        'mode': same ? 'same' : 'individual',
        'team_scores': ?teamScores,
        'members': [for (final m in members) m.toBody()],
        'feedback': feedback,
        'version': version,
      }));

  @override
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil}) async =>
      PrjReview.fromJson(await _api.post('${_t(courseId, projectId, teamId)}/return',
          body: {'note': note.trim(), 'reopen_until': ?reopenUntil?.toUtc().toIso8601String()}));

  @override
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds}) async =>
      PrjPublishResult.fromJson(await _api.post('${_p(courseId, projectId)}/grades/publish', body: {'team_ids': ?teamIds}));

  @override
  Future<PrjMe> me(int courseId, int projectId) async => PrjMe.fromJson(await _api.get('${_p(courseId, projectId)}/me'));

  @override
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name) async =>
      PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team', body: {'name': name.trim()}));

  @override
  Future<PrjMe> joinTeam(int courseId, int projectId, String code) async =>
      PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team/join', body: {'code': code.trim().toUpperCase()}));

  @override
  Future<PrjMe> leaveTeam(int courseId, int projectId) async => PrjMe.fromJson(await _api.post('${_p(courseId, projectId)}/me/team/leave'));

  @override
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note}) async => PrjSubmitResult.fromJson(
      await _api.post('${_p(courseId, projectId)}/me/submit', body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()}));

  // ── workspace
  @override
  Future<PrjFilesBody> files(int courseId, int projectId) async =>
      PrjFilesBody.fromJson(await _api.get('${_p(courseId, projectId)}/me/files'));

  @override
  Future<PrjFileContent> file(int courseId, int projectId, String path) async =>
      PrjFileContent.fromJson(await _api.get('${_p(courseId, projectId)}/me/files', queryParams: {'path': path}));

  @override
  Future<PrjFileSaved> saveFile(int courseId, int projectId, {required String path, required String content, int? baseRev, String? language}) async =>
      PrjFileSaved.fromJson(await _api.put('${_p(courseId, projectId)}/me/files', body: {
        'path': path,
        'content': content,
        'base_rev': ?baseRev,
        if (language != null && language.isNotEmpty) 'language': language,
      }));

  @override
  Future<void> deleteFile(int courseId, int projectId, String path) async {
    await _api.delete('${_p(courseId, projectId)}/me/files', queryParams: {'path': path});
  }

  @override
  Future<PrjWorkspaceFile> renameFile(int courseId, int projectId, {required String path, required String newPath, int? baseRev}) async =>
      PrjWorkspaceFile.fromJson(asMap(await _api.post('${_p(courseId, projectId)}/me/files/rename',
          body: {'path': path, 'new_path': newPath, 'base_rev': ?baseRev})));

  @override
  Future<PrjFileLink> fileLink(int courseId, int projectId, String path) async =>
      PrjFileLink.fromJson(await _api.get('${_p(courseId, projectId)}/me/files/link', queryParams: {'path': path}));

  @override
  Future<PrjWorkspaceFile> upload(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      PrjWorkspaceFile.fromJson(asMap(await _api.postMultipart('${_p(courseId, projectId)}/me/uploads',
          fields: const {}, fileField: 'file', fileName: fileName, fileBytes: bytes)));

  @override
  Future<PrjPresign> presignUpload(int courseId, int projectId, {required String fileName, required String contentType, required int size}) async =>
      PrjPresign.fromJson(await _api.post('${_p(courseId, projectId)}/me/uploads/presign',
          body: {'filename': fileName, 'content_type': contentType, 'size': size}));

  @override
  Future<PrjWorkspaceFile> confirmUpload(int courseId, int projectId, {required String objectKey, required String fileName}) async =>
      PrjWorkspaceFile.fromJson(asMap(await _api.post('${_p(courseId, projectId)}/me/uploads/confirm',
          body: {'object_key': objectKey, 'filename': fileName})));

  @override
  Future<PrjVersionsBody> versions(int courseId, int projectId) async =>
      PrjVersionsBody.fromJson(await _api.get('${_p(courseId, projectId)}/me/versions'));

  @override
  Future<PrjVersion> saveVersion(int courseId, int projectId, {String? label}) async => PrjVersion.fromJson(asMap(await _api
      .post('${_p(courseId, projectId)}/me/versions', body: {if (label != null && label.trim().isNotEmpty) 'label': label.trim()})));

  @override
  Future<PrjVersionDetail> version(int courseId, int projectId, int versionId) async =>
      PrjVersionDetail.fromJson(await _api.get('${_p(courseId, projectId)}/me/versions/$versionId'));

  @override
  Future<PrjVersionFile> versionFile(int courseId, int projectId, int versionId, String path) async => PrjVersionFile.fromJson(
      asMap(await _api.get('${_p(courseId, projectId)}/me/versions/$versionId', queryParams: {'path': path})));

  @override
  Future<int> restoreVersion(int courseId, int projectId, int versionId) async =>
      asInt(asMap(await _api.post('${_p(courseId, projectId)}/me/versions/$versionId/restore'))['files']);

  // ── run
  @override
  Future<PrjRunResult> run(int courseId, int projectId, PrjRunRequest request) async =>
      PrjRunResult.fromJson(await _api.post('${_p(courseId, projectId)}/me/run', body: request.toBody()));

  @override
  Future<PrjRunResult> runTeam(int courseId, int projectId, int teamId, PrjRunRequest request) async =>
      PrjRunResult.fromJson(await _api.post('${_t(courseId, projectId, teamId)}/run', body: request.toBody()));
}

/// An in-memory [PrjApi] for widget tests: answers what the test sets, records every call as `name(args)` in [calls], and
/// throws [error] (an `ApiException`) instead when set. Every field has a calm default.
class FakePrjApi implements PrjApi {
  FakePrjApi({
    this.listAnswer = const PrjList(),
    PrjProject? project,
    this.meAnswer = const PrjMeLocked(PrjLockedCard(id: 1, position: 1)),
    this.teamsAnswer = const PrjTeamsBody(),
    this.queueAnswer = const PrjQueue(),
    PrjReview? reviewAnswer,
    this.error,
  })  : project = project ?? const PrjProject(id: 1),
        reviewAnswer = reviewAnswer ?? const PrjReview(team: PrjTeam(id: 1));

  PrjList listAnswer;
  PrjProject project;
  PrjMe meAnswer;
  PrjTeamsBody teamsAnswer;
  PrjQueue queueAnswer;
  PrjReview reviewAnswer;
  PrjPublishResult publishAnswer = const PrjPublishResult();
  PrjFileLink linkAnswer = const PrjFileLink(url: 'https://example.test/file');

  /// Thrown by the NEXT call (and cleared) when [failOnce], by every call otherwise.
  ApiException? error;
  bool failOnce = false;

  final calls = <String>[];

  T _go<T>(String call, T Function() answer) {
    calls.add(call);
    final e = error;
    if (e != null) {
      if (failOnce) error = null;
      throw e;
    }
    return answer();
  }

  @override
  Future<PrjList> list(int courseId) async => _go('list($courseId)', () => listAnswer);
  @override
  Future<PrjProject> get(int courseId, int projectId) async => _go('get($courseId,$projectId)', () => project);
  @override
  Future<PrjMe> previewAsStudent(int courseId, int projectId, {bool locked = false}) async =>
      _go('previewAsStudent($courseId,$projectId,$locked)', () => meAnswer);
  @override
  Future<PrjProject> create(int courseId, PrjDraft draft) async => _go('create($courseId)', () => project);
  @override
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version}) async =>
      _go('update($courseId,$projectId,v$version)', () => project);
  @override
  Future<PrjProject> transition(int courseId, int projectId, String action) async =>
      _go('$action($courseId,$projectId)', () => project);
  @override
  Future<void> delete(int courseId, int projectId) async => _go('delete($courseId,$projectId)', () {});
  @override
  Future<PrjProject> addAttachment(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      _go('addAttachment($courseId,$projectId,$fileName)', () => project);
  @override
  Future<PrjProject> removeAttachment(int courseId, int projectId, int attachmentId) async =>
      _go('removeAttachment($courseId,$projectId,$attachmentId)', () => project);
  @override
  Future<PrjFileLink> attachmentLink(int courseId, int projectId, int attachmentId) async =>
      _go('attachmentLink($courseId,$projectId,$attachmentId)', () => linkAnswer);
  @override
  Future<void> unlock(int courseId, int projectId, int studentId) async => _go('unlock($courseId,$projectId,$studentId)', () {});
  @override
  Future<PrjTeamsBody> teams(int courseId, int projectId) async => _go('teams($courseId,$projectId)', () => teamsAnswer);
  @override
  Future<PrjTeam> createTeam(int courseId, int projectId, {required String name, required List<int> studentIds}) async =>
      _go('createTeam($courseId,$projectId,$name,$studentIds)', () => const PrjTeam(id: 1));
  @override
  Future<PrjTeamSaved> updateTeam(int courseId, int projectId, int teamId,
          {required String name, required List<int> studentIds, required bool locked, DateTime? dueOverrideAt}) async =>
      _go('updateTeam($courseId,$projectId,$teamId,$name,$studentIds,$locked)', () => PrjTeamSaved(PrjTeam(id: teamId)));
  @override
  Future<void> deleteTeam(int courseId, int projectId, int teamId) async => _go('deleteTeam($courseId,$projectId,$teamId)', () {});
  @override
  Future<PrjTeamsBody> randomTeams(int courseId, int projectId, int size) async =>
      _go('randomTeams($courseId,$projectId,$size)', () => teamsAnswer);
  @override
  Future<PrjTeamsBody> lockTeams(int courseId, int projectId) async => _go('lockTeams($courseId,$projectId)', () => teamsAnswer);
  @override
  Future<PrjQueue> grading(int courseId, int projectId, {PrjGradeState? state, String? cursor}) async =>
      _go('grading($courseId,$projectId,${state?.wire},$cursor)', () => queueAnswer);
  @override
  Future<PrjReview> review(int courseId, int projectId, int teamId, {int? submissionId}) async =>
      _go('review($courseId,$projectId,$teamId,$submissionId)', () => reviewAnswer);
  @override
  Future<PrjReview> saveGrade(int courseId, int projectId, int teamId,
          {required bool same,
          Map<String, double>? teamScores,
          List<PrjMemberGrade> members = const [],
          String feedback = '',
          required int version}) async =>
      _go('saveGrade($courseId,$projectId,$teamId,${same ? 'same' : 'individual'},$teamScores,v$version)', () => reviewAnswer);
  @override
  Future<PrjReview> returnForEdit(int courseId, int projectId, int teamId, {required String note, DateTime? reopenUntil}) async =>
      _go('returnForEdit($courseId,$projectId,$teamId)', () => reviewAnswer);
  @override
  Future<PrjPublishResult> publishGrades(int courseId, int projectId, {List<int>? teamIds}) async =>
      _go('publishGrades($courseId,$projectId,$teamIds)', () => publishAnswer);
  @override
  Future<PrjMe> me(int courseId, int projectId) async => _go('me($courseId,$projectId)', () => meAnswer);
  @override
  Future<PrjMe> createMyTeam(int courseId, int projectId, String name) async => _go('createMyTeam($courseId,$projectId,$name)', () => meAnswer);
  @override
  Future<PrjMe> joinTeam(int courseId, int projectId, String code) async => _go('joinTeam($courseId,$projectId,$code)', () => meAnswer);
  @override
  Future<PrjMe> leaveTeam(int courseId, int projectId) async => _go('leaveTeam($courseId,$projectId)', () => meAnswer);
  @override
  Future<PrjSubmitResult> submit(int courseId, int projectId, {String? note}) async => _go(
      'submit($courseId,$projectId)', () => PrjSubmitResult(submission: const PrjSubmission(id: 1), me: meAnswer));

  // ── workspace: an in-memory team folder ([store]: path → content; [revs]: path → rev)
  final Map<String, String> store = {};
  final Map<String, int> revs = {};
  PrjVersionsBody versionsAnswer = const PrjVersionsBody();
  PrjRunResult runAnswer = const PrjRunResult(stdout: 'ok');

  /// A 409 `file_changed` for the NEXT save of this path (set by a conflict test).
  ApiException? saveConflict;

  PrjWorkspaceFile _meta(String path) => PrjWorkspaceFile(
      path: path,
      kind: path.toLowerCase().endsWith('.md') ? 'doc' : 'code',
      language: path.endsWith('.py') ? 'python' : path.endsWith('.cpp') || path.endsWith('.h') ? 'cpp' : path.endsWith('.md') ? 'markdown' : 'text',
      rev: revs[path] ?? 1,
      size: (store[path] ?? '').length);

  @override
  Future<PrjFilesBody> files(int courseId, int projectId) async => _go('files($courseId,$projectId)',
      () => PrjFilesBody(files: [for (final p in store.keys) _meta(p)], usedBytes: store.values.fold(0, (a, c) => a + c.length)));
  @override
  Future<PrjFileContent> file(int courseId, int projectId, String path) async =>
      _go('file($courseId,$projectId,$path)', () => PrjFileContent(file: _meta(path), content: store[path] ?? ''));
  @override
  Future<PrjFileSaved> saveFile(int courseId, int projectId, {required String path, required String content, int? baseRev, String? language}) async =>
      _go('saveFile($courseId,$projectId,$path,$baseRev)', () {
        final c = saveConflict;
        if (c != null) {
          saveConflict = null;
          throw c;
        }
        store[path] = content;
        revs[path] = (revs[path] ?? 0) + 1;
        return PrjFileSaved(path: path, rev: revs[path]!, size: content.length);
      });
  @override
  Future<void> deleteFile(int courseId, int projectId, String path) async => _go('deleteFile($courseId,$projectId,$path)', () {
        store.remove(path);
        revs.remove(path);
      });
  @override
  Future<PrjWorkspaceFile> renameFile(int courseId, int projectId, {required String path, required String newPath, int? baseRev}) async =>
      _go('renameFile($courseId,$projectId,$path,$newPath)', () {
        store[newPath] = store.remove(path) ?? '';
        revs[newPath] = (revs.remove(path) ?? 0) + 1;
        return _meta(newPath);
      });
  @override
  Future<PrjFileLink> fileLink(int courseId, int projectId, String path) async => _go('fileLink($courseId,$projectId,$path)', () => linkAnswer);
  @override
  Future<PrjWorkspaceFile> upload(int courseId, int projectId, {required String fileName, required Uint8List bytes}) async =>
      _go('upload($courseId,$projectId,$fileName)', () => PrjWorkspaceFile(path: fileName, kind: 'upload', size: bytes.length, rev: 1));
  @override
  Future<PrjPresign> presignUpload(int courseId, int projectId, {required String fileName, required String contentType, required int size}) async =>
      _go('presignUpload($courseId,$projectId,$fileName)', () => const PrjPresign(uploadUrl: 'https://example.test/put', objectKey: 'k'));
  @override
  Future<PrjWorkspaceFile> confirmUpload(int courseId, int projectId, {required String objectKey, required String fileName}) async =>
      _go('confirmUpload($courseId,$projectId,$objectKey)', () => PrjWorkspaceFile(path: fileName, kind: 'upload', rev: 1));
  @override
  Future<PrjVersionsBody> versions(int courseId, int projectId) async => _go('versions($courseId,$projectId)', () => versionsAnswer);
  @override
  Future<PrjVersion> saveVersion(int courseId, int projectId, {String? label}) async =>
      _go('saveVersion($courseId,$projectId,$label)', () => PrjVersion(id: 99, label: label ?? ''));
  @override
  Future<PrjVersionDetail> version(int courseId, int projectId, int versionId) async =>
      _go('version($courseId,$projectId,$versionId)', () => PrjVersionDetail(version: PrjVersion(id: versionId)));
  @override
  Future<PrjVersionFile> versionFile(int courseId, int projectId, int versionId, String path) async =>
      _go('versionFile($courseId,$projectId,$versionId,$path)', () => PrjVersionFile(path: path, content: ''));
  @override
  Future<int> restoreVersion(int courseId, int projectId, int versionId) async =>
      _go('restoreVersion($courseId,$projectId,$versionId)', () => store.length);
  @override
  Future<PrjRunResult> run(int courseId, int projectId, PrjRunRequest request) async =>
      _go('run($courseId,$projectId,${request.language.wire},${request.entry})', () => runAnswer);
  @override
  Future<PrjRunResult> runTeam(int courseId, int projectId, int teamId, PrjRunRequest request) async =>
      _go('runTeam($courseId,$projectId,$teamId,${request.language.wire})', () => runAnswer);
}
