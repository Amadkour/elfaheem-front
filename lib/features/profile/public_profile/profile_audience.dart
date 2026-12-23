// lib/features/profile/public_profile/profile_audience.dart — «من يرى ملفي»: the student's own who-sees-what (D-2865, S4).
//
//   ProfileAudience                 the settings (`GET / PUT /api/v1/me/profile-audience`, every field false by default;
//                                   a PUT carries every field). The parser takes a missing block or field as false.
//   ProfileAudienceApi              load / save (null when the server has no such route or the switch is off)
//   ProfileAudienceView             plain values: the fixed basics with a lock, then «معلموك» and «زملاؤك في الدورة»
//   ProfileAudienceCard             the view with its own load and save-on-change (showAppNotice); draws nothing when
//                                   the server cannot answer. Kill switch `profile.audience`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

const String kProfileAudienceFeatureKey = 'profile.audience';

class ProfileAudience {
  const ProfileAudience({
    this.otherCourses = false,
    this.phone = false,
    this.teacherBio = false,
    this.achievements = false,
    this.visible = false,
    this.classmateCourses = false,
    this.classmateBio = false,
  });

  /// For the student's teachers.
  final bool otherCourses, phone, teacherBio, achievements;

  /// For classmates: listed at all, and the extras of the card.
  final bool visible, classmateCourses, classmateBio;

  static bool _b(Object? v) => v == true;

  factory ProfileAudience.fromJson(Object? j) {
    if (j is! Map) return const ProfileAudience();
    final t = j['teachers'] is Map ? j['teachers'] as Map : const {};
    final c = j['classmates'] is Map ? j['classmates'] as Map : const {};
    return ProfileAudience(
      otherCourses: _b(t['other_courses']),
      phone: _b(t['phone']),
      teacherBio: _b(t['bio']),
      achievements: _b(t['achievements']),
      visible: _b(c['visible']),
      classmateCourses: _b(c['courses']),
      classmateBio: _b(c['bio']),
    );
  }

  Map<String, dynamic> toJson() => {
        'teachers': {'other_courses': otherCourses, 'phone': phone, 'bio': teacherBio, 'achievements': achievements},
        'classmates': {'visible': visible, 'courses': classmateCourses, 'bio': classmateBio},
      };

  ProfileAudience copyWith({
    bool? otherCourses,
    bool? phone,
    bool? teacherBio,
    bool? achievements,
    bool? visible,
    bool? classmateCourses,
    bool? classmateBio,
  }) =>
      ProfileAudience(
        otherCourses: otherCourses ?? this.otherCourses,
        phone: phone ?? this.phone,
        teacherBio: teacherBio ?? this.teacherBio,
        achievements: achievements ?? this.achievements,
        visible: visible ?? this.visible,
        classmateCourses: classmateCourses ?? this.classmateCourses,
        classmateBio: classmateBio ?? this.classmateBio,
      );

  @override
  bool operator ==(Object other) => other is ProfileAudience && other.toJson().toString() == toJson().toString();

  @override
  int get hashCode => toJson().toString().hashCode;
}

abstract final class ProfileAudienceApi {
  static const _path = '/api/v1/me/profile-audience';

  /// Null when the route is missing (an older server), the switch is off (403) or the viewer is not a student (404).
  static Future<ProfileAudience?> load({ApiClient? api}) async {
    try {
      return ProfileAudience.fromJson(await (api ?? ApiClient()).get(_path));
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 403) return null;
      rethrow;
    }
  }

  /// Replaces the whole object; returns what the server kept (or [value] when it answered with nothing).
  static Future<ProfileAudience> save(ProfileAudience value, {ApiClient? api}) async {
    final j = await (api ?? ApiClient()).put(_path, body: value.toJson());
    return j is Map ? ProfileAudience.fromJson(j) : value;
  }
}

// ── The card ─────────────────────────────────────────────────────────────────

class ProfileAudienceView extends StatelessWidget {
  const ProfileAudienceView({super.key, required this.value, required this.onChanged, this.busy = false});

