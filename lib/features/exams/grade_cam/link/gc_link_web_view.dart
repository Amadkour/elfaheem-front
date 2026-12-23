// Grade Cam phone link (D-2866): what the web page draws. Plain values in, callbacks out (the layout harness pumps
// every state: test/ui/gc_link_layout_test.dart).
//   GcLinkStartCard   the Grade Cam home's primary card on a computer: «استخدم كاميرا هاتفك»
//   GcLinkResumeCard  a linked session that is still open (the web home: back to its live sheet; the phone's home:
//                     «جلسة مفتوحة على حاسوبك», open the camera)
//   GcLinkWebView     the live sheet: the covers as they arrive (the newest flashes), a status rail (waiting for the
//                     phone · connected · scanning · connection lost), the QR for a phone that missed the prompt, the
//                     last read cover, Finish and export
//   GcLinkBlockedView one sentence and one action for each reason the link cannot run
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:qr_flutter/qr_flutter.dart';

import '../grade_cam_session.dart' show GcCoverStatus;
import '../ui/gc_common.dart';
import 'gc_link_controller.dart' show GcLinkPhase;

/// One row of the live sheet.
class GcLinkRow {
  const GcLinkRow({required this.id, required this.seq, this.seat, this.written, this.coursework, this.total, required this.status, this.flash = false});
  final String id;
  final int seq;
  final String? seat;
  final num? written, coursework, total;
  final GcCoverStatus status;

  /// Just arrived from the phone (or fixed there): drawn highlighted for a moment.
  final bool flash;
}

/// Why the link cannot run.
enum GcLinkBlock {
  /// `exam.grade_cam.phone_link` is off (the server said so, or the switch list).
  featureOff,

  /// The server does not have the link yet (an older deploy).
  notReady,

  /// Another browser tab took the session.
  otherTab,

  /// The session is no longer on the server.
  gone,

  /// The link ended after two hours without a change.
  idle,
}

// ------------------------------------------------------------------------------------------------ home cards

class GcLinkStartCard extends StatelessWidget {
  const GcLinkStartCard({super.key, required this.onStart});
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('gc.link.start'),
      highlight: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.phonelink_rounded, size: AppIconSize.xl, color: c.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text('gc_link_use_your_phone_camera'.tr, style: AppType.section(context).copyWith(color: c.textDark))),
        ]),
        AppSpace.gapXs,
        Text('gc_link_start_card_line'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        AppButton.primary(
          key: const ValueKey('gc.link.start.go'),
          label: 'gc_link_start_with_the_phone'.tr,
          icon: Icons.qr_code_scanner_rounded,
          size: AppButtonSize.lg,
          expand: true,
          onPressed: onStart,
        ),
      ]),
    );
  }
}

class GcLinkResumeCard extends StatelessWidget {
  const GcLinkResumeCard({super.key, required this.title, required this.covers, required this.onPhone, required this.onOpen});
  final String title;
  final int covers;

