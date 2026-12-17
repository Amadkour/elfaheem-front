// lib/features/org/govorg/timetable/go_tt_cell.dart — the pieces of the week grid (plan §4.4): the placement card, the
// legal-state paint of one cell (green «متاح» · amber «متاح مع ملاحظة» · hatched «غير متاح»; never colour alone: icon +
// text + hatch) and the small label helpers. Plain values only: the grid (go_tt_grid.dart) owns the state.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/app_time.dart';
import '../../../../core/app_digits.dart' show appDigits;
import 'go_tt_build.dart' show goTtS;
import 'go_tt_models.dart';

/// Day code → its name (Saturday first, the faculty week).
/// Takes the short key (`sat`) or the full name the server's org settings use (`saturday`).
String goTtDayName(String day) => switch (day.length > 3 ? day.substring(0, 3).toLowerCase() : day.toLowerCase()) {
      'sat' => goTtS('gov_tt_d_sat', 'السبت', 'Saturday'),
      'sun' => goTtS('gov_tt_d_sun', 'الأحد', 'Sunday'),
      'mon' => goTtS('gov_tt_d_mon', 'الاثنين', 'Monday'),
      'tue' => goTtS('gov_tt_d_tue', 'الثلاثاء', 'Tuesday'),
      'wed' => goTtS('gov_tt_d_wed', 'الأربعاء', 'Wednesday'),
      'thu' => goTtS('gov_tt_d_thu', 'الخميس', 'Thursday'),
      'fri' => goTtS('gov_tt_d_fri', 'الجمعة', 'Friday'),
      _ => day,
    };

/// Activity kind → its chip (محاضرة / سكشن / عملي).
String goTtKindLabel(String kind) => switch (kind) {
      'lecture' => goTtS('gov_tt_k_lecture', 'محاضرة', 'Lecture'),
      'section' || 'tutorial' => goTtS('gov_tt_k_section', 'سكشن', 'Section'),
      'lab' || 'practical' => goTtS('gov_tt_k_lab', 'عملي', 'Lab'),
      _ => kind,
    };

/// Week parity → its label; null = every week.
String goTtParityLabel(String? parity) => switch (parity) {
      'odd' => goTtS('gov_tt_p_odd', 'الأسابيع الفردية', 'Odd weeks'),
      'even' => goTtS('gov_tt_p_even', 'الأسابيع الزوجية', 'Even weeks'),
      _ => goTtS('gov_tt_p_every', 'كل أسبوع', 'Every week'),
    };

/// "الفترة 2" or "الفترتان 2 – 3" for a meeting that spans several periods.
String goTtSpanLabel(GoTtBoard b, List<int> periodIds) {
  String lab(int id) {
    for (final p in b.periods) {
      if (p.id == id) return appDigits(p.label.isEmpty ? '$id' : p.label);
    }
    return appDigits('$id');
  }

  if (periodIds.isEmpty) return '';
  if (periodIds.length == 1) return goTtS('gov_tt_period_n', 'الفترة {n}', 'Period {n}').replaceAll('{n}', lab(periodIds.first));
  return goTtS('gov_tt_periods_n', 'الفترات {a} – {b}', 'Periods {a} – {b}').replaceAll('{a}', lab(periodIds.first)).replaceAll('{b}', lab(periodIds.last));
}

/// The clock of a span through [AppTime] (12 h / 24 h, the org's zone; the server sends the profile's times, Ramadan included).
String goTtSpanClock(GoTtBoard b, List<int> periodIds) {
  if (periodIds.isEmpty) return '';
  String? from, to;
  for (final p in b.periods) {
    if (p.id == periodIds.first) from = p.from;
    if (p.id == periodIds.last) to = p.to;
  }
  return AppTime.clockRange(from, to);
}

/// "يوم الأحد، الفترة 2 (9:00 – 9:50 ص)": one sentence for a slot (semantics labels, the best-slot rows).
String goTtSlotText(GoTtBoard b, String day, List<int> periodIds) {
  final clock = goTtSpanClock(b, periodIds);
  final span = goTtSpanLabel(b, periodIds);
  return clock.isEmpty ? '${goTtDayName(day)} — $span' : '${goTtDayName(day)} — $span ($clock)';
}

/// The tone of a legal status.
AppTone goTtStatusTone(String status) => switch (status) {
      'ok' => AppTone.success,
      'warn' => AppTone.warning,
      _ => AppTone.neutral,
    };

String goTtStatusLabel(String status) => switch (status) {
      'ok' => goTtS('gov_tt_st_ok', 'متاح', 'Available'),
      'warn' => goTtS('gov_tt_st_warn', 'متاح مع ملاحظة', 'Available with a note'),
      _ => goTtS('gov_tt_st_blocked', 'غير متاح', 'Not available'),
    };

IconData goTtStatusIcon(String status) => switch (status) {
      'ok' => Icons.check_circle_outline_rounded,
      'warn' => Icons.info_outline_rounded,
      _ => Icons.block_rounded,
    };

/// One placement card: course, kind chip, room, parity, lock icon and a fit dot (amber when a soft finding names it).
class GoTtCard extends StatelessWidget {
  const GoTtCard({
    super.key,
    required this.place,
    required this.semantics,
    this.span = '',
    this.warn = false,
    this.hard = false,
    this.compact = false,
    this.onTap,
    this.onLock,
    this.highlight = false,
  });

  final GoTtPlace place;