  final ProfileAudience value;
  final ValueChanged<ProfileAudience>? onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final can = onChanged != null && !busy;
    void set(ProfileAudience v) => onChanged?.call(v);
    Widget group(String title, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xxs),
            child: Semantics(header: true, child: Text(title, style: AppType.section(context))),
          ),
          ...rows,
        ]);
    return AppCard(
      key: const ValueKey('sr.audience'),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.visibility_outlined, size: 20, color: c.primary),
          AppSpace.gapXs,
          Expanded(child: Semantics(header: true, child: Text('sr_aud_title'.tr, style: AppType.section(context)))),
        ]),
        const SizedBox(height: AppSpace.sm),
        // what a teacher always sees: read-only, with a lock
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(color: c.primaryTint, borderRadius: AppRadius.cardAll),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_outline_rounded, size: 18, color: c.textMedium),
            AppSpace.gapXs,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('sr_aud_basics'.tr, style: AppType.row(context)),
                const SizedBox(height: AppSpace.hair),
                Text('sr_aud_basics_list'.tr, style: AppType.meta(context)),
              ]),
            ),
          ]),
        ),
        group('sr_aud_teachers'.tr, [
          AppSwitchTile(
              title: 'sr_aud_other_courses'.tr,
              value: value.otherCourses,
              onChanged: can ? (v) => set(value.copyWith(otherCourses: v)) : null),
          AppSwitchTile(
              title: 'sr_aud_phone'.tr,
              subtitle: 'sr_aud_phone_off'.tr,
              value: value.phone,
              onChanged: can ? (v) => set(value.copyWith(phone: v)) : null),
          AppSwitchTile(
              title: 'sr_aud_bio'.tr, value: value.teacherBio, onChanged: can ? (v) => set(value.copyWith(teacherBio: v)) : null),
          AppSwitchTile(
              title: 'sr_aud_achievements'.tr,
              value: value.achievements,
              onChanged: can ? (v) => set(value.copyWith(achievements: v)) : null),
        ]),
        group('sr_aud_classmates'.tr, [
          AppSwitchTile(
              title: 'sr_aud_visible'.tr, value: value.visible, onChanged: can ? (v) => set(value.copyWith(visible: v)) : null),
          if (value.visible) ...[
            AppSwitchTile(
                title: 'sr_aud_other_courses'.tr,
                value: value.classmateCourses,
                onChanged: can ? (v) => set(value.copyWith(classmateCourses: v)) : null),
            AppSwitchTile(
                title: 'sr_aud_bio'.tr,
                value: value.classmateBio,
                onChanged: can ? (v) => set(value.copyWith(classmateBio: v)) : null),
          ],
        ]),
      ]),
    );
  }
}

/// Loads by itself (so the page never waits for it) and saves each change at once; a failed save puts the switch back.
class ProfileAudienceCard extends StatefulWidget {
  const ProfileAudienceCard({super.key, this.api});

  final ApiClient? api;

  @override
  State<ProfileAudienceCard> createState() => _ProfileAudienceCardState();
}

class _ProfileAudienceCardState extends State<ProfileAudienceCard> {
  ProfileAudience? _value;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await ProfileAudienceApi.load(api: widget.api);
      if (mounted) setState(() => _value = v);
    } catch (_) {
      // the card is an extra: a failed load leaves the page as it was
    }
  }

  Future<void> _change(ProfileAudience next) async {
    final before = _value;
    if (before == null || _busy) return;
    setState(() {
      _value = next;
      _busy = true;
    });
    try {
      final kept = await ProfileAudienceApi.save(next, api: widget.api);
      if (!mounted) return;
      setState(() => _value = kept);
      showAppNotice('sr_aud_saved'.tr);
    } catch (e) {
      if (!mounted) return;
      setState(() => _value = before);
      showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _value;
    if (v == null) return const SizedBox.shrink();
    return ParentComponent(
      featureKey: kProfileAudienceFeatureKey,
      child: ProfileAudienceView(value: v, onChanged: _change, busy: _busy),
    );
  }
}
