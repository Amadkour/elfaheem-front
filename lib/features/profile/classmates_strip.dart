// lib/features/profile/classmates_strip.dart — «زملاء الدورة»: the classmates who chose to be seen (D-2865, S4).
//
//   ClassmatesStrip(courseId:)        on a student's course page: one row of avatars + names; a tap opens the card in a
//                                     sheet. Loads when it scrolls into view (the course page gains no request at open).
//                                     A student only; draws nothing for another role, an organization course (403), a
//                                     server without the route, or when nobody is listed and the viewer is listed
//                                     himself. Kill switch `profile.classmates`.
//   ClassmatesStripView               plain values (layout harness)
//   Classmate / ClassmatesApi         `GET /api/v1/courses/{id}/classmates` and `GET /api/v1/classmates/{id}` — a card is
//                                     {id, name, username, image_url, bio?, courses?}; never an email, phone or grade.
//
// The one line the course page adds: `ClassmatesStrip(courseId: course.id)` (course_detail_screen.dart).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/profile/public_profile/profile_audience.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

const String kClassmatesFeatureKey = 'profile.classmates';

class Classmate {
  const Classmate({required this.id, required this.name, this.username, this.imageUrl, this.bio, this.courses = const []});

  final int id;
  final String name;
  final String? username;
  final String? imageUrl;
  final String? bio;

  /// Course names, when that classmate shows them.
  final List<String> courses;

  static String? _s(Object? v) {
    final t = v is String ? v.trim() : null;
    return t == null || t.isEmpty ? null : t;
  }

  static String? _courseName(Map c) {
    final ar = _s(c['name_ar']), en = _s(c['name_en']);
    final own = AppConfig.lang == 'en' ? (en ?? ar) : (ar ?? en);
    return own ?? _s(c['name']) ?? _s(c['title']);
  }

  static Classmate? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'] is num ? (j['id'] as num).toInt() : int.tryParse('${j['id']}');
    if (id == null) return null;
    final name = _s(j['name']) ?? _s(j['full_name']) ?? _s(j['username']) ?? '';
    return Classmate(
      id: id,
      name: name,
      username: _s(j['username']),
      imageUrl: _s(j['image_url']) ?? _s(j['image']),
      bio: _s(j['bio']),
      courses: [
        for (final c in (j['courses'] is List ? j['courses'] as List : const []))
          if (c is String && c.trim().isNotEmpty)
            c.trim()
          else if (c is Map && _courseName(c) != null)
            _courseName(c)!,
      ],
    );
  }
}

/// One page of `GET /courses/{id}/classmates`: the cards, whether more follow, and whether the viewer is listed himself.
class ClassmatesPage {
  const ClassmatesPage(this.items, {this.hasMore = false, this.meVisible});

  final List<Classmate> items;
  final bool hasMore;

  /// The viewer's own `classmates.visible` (null: the server did not say).
  final bool? meVisible;
}

abstract final class ClassmatesApi {
  /// The listed classmates; null when the course gives none to this viewer (403 / 404: an organization course, not a
  /// student of it, the switch off, an older server).
  static Future<ClassmatesPage?> ofCourse(int courseId, {int page = 1, ApiClient? api}) async {
    try {
      final j = await (api ?? ApiClient()).get('/api/v1/courses/$courseId/classmates', queryParams: {'page': page, 'size': 50});
      final raw = j is List ? j : (j is Map ? (j['items'] ?? j['classmates'] ?? j['data']) : null);
      final items = [for (final e in (raw is List ? raw : const [])) ?Classmate.fromJson(e)];
      return ClassmatesPage(items,
          hasMore: j is Map && j['has_more'] == true, meVisible: j is Map && j['me_visible'] is bool ? j['me_visible'] as bool : null);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) return null;
      rethrow;
    }
  }

  /// One card (404: not a classmate or not listed: the same answer).
  static Future<Classmate?> card(int id, {ApiClient? api}) async {
    try {
      return Classmate.fromJson(await (api ?? ApiClient()).get('/api/v1/classmates/$id'));
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) return null;
      rethrow;
    }
  }
}

// ── The view ─────────────────────────────────────────────────────────────────

class ClassmatesStripView extends StatelessWidget {
  const ClassmatesStripView({super.key, required this.classmates, required this.meVisible, this.onOpen, this.onInvite});

  final List<Classmate> classmates;

