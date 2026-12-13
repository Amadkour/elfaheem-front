// lib/features/courses/shared_videos/shared_videos_api.dart — a course's «فيديوهات مُشاركة» (D-2331 … D-2333): every
// live guest link of the course's videos (class materials and share-only Studio drafts) in ONE list, with its views,
// expiry and access code. Pure: the model, the kill switches, code → text and the API.
//
//   GET    /api/v1/courses/{cid}/guest-links            → {course_id, enabled, code_enabled, items}
//   PATCH  /api/v1/guest-links/{lid}                    {expires_days: 1|7|30|null} → item (counted from now)
//   DELETE /api/v1/guest-links/{lid}                    → {revoked: true}
//   PUT    /api/v1/guest-links/{lid}/code               {code} | {generate: true} → item + "code" (this once)
//   DELETE /api/v1/guest-links/{lid}/code               → item
//   DELETE /api/v1/studio/drafts/{did}/shared           revoke every link of a share-only draft, then discard it
//   POST   /api/v1/studio/drafts/{did}/publish          {mode: new, title, session_id} (Add to the class; the links die)
//
// A list never carries a code: the plain code exists only in the answer of a PUT, and the code sheet keeps it in
// its own state. Kill switches `materials.shared_videos` (the section) and `materials.guest_code` (setting a code).
// Strings `sv_*` (docs/teacher-home/strings/G3.json). Tests: test/org/shared_videos_api_test.dart.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, asMapList, asInt;
import 'package:flutter_education_app/features/live/meeting_recording.dart' show parseRecordingTime;
import 'package:flutter_education_app/features/sessions/material/material_guest_links_api.dart'
    show kMaterialGuestLinkKey, materialGuestErrorText;

/// The kill switch of the course's «فيديوهات مُشاركة» section and the share-only state.
const kSharedVideosFeatureKey = 'materials.shared_videos';

/// The kill switch of setting an access code on a guest link.
const kGuestCodeFeatureKey = 'materials.guest_code';

/// The section shows: its own switch and the guest links' switch are both on.
bool get sharedVideosOn =>
    !AppConfig.disableList.contains(kSharedVideosFeatureKey) && !AppConfig.disableList.contains(kMaterialGuestLinkKey);

/// A code may be set or changed (an existing code can always be removed).
bool get guestCodeOn => !AppConfig.disableList.contains(kGuestCodeFeatureKey);

/// What a link plays: a class's material or a Studio draft.
enum SharedVideoKind {
  material,
  draft;

  static SharedVideoKind fromWire(dynamic v) => '$v' == 'draft' ? draft : material;
}

String? _s(dynamic v) {
  final x = '${v ?? ''}'.trim();
  return x.isEmpty || x == 'null' ? null : x;
}

int? _id(dynamic v) {
  final n = asInt(v);
  return n > 0 ? n : null;
}

/// One guest link of the course, with what it plays.
class SharedVideo {
  const SharedVideo({
    required this.id,
    required this.token,
    required this.link,
    this.kind = SharedVideoKind.material,
    this.materialId,
    this.draftId,
    this.sessionId,
    this.sessionName = '',
    this.title = '',
    this.durationSeconds = 0,
    this.audio = false,
    this.shareOnly = false,
    this.views = 0,
    this.lastOpenedAt,
    this.createdAt,
    this.expiresAt,
    this.expired = false,
    this.hasCode = false,
    this.codeSetAt,
  });

  final int id;
  final String token, link;
  final SharedVideoKind kind;
  final int? materialId, draftId, sessionId;
  final String sessionName, title;
  final int durationSeconds;

  /// The media is sound only.
  final bool audio;

  /// A Studio draft made only to be shared: in no class's drafts strip (D-2331).
  final bool shareOnly;
  final int views;
  final DateTime? lastOpenedAt, createdAt, expiresAt, codeSetAt;
  final bool expired, hasCode;

  bool get isDraft => kind == SharedVideoKind.draft;

  /// Share-only drafts can be added to a class or deleted from the list.
  bool get canAddToClass => shareOnly && draftId != null;

  /// The link stops within [within] (and has not stopped yet).
  bool endsSoon(DateTime now, {Duration within = const Duration(days: 3)}) {
    final e = expiresAt;
    return !expired && e != null && e.isAfter(now) && e.difference(now) <= within;
  }