  /// True on the phone («جلسة مفتوحة على حاسوبك», opens the camera); false on the web (back to the live sheet).
  final bool onPhone;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('gc.link.resume'),
      highlight: onPhone,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(onPhone ? Icons.computer_rounded : Icons.phonelink_rounded, size: AppIconSize.lg, color: c.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(onPhone ? 'gc_link_session_open_on_your_computer'.tr : 'gc_link_session_linked_to_your_phone'.tr,
                style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
          ),
        ]),
        AppSpace.gapXs,
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
        Text(gcCounterText(covers, covers, 0), style: AppType.meta(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        AppButton.primary(
          key: const ValueKey('gc.link.resume.go'),
          label: onPhone ? 'gc_link_open_the_camera'.tr : 'gc_link_back_to_the_live_sheet'.tr,
          icon: onPhone ? Icons.photo_camera_outlined : Icons.table_rows_rounded,
          size: AppButtonSize.lg,
          expand: true,
          onPressed: onOpen,
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------------------------------------ the live sheet

/// The words and the tone of a phase.
({String title, String line, AppTone tone, IconData icon}) gcLinkPhaseText(GcLinkPhase p) => switch (p) {
      GcLinkPhase.starting => (title: 'gc_link_getting_ready'.tr, line: 'gc_link_getting_ready_line'.tr, tone: AppTone.neutral, icon: Icons.hourglass_top_rounded),
      GcLinkPhase.waiting => (title: 'gc_link_waiting_for_the_phone'.tr, line: 'gc_link_waiting_line'.tr, tone: AppTone.info, icon: Icons.phonelink_ring_rounded),
      GcLinkPhase.connected => (title: 'gc_link_phone_connected'.tr, line: 'gc_link_connected_line'.tr, tone: AppTone.success, icon: Icons.phonelink_rounded),
      GcLinkPhase.scanning => (title: 'gc_link_phone_scanning'.tr, line: 'gc_link_scanning_line'.tr, tone: AppTone.success, icon: Icons.document_scanner_rounded),
      GcLinkPhase.lost => (title: 'gc_link_phone_offline'.tr, line: 'gc_link_phone_offline_line'.tr, tone: AppTone.warning, icon: Icons.signal_wifi_connected_no_internet_4_rounded),
      GcLinkPhase.closed => (title: 'gc_link_phone_closed'.tr, line: 'gc_link_phone_closed_line'.tr, tone: AppTone.neutral, icon: Icons.phonelink_off_rounded),
      GcLinkPhase.unknown => (title: 'gc_link_phone_state_unknown'.tr, line: 'gc_link_phone_state_unknown_line'.tr, tone: AppTone.neutral, icon: Icons.help_outline_rounded),
    };

class GcLinkWebView extends StatelessWidget {
  const GcLinkWebView({
    super.key,
    required this.title,
    required this.phase,
    required this.qrUrl,
    required this.rows,
    this.qrPrimary = false,
    this.offline = false,
    this.unsent = 0,
    this.lastRow,
    required this.clean,
    required this.review,
    required this.onOpenCover,
    required this.onFinish,
    this.onAskAgain,
  });

  final String title;
  final GcLinkPhase phase;

  /// The app link the phone opens (QR + copy).
  final String qrUrl;

  /// Newest first.
  final List<GcLinkRow> rows;

  /// No phone answered: the QR is the main action, the prompt line goes under it.
  final bool qrPrimary;

  /// This computer has no network (a banner; the server keeps every cover the phone sends).
  final bool offline;

  /// Changes made here and not on the server yet.
  final int unsent;
  final GcLinkRow? lastRow;
  final int clean, review;
  final ValueChanged<String> onOpenCover;
  final VoidCallback onFinish;

  /// Sends the prompt to the phone again.
  final VoidCallback? onAskAgain;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= Breakpoints.desktop;
      final rail = _rail(context);
      final table = _GcLinkTable(rows: rows, onOpen: onOpenCover, compact: box.maxWidth < Breakpoints.mobile);
      final banner = offline
          ? Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.xs),
              child: AppBanner(
                key: const ValueKey('gc.link.offline'),
                icon: Icons.cloud_off_rounded,
                text: unsent > 0 ? '${'gc_link_this_computer_is_offline'.tr} ${'gc_link_unsent_changes'.tr.replaceAll('{n}', appNumber(unsent))}' : 'gc_link_this_computer_is_offline'.tr,
                color: context.colors.warning,
              ),
            )
          : null;
      if (wide) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ?banner,
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: table),
              const SizedBox(width: AppSpace.md),
              Expanded(flex: 2, child: SingleChildScrollView(child: rail)),
            ]),
          ),
        ]);
      }
      return CustomScrollView(slivers: [
        if (banner != null) SliverToBoxAdapter(child: banner),
        SliverToBoxAdapter(child: rail),
        const SliverToBoxAdapter(child: AppSpace.gapMd),
        _GcLinkTable.sliver(context, rows: rows, onOpen: onOpenCover, compact: box.maxWidth < Breakpoints.mobile),
      ]);
    });
  }

  Widget _rail(BuildContext context) {
    final c = context.colors;
    final p = gcLinkPhaseText(phase);
    final needsPhone = phase == GcLinkPhase.waiting || phase == GcLinkPhase.closed || phase == GcLinkPhase.unknown || phase == GcLinkPhase.starting;
    final status = AppCard(
      key: const ValueKey('gc.link.status'),
      highlight: phase == GcLinkPhase.scanning || phase == GcLinkPhase.connected,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        AppSpace.gapXs,
        Row(children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.xs),
            decoration: BoxDecoration(color: appToneTint(context, p.tone), borderRadius: AppRadius.cardAll),
            child: Icon(p.icon, size: AppIconSize.lg, color: appToneInk(context, p.tone)),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(p.title, key: ValueKey('gc.link.phase.${phase.name}'), style: AppType.section(context).copyWith(color: c.textDark))),
        ]),
        AppSpace.gapXs,
        Text(p.line, style: AppType.body(context).copyWith(color: c.textMedium)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: gcCounterText(rows.length, clean, review), tone: AppTone.neutral),
          if (unsent > 0) AppStatusBadge(label: 'gc_link_unsent_changes'.tr.replaceAll('{n}', appNumber(unsent)), tone: AppTone.warning, icon: Icons.schedule_rounded),
        ]),
        if (needsPhone && !qrPrimary && onAskAgain != null) ...[
          AppSpace.gapSm,
          AppButton.secondary(key: const ValueKey('gc.link.ask'), label: 'gc_link_ask_the_phone_again'.tr, icon: Icons.notifications_active_outlined, expand: true, onPressed: onAskAgain),
        ],
      ]),
    );
    final qr = _GcLinkQrCard(url: qrUrl, primary: qrPrimary, onAskAgain: qrPrimary ? onAskAgain : null);
    final last = lastRow;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (qrPrimary && needsPhone) ...[qr, AppSpace.gapSm, status] else status,
      if (last != null) ...[
        AppSpace.gapSm,
        AppSectionTitle('gc_link_last_read_cover'.tr),
        _GcLinkLastCard(row: last, onOpen: () => onOpenCover(last.id)),
      ],
      if (!qrPrimary && needsPhone) ...[AppSpace.gapSm, qr],
      AppSpace.gapMd,
      AppButton.primary(
        key: const ValueKey('gc.link.finish'),
        label: 'gc_screens_finish_and_export'.tr,
        icon: Icons.flag_outlined,
        size: AppButtonSize.lg,
        expand: true,
        onPressed: onFinish,
      ),
    ]);
  }
}

