// lib/features/teachers/centers/centers_page.dart — «بيانات المركز» (/teacher/centers): the centres a teacher gives
// classes at. Create one (his at once), or find one that exists and ask to join it (the admins approve). The main centre
// is the one a new package starts on. Kill switch `teachers.centers`.
//
//   TeacherCentersPage   GET /me/teacher/centers and the actions
//   TeacherCentersView   the list from plain values
//   TeacherCenterCard    one centre: name, place, open hours, my link's state, and what I may do with it
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/teachers/centers/center_form_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/center_search_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorText;

class TeacherCentersPage extends StatefulWidget {
  const TeacherCentersPage({super.key, this.api});

  final CentersApi? api;

  @override
  State<TeacherCentersPage> createState() => _TeacherCentersPageState();
}

class _TeacherCentersPageState extends State<TeacherCentersPage> {
  late final CentersApi _api = widget.api ?? CentersApi();
  List<TeachCenter>? _items;
  String? _error;
  int? _busy;

  @override
  void initState() {
    super.initState();
    if (!teachCentersOff()) unawaited(_load());
  }

  /// A failed refresh keeps the list on screen and says so.
  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final r = await _api.mine();
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (!mounted) return;
      if (_items != null) {
        showAppNotice(teachersErrorText(e), error: true);
        return;
      }
      setState(() => _error = teachersErrorText(e));
    }
  }

  Future<void> _create([String name = '']) async {
    final c = await (name.isEmpty ? showCenterForm(context, api: _api) : showNewCenterNamed(context, name, api: _api));
    if (c != null && mounted) unawaited(_load());
  }

  Future<void> _edit(TeachCenter center) async {
    final c = await showCenterForm(context, center: center, api: _api);
    if (c != null && mounted) unawaited(_load());
  }

  Future<void> _search() async {
    final name = await showCenterSearch(context, api: _api, onJoined: () => unawaited(_load()));
    if (name != null && mounted) await _create(name);
  }

  Future<void> _act(TeachCenter c, Future<void> Function() call) async {
    if (_busy != null) return;
    setState(() => _busy = c.id);
    try {
      await call();
      if (mounted) await _load();
    } catch (e) {
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    }
    if (mounted) setState(() => _busy = null);
  }

  Future<void> _leave(TeachCenter c) async {
    if (!await appConfirm(context, message: 'ctr_leave_q'.tr, danger: true, confirmLabel: 'remove'.tr) || !mounted) return;
    await _act(c, () => _api.leave(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return T2HeroPage(
      pageKey: const ValueKey(kTeachCentersFeature),
      title: 'ctr_title'.tr,
      width: AppWidth.reading,
      onRefresh: _load,
      hero: AppHero(title: 'ctr_title'.tr, subtitle: 'ctr_sub'.tr),
      children: [
        if (items == null)
          AppCard(child: _error == null ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero) : AppErrorState(message: _error, onRetry: _load))
        else
          TeacherCentersView(
            items: items,
            busyId: _busy,
            onCreate: _create,
            onSearch: _search,
            onEdit: _edit,
            onDefault: (c) => _act(c, () => _api.makeDefault(c.id)),
            onLeave: _leave,
          ),
      ],
    );
  }
}

class TeacherCentersView extends StatelessWidget {
  const TeacherCentersView({
    super.key,
    required this.items,
    required this.onCreate,
    required this.onSearch,
    this.onEdit,
    this.onDefault,
    this.onLeave,
    this.busyId,
  });

  final List<TeachCenter> items;
  final VoidCallback onCreate, onSearch;
  final ValueChanged<TeachCenter>? onEdit, onDefault, onLeave;

  /// The centre an action runs on; every card's actions wait for it.
  final int? busyId;

  @override
  Widget build(BuildContext context) {
    final create = AppButton.primary(
      key: const ValueKey('center.create'),
      label: 'ctr_create'.tr,
      icon: Icons.add_rounded,
      expand: true,
      onPressed: onCreate,
    );
    final search = AppButton.secondary(
      key: const ValueKey('center.find'),
      label: 'ctr_search'.tr,
      icon: Icons.search_rounded,
      expand: true,
      onPressed: onSearch,
    );
    final actions = LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < MediaQuery.textScalerOf(context).scale(AppWidth.chip * 2)) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [create, AppSpace.gapXs, search]);
      }
      return Row(children: [Expanded(child: create), AppSpace.gapSm, Expanded(child: search)]);
    });
    if (items.isEmpty) {
      return AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppEmpty(icon: Icons.storefront_outlined, title: 'ctr_empty'.tr, message: 'ctr_sub'.tr),
          AppSpace.gapSm,
          actions,
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(child: actions),
      for (final c in items) ...[
        AppSpace.gapMd,
        TeacherCenterCard(
          key: ValueKey('center.card.${c.id}'),
          center: c,
          busy: busyId == c.id,
          onEdit: busyId != null || onEdit == null ? null : () => onEdit!(c),
          onDefault: busyId != null || onDefault == null ? null : () => onDefault!(c),
          onLeave: busyId != null || onLeave == null ? null : () => onLeave!(c),
        ),
      ],
    ]);
  }
}

class TeacherCenterCard extends StatelessWidget {
  const TeacherCenterCard({super.key, required this.center, this.busy = false, this.onEdit, this.onDefault, this.onLeave});

  final TeachCenter center;
  final bool busy;
  final VoidCallback? onEdit, onDefault, onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = center;
    final rejected = x.status == 'rejected';
    final place = [?x.address, if (x.area != null && !(x.address ?? '').contains(x.area!)) x.area!].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    return AppCard(
      busy: busy,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const AppIconBox(icon: Icons.storefront_outlined),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(x.name, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              if (x.isDefault || x.pending || rejected) ...[
                const SizedBox(height: AppSpace.xxs),
                AppStatusBadge(
                  label: (rejected ? 'ctr_rejected' : x.pending ? 'ctr_pending' : 'ctr_default').tr,
                  tone: rejected ? AppTone.danger : x.pending ? AppTone.warning : AppTone.success,
                  icon: rejected ? Icons.close_rounded : x.pending ? Icons.hourglass_top_rounded : Icons.star_rounded,
                ),
              ],
              if (place.isNotEmpty)
                CenterLine(
                  icon: Icons.place_outlined,
                  child: UserText(place, block: false, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
                ),
              CenterHoursView(hours: x.hours),
              if (rejected && x.reason != null)
                CenterLine(icon: Icons.info_outline_rounded, child: UserText(x.reason!, block: false, style: AppType.label(context))),
              if (x.pending)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: Text('ctr_pending_note'.tr, style: AppType.meta(context)),
                ),
            ]),
          ),
          AppIconButton(key: ValueKey('center.leave.${x.id}'), icon: Icons.delete_outline_rounded, tooltip: 'ctr_leave'.tr, onPressed: onLeave),
        ]),
        if (x.canEdit || (x.approved && !x.isDefault)) ...[
          AppSpace.gapSm,
          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
            if (x.canEdit)
              AppButton.tonal(key: ValueKey('center.edit.${x.id}'), label: 'edit'.tr, icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: onEdit),
            if (x.approved && !x.isDefault)
              AppButton.ghost(
                  key: ValueKey('center.default.${x.id}'), label: 'ctr_make_default'.tr, icon: Icons.star_outline_rounded, size: AppButtonSize.sm, onPressed: onDefault),
          ]),
        ],
      ]),
    );
  }
}
