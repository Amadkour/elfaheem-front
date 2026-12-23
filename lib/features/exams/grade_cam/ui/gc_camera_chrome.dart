// Grade Cam: the main screen's overlay, drawn ON TOP of a camera preview passed in as a child (no camera in here, so
// the layout harness pumps it with a plain box). From the top: the subject, pause, torch (when the phone has one) and
// the covers list; the cover counter; a guide frame for the cover's table with a live hint line; at the bottom the
// LAST RESULT card, a small manual shutter and Undo (only right after an action). A big "نيو" cue flashes when a cover
// is accepted (a short scale and fade; under Reduce motion it only fades). Paused dims the picture with a big Resume.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../grade_cam_session.dart' show GcCoverStatus;
import 'gc_common.dart';

/// What the live hint line can say.
enum GcHint { none, reading, moving, blurry, glare, noCover, sameCover }

String gcHintText(GcHint h) => switch (h) {
      GcHint.none => '',
      GcHint.reading => 'gc_camera_chrome_reading'.tr,
      GcHint.moving => 'gc_camera_chrome_hold_still'.tr,
      GcHint.blurry => 'gc_camera_chrome_blurry_hold_still'.tr,
      GcHint.glare => 'gc_camera_chrome_glare_change_the_angle'.tr,
      GcHint.noCover => 'gc_camera_chrome_point_at_the_cover_s'.tr,
      GcHint.sameCover => 'gc_camera_chrome_same_cover_move_to_the'.tr,
    };

IconData _hintIcon(GcHint h) => switch (h) {
      GcHint.reading => Icons.hourglass_top_rounded,
      GcHint.moving => Icons.open_with_rounded,
      GcHint.blurry => Icons.blur_on_rounded,
      GcHint.glare => Icons.wb_sunny_outlined,
      GcHint.sameCover => Icons.content_copy_outlined,
      _ => Icons.center_focus_strong_outlined,
    };

/// The last cover read, as plain values.
class GcLastResult {
  const GcLastResult({required this.seq, this.seat, this.written, this.coursework, this.total, required this.status});
  final int seq;
  final String? seat;
  final num? written, coursework, total;
  final GcCoverStatus status;
}

class GcCameraChrome extends StatefulWidget {
  const GcCameraChrome({
    super.key,
    required this.preview,
    required this.subject,
    required this.covers,
    required this.clean,
    required this.review,
    this.hint = GcHint.none,
    this.last,
    this.acceptedTick = 0,
    this.paused = false,
    this.torchAvailable = false,
    this.torchOn = false,
    this.canUndo = false,
    this.onPause,
    this.onResume,
    this.onTorch,
    this.onCovers,
    this.onCapture,
    this.onUndo,
    this.onOpenLast,
    this.onExit,
    this.banner,
  });

  /// A line under the counter (the phone link's state, D-2866); null draws nothing.
  final Widget? banner;

  /// The camera picture (or any box in a test).
  final Widget preview;
  final String subject;
  final int covers, clean, review;
  final GcHint hint;
  final GcLastResult? last;

  /// Goes up by one each time a cover is accepted: the "نيو" cue plays on the change.
  final int acceptedTick;
  final bool paused;
  final bool torchAvailable, torchOn;

  /// Right after an action only.
  final bool canUndo;
  final VoidCallback? onPause, onResume, onTorch, onCovers, onCapture, onUndo, onOpenLast;

  /// Leave the scanning screen (offered on the paused cover).
  final VoidCallback? onExit;

  @override
  State<GcCameraChrome> createState() => _GcCameraChromeState();
}

class _GcCameraChromeState extends State<GcCameraChrome> with SingleTickerProviderStateMixin {
  /// How long the cue stays up (a fade only under Reduce motion).
  static const Duration _cueLength = Duration(milliseconds: 900);

  late final AnimationController _cue = AnimationController(vsync: this, duration: _cueLength);

  @override
  void didUpdateWidget(covariant GcCameraChrome old) {
    super.didUpdateWidget(old);
    if (widget.acceptedTick != old.acceptedTick && widget.acceptedTick > 0) _cue.forward(from: 0);
  }