class _GcLinkQrCard extends StatelessWidget {
  const _GcLinkQrCard({required this.url, required this.primary, this.onAskAgain});
  final String url;
  final bool primary;
  final VoidCallback? onAskAgain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: ValueKey(primary ? 'gc.link.qr.primary' : 'gc.link.qr'),
      highlight: primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(primary ? 'gc_link_scan_this_code_with_your_phone'.tr : 'gc_link_no_prompt_on_the_phone'.tr,
            style: (primary ? AppType.section(context) : AppType.bodyStrong(context)).copyWith(color: c.textDark)),
        AppSpace.gapSm,
        Center(
          child: Container(
            decoration: BoxDecoration(color: c.onHero, borderRadius: AppRadius.cardAll),
            padding: const EdgeInsets.all(AppSpace.xs),
            child: QrImageView(key: const ValueKey('gc.link.qr.image'), data: url, size: AppDashSize.ring * (primary ? 2.4 : 1.8), gapless: true),
          ),
        ),
        AppSpace.gapSm,
        Text('gc_link_qr_line'.tr, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(color: c.textMedium)),
        if (onAskAgain != null) ...[
          AppSpace.gapSm,
          AppButton.ghost(key: const ValueKey('gc.link.ask'), label: 'gc_link_ask_the_phone_again'.tr, icon: Icons.notifications_active_outlined, expand: true, onPressed: onAskAgain),
        ],
      ]),
    );
  }
}

class _GcLinkLastCard extends StatelessWidget {
  const _GcLinkLastCard({required this.row, required this.onOpen});
  final GcLinkRow row;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('gc.link.last'),
      onTap: () async => onOpen(),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${'gc_camera_chrome_seat'.tr} ${row.seat == null ? '—' : appDigits(row.seat!)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            Text(_marks(row), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Text(gcMark(row.total), style: AppType.figure(context).copyWith(color: c.textDark)),
      ]),
    );
  }
}

String _marks(GcLinkRow r) {
  final sep = 'gc_camera_chrome_text'.tr;
  return '${'gc_covers_list_written'.tr} ${gcMark(r.written)}$sep${'gc_covers_list_work'.tr} ${gcMark(r.coursework)}';
}

class _GcLinkTable extends StatelessWidget {
  const _GcLinkTable({required this.rows, required this.onOpen, required this.compact});
  final List<GcLinkRow> rows;
  final ValueChanged<String> onOpen;
  final bool compact;

  static Widget _empty(BuildContext context) => AppEmpty(
        key: const ValueKey('gc.link.empty'),
        icon: Icons.document_scanner_outlined,
        title: 'gc_link_no_covers_yet'.tr,
        message: 'gc_link_no_covers_yet_line'.tr,
      );