  /// Is the viewer listed to the others (false: the invite line shows).
  final bool meVisible;
  final ValueChanged<Classmate>? onOpen;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    if (classmates.isEmpty && meVisible) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      key: const ValueKey('sr.classmates'),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.groups_2_outlined, size: 20, color: c.primary),
          AppSpace.gapXs,
          Expanded(child: Semantics(header: true, child: Text('sr_classmates_title'.tr, style: AppType.section(context)))),
        ]),
        if (classmates.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          SizedBox(
            height: AppDashSize.avatarSm + MediaQuery.textScalerOf(context).scale(38),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: classmates.length,
              separatorBuilder: (_, _) => AppSpace.gapSm,
              itemBuilder: (_, i) {
                final m = classmates[i];
                return Semantics(
                  button: true,
                  label: m.name,
                  child: InkWell(
                    borderRadius: AppRadius.chipAll,
                    onTap: onOpen == null ? null : () => onOpen!(m),
                    child: SizedBox(
                      width: AppDashSize.avatar,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        AppAvatar(name: m.name, url: m.imageUrl, size: 48),
                        const SizedBox(height: AppSpace.xxs),
                        Text(m.name,
                            maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.meta(context)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        if (!meVisible) ...[
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(
              key: const ValueKey('sr.classmates.invite'),
              label: 'sr_classmates_invite'.tr,
              icon: Icons.visibility_outlined,
              size: AppButtonSize.sm,
              onPressed: onInvite,
            ),
          ),
        ],
      ]),
    );
  }
}

/// A classmate's card in a sheet: avatar, name, @username, bio, courses (only what they chose to show).
class ClassmateCardSheet extends StatelessWidget {
  const ClassmateCardSheet({super.key, required this.card});

  final Classmate card;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: card.name,
        children: [
          Center(child: AppAvatar(name: card.name, url: card.imageUrl, size: 72)),
          if (card.username != null) ...[
            const SizedBox(height: AppSpace.xs),
            Center(child: Text('@${card.username}', textDirection: TextDirection.ltr, style: AppType.meta(context))),
          ],
          if (card.bio != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(card.bio!, style: AppType.body(context)),
          ],
          if (card.courses.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final n in card.courses) AppStatusBadge(label: n, tone: AppTone.neutral, dense: true),
            ]),
          ],
        ],
      );
}

// ── The strip ────────────────────────────────────────────────────────────────

class ClassmatesStrip extends StatefulWidget {
  const ClassmatesStrip({super.key, required this.courseId, this.api});

  final int courseId;
  final ApiClient? api;

  @override
  State<ClassmatesStrip> createState() => _ClassmatesStripState();
}

class _ClassmatesStripState extends State<ClassmatesStrip> {
  List<Classmate>? _list;
  bool _meVisible = true;
  bool _started = false;
  ScrollPosition? _pos;

  bool get _student {
    try {
      return Provider.of<MyAuthProvider>(context, listen: false).isStudent;
    } catch (_) {
      return false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _pos) {
      _pos?.removeListener(_check);
      _pos = p?..addListener(_check);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _pos?.removeListener(_check);
    super.dispose();
  }

  /// Starts the load once the strip is within a screen of the viewport (a lazy list builds it only then anyway).
  void _check() {
    if (_started || !mounted || !_student) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final h = MediaQuery.sizeOf(context).height;
    if (top < h * 2) {
      _started = true;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      final res = await ClassmatesApi.ofCourse(widget.courseId, api: widget.api);
      final list = res?.items;
      var visible = res?.meVisible ?? true;
      if (res != null && res.meVisible == null) {
        // an older answer: ask the settings
        final mine = await ProfileAudienceApi.load(api: widget.api).catchError((_) => null);
        visible = mine?.visible ?? true;
      }
      if (mounted) {
        setState(() {
          _list = list;
          _meVisible = visible;
        });
      }
    } catch (_) {
      // an extra on the course page: stay quiet
    }
  }

  Future<void> _open(Classmate m) async {
    Classmate? card = m;
    try {
      card = await ClassmatesApi.card(m.id, api: widget.api) ?? m;
    } catch (_) {}
    if (!mounted) return;
    await showAppSheet<void>(context, (_) => ClassmateCardSheet(card: card!));
  }

  Future<void> _invite() async {
    await showAppSheet<void>(
      context,
      (_) => AppSheetContent(title: 'sr_aud_title'.tr, children: [
        ProfileAudienceCard(api: widget.api),
      ]),
    );
    if (mounted) {
      _started = false;
      _check();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    if (list == null || !_student) return const SizedBox.shrink();
    return ParentComponent(
      featureKey: kClassmatesFeatureKey,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpace.md),
        child: ClassmatesStripView(classmates: list, meVisible: _meVisible, onOpen: _open, onInvite: _invite),
      ),
    );
  }
}