  @override
  void dispose() {
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final last = widget.last;
    return Stack(fit: StackFit.expand, children: [
      Positioned.fill(child: widget.preview),
      SafeArea(
        child: Column(children: [
          _TopBar(widget),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: _Pill(
              key: const ValueKey('gc.counter'),
              child: Text(gcCounterText(widget.covers, widget.clean, widget.review), maxLines: 2, textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            ),
          ),
          if (widget.banner != null)
            Padding(padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0), child: widget.banner),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FramePainter(widget.hint == GcHint.none || widget.hint == GcHint.reading ? c.onHero : c.warning)))),
                if (widget.hint != GcHint.none)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Semantics(
                      liveRegion: true,
                      child: _Pill(
                        key: const ValueKey('gc.hint'),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(_hintIcon(widget.hint), size: AppIconSize.md, color: c.onHero),
                          AppSpace.gapXs,
                          Flexible(child: Text(gcHintText(widget.hint), maxLines: 2, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
                        ]),
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _cue,
                    builder: (context, _) {
                      final v = _cue.value;
                      if (v == 0 || v == 1) return const SizedBox.shrink();
                      final scale = still ? 1.0 : 0.6 + 0.5 * Curves.easeOutBack.transform((v * 3).clamp(0.0, 1.0));
                      final opacity = v < .6 ? 1.0 : (1 - (v - .6) / .4);
                      return Opacity(
                        opacity: opacity.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: scale,
                          child: Container(
                            key: const ValueKey('gc.cue'),
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl, vertical: AppSpace.md),
                            decoration: BoxDecoration(color: c.success, borderRadius: BorderRadius.circular(AppRadius.hero)),
                            child: Text('gc_camera_chrome_neo'.tr, style: AppType.display(context).copyWith(color: c.onHero, fontWeight: FontWeight.w900)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ),
          ),
          Flexible(
            flex: 0,
            child: SingleChildScrollView(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (last != null) _LastCard(last, onTap: widget.onOpenLast),
                AppSpace.gapSm,
                Row(children: [
                  if (widget.canUndo)
                    Expanded(child: AppButton.secondary(key: const ValueKey('gc.undo'), label: 'gc_camera_chrome_undo'.tr, icon: Icons.undo_rounded, onPressed: widget.onUndo))
                  else
                    const Spacer(),
                  AppSpace.gapSm,
                  AppIconButton(key: const ValueKey('gc.capture'), icon: Icons.camera_alt_outlined, tooltip: 'gc_camera_chrome_capture_now'.tr, onPressed: widget.onCapture),
                ]),
              ]),
            ),
          ),
        ]),
      ),
      if (widget.paused)
        Positioned.fill(
          key: const ValueKey('gc.paused'),
          child: ColoredBox(
            color: c.heroShade.withValues(alpha: .78),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('gc_camera_chrome_paused'.tr, style: AppType.headline(context).copyWith(color: c.onHero)),
                  AppSpace.gapMd,
                  AppButton.primary(key: const ValueKey('gc.resume'), label: 'gc_camera_chrome_resume'.tr, icon: Icons.play_arrow_rounded, size: AppButtonSize.lg, onPressed: widget.onResume),
                  if (widget.onExit != null) ...[
                    AppSpace.gapSm,
                    AppButton.secondary(key: const ValueKey('gc.exit'), label: 'gc_camera_chrome_leave'.tr, icon: Icons.close_rounded, onPressed: widget.onExit),
                  ],
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar(this.w);
  final GcCameraChrome w;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.xs),
      child: Row(children: [
        AppIconButton(key: const ValueKey('gc.pause'), icon: Icons.pause_rounded, tooltip: 'gc_camera_chrome_pause'.tr, onHero: true, onPressed: w.onPause),
        AppSpace.gapXs,
        Expanded(child: Text(w.subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context).copyWith(color: c.onHero))),
        if (w.torchAvailable) ...[
          AppSpace.gapXs,
          AppIconButton(key: const ValueKey('gc.torch'), icon: w.torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded, tooltip: 'gc_camera_chrome_torch'.tr, onHero: true, onPressed: w.onTorch),
        ],
        AppSpace.gapXs,
        AppIconButton(key: const ValueKey('gc.covers'), icon: Icons.view_list_rounded, tooltip: 'gc_camera_chrome_covers_list'.tr, onHero: true, onPressed: w.onCovers),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(color: context.colors.heroShade.withValues(alpha: .75), borderRadius: BorderRadius.circular(AppRadius.hero)),
        child: child,
      );
}

class _LastCard extends StatelessWidget {
  const _LastCard(this.r, {this.onTap});
  final GcLastResult r;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget fig(String label, num? v) => Expanded(
          child: Column(children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            Text(gcMark(v), style: AppType.figure(context).copyWith(color: c.textDark)),
          ]),
        );
    return AppCard(
      key: const ValueKey('gc.last'),
      onTap: onTap == null ? null : () => onTap!(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              '${'gc_screens_cover'.tr} ${appNumber(r.seq)}${'gc_camera_chrome_text'.tr}${'gc_camera_chrome_seat'.tr} ${r.seat == null ? '—' : appDigits(r.seat!)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.row(context).copyWith(color: c.textDark),
            ),
          ),
          GcStatusChip(r.status),
        ]),
        AppSpace.gapXs,
        Row(children: [fig('gc_camera_chrome_written'.tr, r.written), fig('gc_camera_chrome_coursework'.tr, r.coursework), fig('gc_camera_chrome_total'.tr, r.total)]),
      ]),
    );
  }
}

/// The guide frame: four corners, drawn calmly.
class _FramePainter extends CustomPainter {
  const _FramePainter(this.color);
  final Color color;

  static const double _arm = 28, _stroke = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    final arm = _arm.clamp(0.0, (w < h ? w : h) / 2);
    for (final (x, y, dx, dy) in [(0.0, 0.0, 1.0, 1.0), (w, 0.0, -1.0, 1.0), (0.0, h, 1.0, -1.0), (w, h, -1.0, -1.0)]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * arm, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * arm), p);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.color != color;
}
