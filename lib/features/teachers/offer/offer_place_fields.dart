// lib/features/teachers/offer/offer_place_fields.dart — the package form's «وين تكون الحصص؟» (D-2934, D-2935, D-2952):
// at the centre, at the student's home (one-to-one only, when the course offers it) or by agreement, with one calm
// line under the choice; and the centre's address block (prefilled from the teacher profile, editable, the map, and
// «احفظه كعنوان مركزي» when the profile has none). Plain values: the form owns the controller and the draft.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/map_picker/maps_config.dart' show MapsConfig;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show kPackageLockedOpacity;

/// Home visits are switched off (kill switch `courses.home_visits`): no package offers the student's home.
bool packageHomeVisitsOff() => AppConfig.disableList.contains('courses.home_visits');

/// The places a package of [groupType] may use on a course offering [coursePlaces] (center | home): a group meets
/// at the centre (when offered) or by agreement; one-to-one adds the student's home when the course offers it and
/// home visits are on ([homeVisits], default: the kill switch, read at build time).
List<String> packagePlaceChoices(String? groupType, List<String> coursePlaces, {bool? homeVisits}) => [
      if (coursePlaces.contains('center')) 'center',
      if (groupType == 'individual' && coursePlaces.contains('home') && (homeVisits ?? !packageHomeVisitsOff())) 'home',
      'agreed',
    ];

class PackagePlaceQuestion extends StatelessWidget {
  const PackagePlaceQuestion({super.key, required this.choices, required this.value, required this.onChanged, this.locked = false, this.error});

  /// center | home | agreed, in that order ([packagePlaceChoices]).
  final List<String> choices;
  final String? value;
  final ValueChanged<String> onChanged;
  final bool locked;
  final String? error;

  static IconData _icon(String p) => switch (p) {
        'center' => Icons.storefront_outlined,
        'home' => Icons.home_outlined,
        _ => Icons.handshake_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final note = switch (value) {
      'agreed' => 'pko_place_agreed_note'.tr,
      'home' => 'pko_place_home_note'.tr,
      _ => null,
    };
    return TeaLabeled(
      'pko_place_q'.tr,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Opacity(
          opacity: locked ? kPackageLockedOpacity : 1,
          child: LayoutBuilder(builder: (context, box) {
            // a phone stacks them: the glyph sits beside the words there (a third of the height)
            final stacked = box.maxWidth < 180 * 2 + AppSpace.sm;
            return TeaGrid(min: 180, columns: 3, children: [
              for (final p in choices)
                TeaOption(
                  // the agreed option keeps its older key (tests and the help tour point at it)
                  key: ValueKey('package.place.${p == 'agreed' ? 'agree' : p}'),
                  icon: _icon(p),
                  title: 'pko_place_$p'.tr,
                  hint: 'pko_place_${p}_sub'.tr,
                  inline: stacked,
                  selected: value == p,
                  onTap: locked ? () {} : () => onChanged(p),
                ),
            ]);
          }),
        ),
        if (note != null) ...[
          const SizedBox(height: AppSpace.xs),
          AppInfoRow(value == 'home' ? Icons.home_outlined : Icons.chat_bubble_outline_rounded, note, key: const ValueKey('package.place.note')),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(error!, key: const ValueKey('package.error.place'), style: AppType.meta(context).copyWith(color: c.danger)),
          ),
      ]),
      required: true,
    );
  }
}

/// The centre's address: [area] (the area picker, or nothing), the address field with the map, the line saying it
/// came from the profile, and the "save it as my centre address" switch when the profile has none ([canSave]).
class PackageCenterAddress extends StatelessWidget {
  const PackageCenterAddress({
    super.key,
    required this.controller,
    required this.onChanged,
    this.area,
    this.fromProfile = false,
    this.source,
    this.canSave = false,
    this.save = false,
    this.onSave,
    this.onMap,
    this.error,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Widget? area;

  /// The address is the teacher profile's (unchanged).
  final bool fromProfile;

  /// Where the unchanged prefill came from (the server's `source`): card / profile = «من ملفك», package = «من آخر
  /// باقة لك»; null = typed here (or changed). Wins over [fromProfile].
  final String? source;

  /// The profile has no centre address (the server's `can_save`): offer to save this one there.
  final bool canSave, save;

  String get _helper => switch (source ?? (fromProfile ? 'card' : null)) {
        'card' || 'profile' => 'pko_center_from_profile'.tr,
        'package' => 'pko_r2_center_from_package'.tr,
        _ => 'pko_address_private'.tr,
      };
  final ValueChanged<bool>? onSave;

  /// Opens the map picker (null = no map button).
  final VoidCallback? onMap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ListenableBuilder(
        listenable: MapsConfig.instance,
        builder: (context, _) => AppField(
          key: const ValueKey('package.location'),
          controller: controller,
          label: 'pko_center_address'.tr,
          hint: 'pko_center_address_hint'.tr,
          helper: _helper,
          icon: Icons.place_rounded,
          maxLength: 300,
          required: true,
          errorText: error,
          suffix: onMap != null && MapsConfig.instance.available
              ? IconButton(
                  key: const ValueKey('package.location.map'),
                  tooltip: 'pkg_pick_on_map'.tr,
                  constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
                  onPressed: onMap,
                  icon: Icon(Icons.map_outlined, size: AppIconSize.md, color: c.primary),
                )
              : null,
          onChanged: onChanged,
        ),
      ),
      if (area != null) ...[const SizedBox(height: AppSpace.sm), area!],
      if (canSave) ...[
        const SizedBox(height: AppSpace.xs),
        AppSwitchTile(
          key: const ValueKey('package.save_center'),
          icon: Icons.bookmark_add_outlined,
          title: 'pko_save_center'.tr,
          subtitle: 'pko_save_center_sub'.tr,
          value: save,
          onChanged: onSave,
        ),
      ],
    ]);
  }
}