  /// The full sentence read by a screen reader (course, kind, time, room, lock).
  final String semantics;

  /// "الفترات 1 – 2" on a multi-period meeting (empty = one period).
  final String span;
  final bool warn;
  final bool hard;

  /// A short card (the wide grid's one-period row): the title and one line.
  final bool compact;
  final VoidCallback? onTap;

  /// Null = no lock button (read-only).
  final VoidCallback? onLock;

  /// The card being moved (drag source / the sheet's subject).
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kind = goTtKindLabel(place.kind);
    final fit = hard ? AppTone.danger : (warn ? AppTone.warning : AppTone.success);
    final fitLabel = hard
        ? goTtS('gov_tt_fit_hard', 'يجب حلُّه', 'Must be fixed')
        : (warn ? goTtS('gov_tt_fit_warn', 'يُستحسن مراجعته', 'Worth a review') : goTtS('gov_tt_fit_ok', 'سليم', 'Fine'));
    final meta = [
      kind,
      if (place.room != null && place.room!.isNotEmpty) place.room!,
      if (span.isNotEmpty) span,
    ].join(' · ');
    return Semantics(
      button: onTap != null,
      label: semantics,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: highlight ? c.primaryTint : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: BorderSide(color: highlight ? c.primary : c.cardEdge, width: highlight ? AppBorder.strong : AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: BorderDirectional(start: BorderSide(color: place.locked ? c.accent : c.primary, width: AppBorder.line)),
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, AppSpace.xxs, AppSpace.xxs, AppSpace.xxs),
            // the card never overflows its cell: a long title is cut with an ellipsis, the full text is in [semantics]
            child: SingleChildScrollView(
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: AppSpace.xxs, end: AppSpace.xxs),
                    child: Tooltip(
                      message: fitLabel,
                      child: Icon(hard ? Icons.error_outline_rounded : (warn ? Icons.info_outline_rounded : Icons.circle),
                          size: hard || warn ? AppIconSize.xs : AppSpace.xs, color: appToneColor(context, fit)),
                    ),
                  ),
                  Expanded(
                    child: Text(place.title,
                        maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                  ),
                  if (onLock != null)
                    _LockButton(locked: place.locked, onTap: onLock!)
                  else if (place.locked)
                    Icon(Icons.lock_rounded, size: AppIconSize.xs, color: c.accent),
                ]),
                Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                if (place.parity != null && !compact)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xxs),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: AppStatusBadge(label: goTtParityLabel(place.parity), tone: AppTone.info, dense: true)),
                  )
                else if (place.parity != null)
                  Text(goTtParityLabel(place.parity), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.primary)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The card's lock toggle: a compact icon with a full-size tooltip and semantics label («قفل» / «فتح القفل»).
class _LockButton extends StatelessWidget {
  const _LockButton({required this.locked, required this.onTap});

  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = locked ? goTtS('gov_tt_unlock', 'فتح القفل', 'Unlock') : goTtS('gov_tt_lock', 'قفل', 'Lock');
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: AppIconSize.md,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.xxs),
            child: Icon(locked ? Icons.lock_rounded : Icons.lock_open_rounded, size: AppIconSize.sm, color: locked ? c.accent : c.textLight),
          ),
        ),
      ),
    );
  }
}

/// The paint of one cell while a meeting is picked up: the server's status, an icon and (when there is room) its word;
/// a blocked cell is hatched and, when [showReason], shows its first reason.
class GoTtLegalPaint extends StatelessWidget {
  const GoTtLegalPaint({super.key, required this.cell, this.showReason = false, this.active = false});

  final GoTtCell cell;
  final bool showReason;

  /// The pointer is over this cell.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = appKitTone(context, goTtStatusTone(cell.status));
    final blocked = !cell.accepts;
    final reason = cell.reasons.isEmpty ? '' : cell.reasons.first;
    final word = showReason && reason.isNotEmpty ? reason : goTtStatusLabel(cell.status);
    return Semantics(
      label: reason.isEmpty ? goTtStatusLabel(cell.status) : '${goTtStatusLabel(cell.status)}: $reason',
      child: CustomPaint(
        painter: blocked ? GoTtHatchPainter(c.divider) : null,
        child: Container(
          decoration: BoxDecoration(
            color: blocked ? c.surface.withValues(alpha: 0.6) : tone.tint,
            borderRadius: AppRadius.chipAll,
            border: Border.all(color: active ? (blocked ? c.danger : tone.color) : c.divider, width: active ? AppBorder.focus : AppBorder.hairline),
          ),
          padding: const EdgeInsets.all(AppSpace.xxs),
          child: LayoutBuilder(builder: (context, box) {
            final icon = Icon(goTtStatusIcon(cell.status), size: AppIconSize.xs, color: blocked ? c.textLight : tone.ink);
            if (box.maxWidth < AppSpace.xxl || box.maxHeight < AppSpace.lg) return Center(child: icon);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              icon,
              const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: Text(word,
                    maxLines: box.maxHeight > AppSpace.xxl ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.overline(context).copyWith(letterSpacing: 0, color: blocked ? c.textMedium : tone.ink)),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Diagonal hatch: the «غير متاح» pattern (the state is never colour alone).
class GoTtHatchPainter extends CustomPainter {
  GoTtHatchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    const gap = AppSpace.xs;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double x = -size.height; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GoTtHatchPainter old) => old.color != color;
}
