// The paper stage of the exam workspace (T13), as plain-values widgets (nothing here reads a provider or a platform
// object, so the layout harness tests them directly):
//
//   PaperNowCard(spec:, onPrint:, onScan:)            the now card of the three sub-states (not printed · printed
//                                                      before the date · after the date)
//   PaperRosterView(rows:, onSetSeat:, onOpen:)       the three counts and the roster: seat, version, scanned or not,
//                                                      «حدّد رقمًا» for a missing seat number
//   PaperSideCard(onPrint:, onStudio:, onMail:, onOffline:, printLine:)   the card «الطباعة والتسليم»
//   PaperNoPauseNote()                                 the quiet note that a paper exam has no pause / extend
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_roster.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

class PaperNowCard extends StatelessWidget {
  const PaperNowCard({super.key, required this.spec, this.onPrint, this.onScan});
  final PaperNowSpec spec;
  final VoidCallback? onPrint, onScan;

  @override
  Widget build(BuildContext context) {
    final notPrinted = spec.kind == PaperNowKind.notPrinted;
    return ExamNowCard(
      title: spec.title,
      line: spec.line,
      icon: notPrinted ? Icons.print_outlined : Icons.photo_camera_outlined,
      primaryLabel: xw(notPrinted ? 'xw_p7_paper_print_cta' : 'xw_p7_paper_scan_cta'),
      primaryIcon: notPrinted ? Icons.print_outlined : Icons.photo_camera_outlined,
      onPrimary: notPrinted ? onPrint : onScan,
      // printed outside the app: the photos may come without the app ever printing
      secondaryLabel: notPrinted ? xw('xw_p7_paper_scan_cta') : null,
      secondaryIcon: notPrinted ? Icons.photo_camera_outlined : null,
      onSecondary: notPrinted ? onScan : null,
    );
  }
}

class PaperRosterView extends StatelessWidget {
  const PaperRosterView({super.key, required this.rows, this.onSetSeat, this.onOpen});
  final List<PaperRosterRow> rows;
  final void Function(PaperRosterRow row)? onSetSeat;
  final void Function(PaperRosterRow row)? onOpen;

  @override
  Widget build(BuildContext context) {
    final counts = PaperRosterCounts.of(rows);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExamKpiRow(items: [
        ExamKpi(xw('xw_p7_kpi_named'), appDigits('${counts.named}')),
        ExamKpi(xw('xw_p7_kpi_scanned'), appDigits('${counts.scanned}')),
        ExamKpi(xw('xw_p7_kpi_noseat'), appDigits('${counts.noSeat}')),
      ]),
      const SizedBox(height: AppSpace.md),
      if (rows.isEmpty)
        AppEmpty(icon: Icons.groups_2_outlined, title: xw('xw_p7_roster_empty'))
      else
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 0, thickness: AppBorder.hairline, color: context.colors.divider),
              _RosterRow(row: rows[i], onSetSeat: onSetSeat == null ? null : () => onSetSeat!(rows[i]), onOpen: onOpen == null || rows[i].attemptId == null ? null : () => onOpen!(rows[i])),
            ],
          ]),
        ),
    ]);
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.row, this.onSetSeat, this.onOpen});
  final PaperRosterRow row;
  final VoidCallback? onSetSeat, onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final meta = [
      row.needsSeat ? xw('xw_p7_row_noseat') : xwFill('xw_p7_row_seat', {'n': appDigits(row.seat!)}),
      if (row.version != null && row.version!.isNotEmpty) xwFill('xw_p7_row_version', {'v': row.version!}),
    ].join(' · ');
    final initial = row.name.trim().isEmpty ? '' : row.name.trim().characters.first;
    final tone = row.needsSeat ? kit.primaryTone : (row.scanned ? kit.ok : null);
    final trailing = row.needsSeat && onSetSeat != null
        ? AppChip(key: ValueKey('paper.seat.${row.studentId}'), label: xw('xw_p7_row_set_seat'), onTap: () async => onSetSeat!())
        : _Pill(label: xw(row.scanned ? 'xw_p7_row_scanned' : 'xw_p7_row_not_scanned'), tint: tone?.tint ?? c.divider, ink: tone?.ink ?? c.textMedium);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
    ]);
    final avatar = CircleAvatar(
      radius: AppIconSize.lg,
      backgroundColor: kit.warmTone.tint,
      child: Text(initial, style: AppType.bodyStrong(context).copyWith(color: kit.warmTone.ink)),
    );
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        // a narrow card puts the status under the name instead of squeezing both
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth < (AppWidth.chip + AppTouch.min * 2.5) * MediaQuery.textScalerOf(context).scale(1)
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  avatar,
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: AppSpace.xs), trailing])),
                ])
              : Row(children: [avatar, const SizedBox(width: AppSpace.sm), Expanded(child: text), const SizedBox(width: AppSpace.xs), trailing]),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.tint, required this.ink});
  final String label;
  final Color tint, ink;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label, style: AppType.meta(context).copyWith(color: ink)),
      );
}

class PaperSideCard extends StatelessWidget {
  const PaperSideCard({super.key, this.onPrint, this.onStudio, this.onMail, this.onOffline, this.printLine});
  final VoidCallback? onPrint, onStudio, onMail, onOffline;

  /// Under «اطبع…»: the versions and the design, e.g. «نسختان (أ، ب) · كلاسيكي».
  final String? printLine;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final rows = <Widget>[
      if (onPrint != null) _SideRow(key: const ValueKey('paper.side.print'), icon: Icons.print_outlined, tone: kit.warmTone, title: xw('xw_p7_side_print'), line: printLine, onTap: onPrint!),
      if (onStudio != null) _SideRow(key: const ValueKey('paper.side.studio'), icon: Icons.edit_outlined, tone: kit.primaryTone, title: xw('xw_p7_side_studio'), onTap: onStudio!),
      if (onMail != null) _SideRow(key: const ValueKey('paper.side.mail'), icon: Icons.mail_outline_rounded, tone: kit.accent(AppAccent.sky), title: xw('xw_p7_side_mail'), onTap: onMail!),
      if (onOffline != null) _SideRow(key: const ValueKey('paper.side.offline'), icon: Icons.wifi_off_rounded, tone: kit.ok, title: xw('xw_p7_side_offline'), onTap: onOffline!),
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(xw('xw_p7_side_title'), style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.xs),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 0, thickness: AppBorder.hairline, color: c.divider),
          rows[i],
        ],
      ]),
    );
  }
}

class _SideRow extends StatelessWidget {
  const _SideRow({super.key, required this.icon, required this.tone, required this.title, required this.onTap, this.line});
  final IconData icon;
  final KitTone tone;
  final String title;
  final String? line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(children: [
          Container(
            width: AppTouch.min,
            height: AppTouch.min,
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.card)),
            child: Icon(icon, size: AppIconSize.md, color: tone.ink),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
              if (line != null && line!.isNotEmpty) Text(line!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
      ),
    );
  }
}

class PaperNoPauseNote extends StatelessWidget {
  const PaperNoPauseNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.primaryTone;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: AppIconSize.md, color: tone.ink),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Text(xw('xw_p7_no_pause'), style: AppType.body(context).copyWith(color: c.textDark))),
      ]),
    );
  }
}