  static Widget sliver(BuildContext context, {required List<GcLinkRow> rows, required ValueChanged<String> onOpen, required bool compact}) {
    if (rows.isEmpty) return SliverToBoxAdapter(child: _empty(context));
    return SliverList.builder(
      itemCount: rows.length + 1,
      itemBuilder: (context, i) => i == 0 ? _GcLinkHead(compact: compact) : _GcLinkRowTile(row: rows[i - 1], compact: compact, onOpen: onOpen),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return SingleChildScrollView(child: _empty(context));
    return ListView.builder(
      itemCount: rows.length + 1,
      itemBuilder: (context, i) => i == 0 ? _GcLinkHead(compact: compact) : _GcLinkRowTile(row: rows[i - 1], compact: compact, onOpen: onOpen),
    );
  }
}

class _GcLinkHead extends StatelessWidget {
  const _GcLinkHead({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final st = AppType.meta(context).copyWith(color: context.colors.textMedium);
    if (compact) return Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Text('gc_link_live_sheet'.tr, style: st));
    Widget cell(String t, int flex) => Expanded(flex: flex, child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: st));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      child: Row(children: [
        cell('#', 1),
        cell('gc_camera_chrome_seat'.tr, 3),
        cell('gc_covers_list_written'.tr, 2),
        cell('gc_covers_list_work'.tr, 2),
        cell('gc_covers_list_total'.tr, 2),
        cell('gc_link_status'.tr, 3),
      ]),
    );
  }
}

class _GcLinkRowTile extends StatelessWidget {
  const _GcLinkRowTile({required this.row, required this.compact, required this.onOpen});
  final GcLinkRow row;
  final bool compact;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = AppMotion.of(context);
    final body = AppType.row(context).copyWith(color: c.textDark);
    Widget content;
    if (compact) {
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('${appNumber(row.seq)}${'gc_camera_chrome_text'.tr}${'gc_camera_chrome_seat'.tr} ${row.seat == null ? '—' : appDigits(row.seat!)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: body),
          ),
          Flexible(child: GcStatusChip(row.status)),
        ]),
        Text('${_marks(row)}${'gc_camera_chrome_text'.tr}${'gc_covers_list_total'.tr} ${gcMark(row.total)}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ]);
    } else {
      Widget cell(String t, int flex) => Expanded(flex: flex, child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: body));
      content = Row(children: [
        cell(appNumber(row.seq), 1),
        cell(row.seat == null ? '—' : appDigits(row.seat!), 3),
        cell(gcMark(row.written), 2),
        cell(gcMark(row.coursework), 2),
        cell(gcMark(row.total), 2),
        Expanded(flex: 3, child: Align(alignment: AlignmentDirectional.centerStart, child: GcStatusChip(row.status))),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('gc.link.row.${row.id}'),
          borderRadius: AppRadius.cardAll,
          onTap: () => onOpen(row.id),
          child: AnimatedContainer(
            duration: m.slow,
            curve: AppMotion.curve,
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              color: row.flash ? appToneTint(context, AppTone.success) : c.cardBg,
              borderRadius: AppRadius.cardAll,
              border: Border.all(color: row.flash ? appToneInk(context, AppTone.success) : c.divider, width: AppBorder.hairline),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------ blocked

class GcLinkBlockedView extends StatelessWidget {
  const GcLinkBlockedView({super.key, required this.block, required this.onAction});
  final GcLinkBlock block;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final (icon, title, line, action) = switch (block) {
      GcLinkBlock.featureOff => (Icons.lock_outline_rounded, 'gc_link_switched_off'.tr, 'gc_link_switched_off_line'.tr, 'gc_link_back'.tr),
      GcLinkBlock.notReady => (Icons.update_rounded, 'gc_link_not_ready'.tr, 'gc_link_not_ready_line'.tr, 'gc_link_back'.tr),
      GcLinkBlock.otherTab => (Icons.tab_rounded, 'gc_link_open_in_another_tab'.tr, 'gc_link_open_in_another_tab_line'.tr, 'gc_link_use_it_here'.tr),
      GcLinkBlock.gone => (Icons.layers_clear_outlined, 'gc_link_session_gone'.tr, 'gc_link_session_gone_line'.tr, 'gc_link_back'.tr),
      GcLinkBlock.idle => (Icons.bedtime_outlined, 'gc_link_link_ended'.tr, 'gc_link_link_ended_line'.tr, 'gc_link_link_again'.tr),
    };
    return AppEmpty(key: ValueKey('gc.link.blocked.${block.name}'), icon: icon, title: title, message: line, actionLabel: action, onAction: onAction);
  }
}