  static SharedVideo? fromJson(Map<String, dynamic> j) {
    final id = asInt(j['id']);
    final token = _s(j['token']);
    final link = _s(j['link']);
    if (id <= 0 || token == null || link == null) return null;
    return SharedVideo(
      id: id,
      token: token,
      link: link,
      kind: SharedVideoKind.fromWire(j['kind']),
      materialId: _id(j['material_id']),
      draftId: _id(j['draft_id']),
      sessionId: _id(j['session_id']),
      sessionName: _s(j['session_name']) ?? '',
      title: _s(j['title']) ?? '',
      durationSeconds: asInt(j['duration_seconds']),
      audio: '${j['media']}' == 'audio',
      shareOnly: j['share_only'] == true,
      views: asInt(j['views']),
      lastOpenedAt: parseRecordingTime(j['last_opened_at']) ?? parseRecordingTime(j['opened_at']),
      createdAt: parseRecordingTime(j['created_at']),
      expiresAt: parseRecordingTime(j['expires_at']),
      expired: j['expired'] == true,
      hasCode: j['has_code'] == true,
      codeSetAt: parseRecordingTime(j['code_set_at']),
    );
  }
}

/// The section's errors, in the person's language (anything else: the guest links' own texts).
String sharedVideoErrorText(Object e) {
  final ex = ApiException.from(e);
  return switch (ex.code) {
    'link_not_found' => 'sv_err_link_not_found'.tr,
    'bad_expiry' => 'sv_err_bad_expiry'.tr,
    'bad_code_format' => sharedVideoCodeRule('sv_err_bad_code_format'),
    'feature_disabled' => 'sv_err_feature_disabled'.tr,
    'material_draft_not_share_only' => 'sv_err_not_share_only'.tr,
    'material_draft_published' => 'sv_err_draft_published'.tr,
    _ => materialGuestErrorText(e),
  };
}

abstract class SharedVideosApi {
  Future<List<SharedVideo>> list(int courseId);
  Future<SharedVideo> setExpiry(int linkId, int? days);
  Future<void> revoke(int linkId);

  /// [code] null: the server makes a 6-digit one. The plain code comes back this once.
  Future<(SharedVideo, String code)> setCode(int linkId, {String? code});
  Future<SharedVideo> removeCode(int linkId);
  Future<void> deleteSharedDraft(int draftId);

  /// Publishes a share-only draft as a new material of [sessionId]; its links stop (D-2321).
  Future<void> addToClass(int draftId, {required String title, required int sessionId});
}

class RemoteSharedVideosApi implements SharedVideosApi {
  RemoteSharedVideosApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;

  static const _links = '/api/v1/guest-links';
  static const _drafts = '/api/v1/studio/drafts';

  /// The answer's row: the item itself, or under `item`.
  static SharedVideo _item(dynamic r) {
    final j = asMap(r);
    final row = j['item'] is Map ? asMap(j['item']) : j;
    final v = SharedVideo.fromJson(row);
    if (v == null) throw ApiException(statusCode: 0, message: 'sv_err_bad_answer'.tr);
    return v;
  }

  @override
  Future<List<SharedVideo>> list(int courseId) async {
    final j = asMap(await _api.get('/api/v1/courses/$courseId/guest-links'));
    return [for (final x in asMapList(j['items'])) ?SharedVideo.fromJson(x)];
  }

  @override
  Future<SharedVideo> setExpiry(int linkId, int? days) async =>
      _item(await _api.patch('$_links/$linkId', body: {'expires_days': days}));

  @override
  Future<void> revoke(int linkId) async {
    await _api.delete('$_links/$linkId');
  }

  @override
  Future<(SharedVideo, String code)> setCode(int linkId, {String? code}) async {
    final typed = code?.trim();
    final r = asMap(await _api.put('$_links/$linkId/code',
        body: typed == null || typed.isEmpty ? {'generate': true} : {'code': typed}));
    return (_item(r), '${r['code'] ?? asMap(r['item'])['code'] ?? ''}');
  }

  @override
  Future<SharedVideo> removeCode(int linkId) async => _item(await _api.delete('$_links/$linkId/code'));

  @override
  Future<void> deleteSharedDraft(int draftId) async {
    await _api.delete('$_drafts/$draftId/shared');
  }

  @override
  Future<void> addToClass(int draftId, {required String title, required int sessionId}) async {
    await _api.post('$_drafts/$draftId/publish', body: {'mode': 'new', 'title': title.trim(), 'session_id': sessionId});
  }
}

/// A typed code's length limits.
const kGuestCodeMin = 4, kGuestCodeMax = 32;

/// [key]'s text with the code's limits filled in ({min}, {max}).
String sharedVideoCodeRule(String key) =>
    key.tr.replaceAll('{min}', appNumber(kGuestCodeMin)).replaceAll('{max}', appNumber(kGuestCodeMax));
