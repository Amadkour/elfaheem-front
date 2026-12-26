/// features/teacher/device_requests/teacher_device_requests_screen.dart
/// Teacher reviews device-switch requests: buttons or drag the card
/// (approve one way, reject the other).
///
/// Open from the teacher dashboard:
///   Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherDeviceRequestsScreen()));
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/utils/widget/swipe_request_card.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_students_logic.dart' show agoText;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart' show T2bHeroFigures;

class TeacherDeviceRequestsScreen extends StatefulWidget {
  const TeacherDeviceRequestsScreen({super.key});

  @override
  State<TeacherDeviceRequestsScreen> createState() =>
      _TeacherDeviceRequestsScreenState();
}

class _TeacherDeviceRequestsScreenState
    extends State<TeacherDeviceRequestsScreen> {
  @override
  void initState() {
    super.initState();
    // Shared singleton provider: loads only if the dashboard hasn't already.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TeacherDeviceRequestsProvider>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) => const _View();
}

class _View extends StatelessWidget {
  const _View();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TeacherDeviceRequestsProvider>();
    final c = context.colors;
    // Not loaded yet: loader, or error + retry if the first load failed.
    final failedFirstLoad = !p.hasLoaded && !p.isLoading && p.errorMessage != null;
    final title = 'device_switch_requests'.tr;

    final List<Widget> body;
    if (!p.hasLoaded && !failedFirstLoad) {
      body = [const AppListSkeleton()];
    } else if (failedFirstLoad) {
      body = [
        AppCard(
          child: RequestStateView(
            icon: Icons.error_outline_rounded,
            color: c.danger,
            message: p.errorMessage ?? 'failed_to_load'.tr,
            actionLabel: 'retry'.tr,
            onAction: p.load,
          ),
        ),
      ];
    } else {
      body = [
        // the one rule of the page, once, above the requests (it was repeated on every card)
        _LimitNote(key: const ValueKey('device_requests.limit_note')),
        if (p.items.isEmpty)
          AppCard(child: AppEmpty(icon: Icons.phonelink_rounded, title: 'no_pending_requests'.tr))
        else ...[
          _Cards(items: p.items),
          // the swipe is the app's own shortcut: named once, under the requests
          SwipeHintBanner(key: const ValueKey('device_requests.hint'), count: p.items.length),
        ],
      ];
    }

    return T2HeroPage(
      pageKey: const ValueKey('device_requests'),
      title: title,
      onRefresh: p.load,
      hero: AppHero(
        title: title,
        subtitle: 'left_dev_sub'.tr,
        // a count the server does not send draws nothing
        bottom: p.hasLoaded
            ? T2bHeroFigures(columns: 4, stats: [
                AppHeroStat(value: appNumber(p.pendingCount), label: 't2_dev_waiting'.tr),
                if (p.approvedMonth != null) AppHeroStat(value: appNumber(p.approvedMonth!), label: 'left_dev_approved'.tr),
                if (p.rejectedMonth != null) AppHeroStat(value: appNumber(p.rejectedMonth!), label: 'left_dev_rejected'.tr),
              ])
            : null,
      ),
      children: body,
    );
  }
}

/// "You can approve one request per student a month": the info tint (the reference's lilac note).
class _LimitNote extends StatelessWidget {
  const _LimitNote({super.key});

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: set.tint,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: Color.lerp(set.tint, set.a, .3)!, width: AppBorder.strong),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: set.ink),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text('device_monthly_limit_note'.tr, style: AppType.body(context).copyWith(color: set.ink))),
      ]),
    );
  }
}

/// The requests: two columns from 900 px (Tea2Account), one under the other below.
class _Cards extends StatelessWidget {
  const _Cards({required this.items});

  final List<DeviceSwitchItem> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        Widget column(Iterable<DeviceSwitchItem> list) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final x in list) _Card(key: ValueKey(x.id), item: x)]);
        if (box.maxWidth < 900) return column(items);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: column([for (final (i, x) in items.indexed) if (i.isEven) x])),
          const SizedBox(width: AppSpace.md),
          Expanded(child: column([for (final (i, x) in items.indexed) if (i.isOdd) x])),
        ]);
      });
}

class _Card extends StatefulWidget {
  final DeviceSwitchItem item;

  const _Card({super.key, required this.item});

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  DeviceSwitchItem get item => widget.item;

  /// Reject was pressed: the reason is written on the card (a swipe asks for it in a dialog).
  bool _rejecting = false;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static List<String> get _quickReasons => [
    'device_reason_monthly_limit'.tr,
    'device_reason_unknown_device'.tr,
  ];

  Future<bool> _approve(BuildContext context) async {
    final p = context.read<TeacherDeviceRequestsProvider>();

    final ok = await p.approve(item.id);
    showAppNotice(
      ok ? 'device_request_approved'.tr : (p.errorMessage ?? 'device_approve_failed'.tr),
      error: !ok,
    );
    return ok;
  }

