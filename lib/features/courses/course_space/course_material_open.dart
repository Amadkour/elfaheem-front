// lib/features/courses/course_space/course_material_open.dart
//
// Opening one lesson material, in ONE place (D-1938):
//   * [openSessionMaterial]: a material already in hand. A video / recorded lecture plays in the one player
//     (VideoPlayerScreen, the caller's playlist, optional start position); an image opens in the image viewer; a pdf,
//     document or link opens outside the app. The sessions timeline's grid (session_material_grid.dart) and the
//     lesson panel (subject_lesson_panel.dart) call it; nothing else builds these routes.
//   * [openCourseMaterial]: the course book's Continue. Loads the session's materials once, finds the material the
//     server named and opens it with [openSessionMaterial] (a video at the saved position). Fallbacks: a locked
//     session or a step without a material → the lesson panel (it shows the gate / the exams); a material that is
//     gone or a load that failed → a notice + the lesson panel; a session the page does not know → the lessons page.
//
// The returned Future ends once the material is on screen (a busy button stops spinning then), never when the
// player or the viewer closes.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/share/external_link.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/sessions/material/components/session_material_grid.dart'
    show MaterialImageViewerDialog;
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/features/sessions/video/video_player_screen.dart';
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart' show VodAction, vodPlayable, vodPlaylist;

/// Opens [m] where it belongs: the player (videos), the image viewer, or outside the app (pdf, document, link).
/// [onViewed] runs after an image was seen or a file was handed to the browser (marks it complete); the player marks
/// its own progress. Returns once the material is on screen.
Future<void> openSessionMaterial(
  BuildContext context,
  SessionMaterialModel m, {
  List<SessionMaterialModel>? playlist,
  Duration? startAt,
  bool startFullScreen = false,
  List<VodAction> Function(SessionMaterialModel current)? actionsFor,
  Future<void> Function()? onViewed,
}) async {
  // protected videos arrive WITHOUT a url (m.requiresPlay): the player fetches a device-bound link via POST …/play
  if (!m.requiresPlay && (m.urlLow == null || m.urlLow!.isEmpty)) {
    showAppNotice('video_not_available'.tr, error: true);
    return;
  }
  if (vodPlayable(m)) {
    // not awaited: the Future would last as long as the player
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => VideoPlayerScreen(
        autoPlay: true,
        startFullScreen: startFullScreen,
        material: m,
        playlist: playlist,
        startAt: startAt,
        actionsFor: actionsFor,
      ),
    )));
    return;
  }
  if (m.type == SessionMaterialType.image) {
    unawaited(() async {
      await showDialog<void>(context: context, builder: (_) => MaterialImageViewerDialog(url: m.urlLow!, title: m.name));
      await onViewed?.call();
    }());
    return;
  }
  if (await openExternalLink(m.urlLow ?? m.urlHigh ?? '')) await onViewed?.call();
}

/// Opens one material (tests replace [openSessionMaterial] with it).
typedef CourseMaterialOpener = Future<void> Function(
  BuildContext context,
  SessionMaterialModel m, {
  List<SessionMaterialModel>? playlist,
  Duration? startAt,
  Future<void> Function()? onViewed,
});

Future<void> _openDefault(
  BuildContext context,
  SessionMaterialModel m, {
  List<SessionMaterialModel>? playlist,
  Duration? startAt,
  Future<void> Function()? onViewed,
}) =>
    openSessionMaterial(context, m, playlist: playlist, startAt: startAt, onViewed: onViewed);

/// What [openCourseMaterial] needs from the course page.
class CourseMaterialLinks {
  const CourseMaterialLinks({
    required this.loadMaterials,
    required this.openLesson,
    required this.openLessons,
    this.onViewed,
    this.open = _openDefault,
  });

  /// The session's materials in order; null when the session is unknown here or the load failed.
  final Future<List<SessionMaterialModel>?> Function(int sessionId) loadMaterials;

  /// Opens the session's lesson panel (it shows the lock and the exams); false when the page has no such session.
  final bool Function(int sessionId) openLesson;

  /// The course's lessons page.
  final VoidCallback openLessons;

  /// After an image / a file was opened (marks it complete).
  final Future<void> Function(int sessionId, int materialId)? onViewed;

  final CourseMaterialOpener open;
}

/// The course book's Continue: opens material [materialId] of session [sessionId] — a video at [positionSeconds] —
/// or the fallback (see the file header). [locked]: an earlier exam blocks the session.
Future<void> openCourseMaterial(
  BuildContext context, {
  required int sessionId,
  int? materialId,
  int? positionSeconds,
  bool locked = false,
  required CourseMaterialLinks links,
}) async {
  void lesson() {
    if (!links.openLesson(sessionId)) links.openLessons();
  }

  if (locked || materialId == null) return lesson();
  final all = await links.loadMaterials(sessionId);
  if (!context.mounted) return;
  final m = all?.where((x) => x.id == materialId).firstOrNull;
  if (m == null) {
    if (all != null) showAppNotice('v6_book_material_gone'.tr);
    return lesson();
  }
  final onViewed = links.onViewed;
  await links.open(
    context,
    m,
    playlist: vodPlayable(m) ? vodPlaylist(all!) : all,
    startAt: positionSeconds != null && positionSeconds > 0 && vodPlayable(m) ? Duration(seconds: positionSeconds) : null,
    onViewed: onViewed == null ? null : () => onViewed(sessionId, m.id),
  );
}