  Future<bool> _reject(BuildContext context) async {
    final p = context.read<TeacherDeviceRequestsProvider>();

    final reason = _rejecting
        ? _reason.text.trim()
        : await showReasonDialog(
            context,
            title: 'rejection_reason_title'.tr,
            hint: 'optional'.tr,
            requireReason: false,
            quickReasons: _quickReasons,
          );
    if (reason == null) return false; // cancelled → card springs back

    final ok = await p.reject(item.id, reason);
    showAppNotice(
      ok ? 'request_rejected'.tr : (p.errorMessage ?? 'request_reject_failed'.tr),
      error: !ok,
    );
    return ok;
  }

  /// "1 h ago" when the server sent the request's time.
  String? _when() {
    final at = DateTime.tryParse(item.createdAt ?? '');
    return at == null ? null : agoText(at.toUtc(), DateTime.now().toUtc());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SwipeRequestCard(
      itemId: item.id,
      approveLabel: 'request_approve'.tr,
      onApprove: () => _approve(context),
      onReject: () => _reject(context),
      onRemoved: () =>
          context.read<TeacherDeviceRequestsProvider>().removeItem(item.id),
      builder: (context, ctl) => RequestCardShell(
        busy: ctl.busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header: student + course chip ──
            Row(
              children: [
                RequestAvatar(name: item.studentName),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // the name, and when it was sent at the end (Tea2Account devices)
                      Row(children: [
                        Expanded(
                          child: Text(
                            item.studentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyStrong(context),
                          ),
                        ),
                        if (_when() != null) ...[
                          const SizedBox(width: AppSpace.xs),
                          Text(_when()!, style: AppType.meta(context)),
                        ],
                      ]),
                      if (item.studentLevel != null) Text(item.studentLevel!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            DeviceChangePath(from: item.oldDeviceName, to: item.newDeviceName ?? 'unknown_value'.tr),
            if (item.note != null) ...[
              const SizedBox(height: AppSpace.sm),
              Text(item.note!, style: AppType.body(context).copyWith(color: c.textMedium)),
            ],
            const SizedBox(height: AppSpace.xs),
            // the student and the course open their detail where the server allows it (D-290)
            Wrap(spacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (item.courseId != null)
                EntityGuardedChip(EntityRef(EntityKind.course, item.courseId!, label: item.courseName ?? ''))
              else if (item.courseName != null)
                Text('left_dev_course'.tr.replaceAll('{name}', item.courseName!), style: AppType.meta(context)),
              if (item.studentId != null)
                EntityGuardedChip(EntityRef(EntityKind.student, item.studentId!, label: 'left_dev_student'.tr)),
            ]),
            if (item.studentPhone?.isNotEmpty ?? false) ...[
              const SizedBox(height: AppSpace.xs),
              RequestInfoRow(
                icon: Icons.phone_outlined,
                label: 'student_phone_label'.tr,
                value: item.studentPhone!,
                phone: true,
                copyable: true,
              ),
            ],
            const SizedBox(height: AppSpace.sm),
            if (_rejecting) ...[
              AppField(
                key: const ValueKey('device_requests.reason'),
                controller: _reason,
                label: 'left_dev_reason'.tr,
              ),
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
                for (final q in _quickReasons)
                  AppChip(label: q, selected: _reason.text.trim() == q, onTap: () => setState(() => _reason.text = q)),
              ]),
              const SizedBox(height: AppSpace.sm),
              Row(children: [
                Expanded(
                  child: AppButton.danger(
                    key: const ValueKey('device_requests.reject.confirm'),
                    dangerOutline: true,
                    expand: true,
                    busy: ctl.busy,
                    onPressed: ctl.reject,
                    label: 'left_dev_reject_confirm'.tr,
                  ),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: AppButton.secondary(
                    expand: true,
                    onPressed: ctl.busy ? null : () => setState(() => _rejecting = false),
                    label: 'left_dev_reject_back'.tr,
                  ),
                ),
              ]),
            ] else
              RequestActionButtons(
                key: const ValueKey('device_requests.actions'),
                ctl: SwipeCardController(busy: ctl.busy, approve: ctl.approve, reject: () async => setState(() => _rejecting = true)),
                approveLabel: 'request_approve'.tr,
              ),
          ],
        ),
      ),
    );
  }
}

/// "iPhone 12 to iPhone 15" in a well (Tea2Account `.dv-path`): the old device only when the server knows it.
class DeviceChangePath extends StatelessWidget {
  const DeviceChangePath({super.key, this.from, required this.to});

  final String? from;
  final String to;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget device(String name, KitTone? tone, {String? label}) => Row(mainAxisSize: MainAxisSize.min, children: [
          tone == null
              ? Container(
                  width: AppDashSize.glyph,
                  height: AppDashSize.glyph,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.control)),
                  child: KitLineIcon('phone', size: AppIconSize.md, color: c.textMedium),
                )
              : AppIconBox(glyph: 'phone', tone: tone),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (label != null) Text(label, style: AppType.meta(context)),
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            ]),
          ),
        ]);
    final old = from;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: old == null
          ? device(to, AppAreaScope.of(context).tone, label: 'new_device'.tr)
          : Semantics(
              label: 'left_dev_path'.tr.replaceAll('{from}', old).replaceAll('{to}', to),
              excludeSemantics: true,
              child: Row(children: [
                Flexible(child: device(old, null)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                  child: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: AppAreaScope.of(context).ink),
                ),
                Flexible(child: device(to, AppAreaScope.of(context).tone)),
              ]),
            ),
    );
  }
}
