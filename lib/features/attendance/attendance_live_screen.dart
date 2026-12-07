/// features/attendance/attendance_live_screen.dart
///
/// Full-screen view of the teacher's running attendance, made to be read from the back of the
/// room: huge rotating code, how long registration stays open, the live present counter.
///   • Minimize  → back to the app; the global bar (attendance_teacher_banner.dart) keeps the code
///                 and the countdown visible on every screen, tap it to come back here.
///   • Close registration → closes now; the server still accepts late relays for the grace time.
///
/// Warm Editorial (D-610 – D-629): the projector surface stays the deep shade of the primary (the on-hero roles), the
/// one memorable thing is the code in its countdown ring, the present count rolls ([AppOdometer]), and the sizes come
/// from the space the screen has, so a 320 px phone and a projector both read it.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:flutter_education_app/features/attendance/attendance_strings.dart';
import 'package:flutter_education_app/features/attendance/attendance_ui.dart' show AttLiveDot, AttView, attViewMode;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter_education_app/features/attendance/teacher_attendance_controller.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppOdometer;

const kAttendanceLiveRoute = '/attendance-live';

/// [context] must be BELOW the Navigator (any screen, or the Navigator's overlay context).
Future<void> openAttendanceLive(BuildContext context) => openAttendanceLiveOn(Navigator.of(context));

Future<void> openAttendanceLiveOn(NavigatorState nav) {
  // Already on top? Do nothing.
  var onTop = false;
  nav.popUntil((r) {
    onTop = r.settings.name == kAttendanceLiveRoute;
    return true; // never pops: just peeks at the top route
  });
  if (onTop) return Future.value();
  return nav.push(MaterialPageRoute<void>(
    settings: const RouteSettings(name: kAttendanceLiveRoute),
    fullscreenDialog: true,
    builder: (_) => const AttendanceLiveScreen(),
  ));
}

String _mmss(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return appDigits('$m:$s');
}

class AttendanceLiveScreen extends StatefulWidget {
  const AttendanceLiveScreen({super.key});
  @override
  State<AttendanceLiveScreen> createState() => _AttendanceLiveScreenState();
}

class _AttendanceLiveScreenState extends State<AttendanceLiveScreen> {
  @override
  void initState() {
    super.initState();
    try {
      WakelockPlus.enable(); // keep the screen on while students read the code
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      WakelockPlus.disable();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _confirmClose(TeacherAttendanceController t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(attT('att_t_close_confirm')),
        content: Text(attT('att_t_close_confirm_body', args: {'n': '${t.graceSeconds}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(attT('att_cancel'))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.colors.dangerBase),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(attT('att_t_close'))),
        ],
      ),
    );
    if (ok == true) await t.close();
  }

  @override
  Widget build(BuildContext context) {
    final t = TeacherAttendanceController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([t, attViewMode]),
      builder: (_, _) {
        final closing = t.isClosing;
        final ended = !closing && (t.window == null || t.closed || !(t.code?.isOpen ?? true));
        return AttendanceProjectorView(
          view: attViewMode.value,
          state: closing ? AttProjectorState.closing : (ended ? AttProjectorState.ended : AttProjectorState.open),
          usesCode: t.usesCode,
          code: t.code?.code ?? '------',
          rotationSeconds: t.window?.rotationSeconds ?? 45,
          secondsLeft: t.secondsLeft,
          closingLeft: t.closingLeft,
          registrationLeft: t.registrationLeft,
          present: t.code?.presentCount ?? 0,
          lesson: t.lessonTitle,
          expected: t.expected,
          arrivals: t.arrivals,
          loading: t.loading,
          onMinimize: () => Navigator.of(context).maybePop(),
          onClose: () => _confirmClose(t),
          onDone: () {
            t.clear();
            Navigator.of(context).maybePop();
          },
        );
      },
    );
  }
}

enum AttProjectorState { open, closing, ended }

/// The projector screen from plain values (Tea1Class.dc.html?screen=attcode / attqr): the lesson and the time left,
/// the open dot, one instruction, the code in its countdown ring or the QR of it, the present count, a reminder to
/// show it in the hall only, and Minimize / Close registration. The code and the QR are two views of one window.
class AttendanceProjectorView extends StatelessWidget {
  const AttendanceProjectorView({
    super.key,
    required this.view,
    required this.state,
    required this.usesCode,
    required this.code,
    required this.rotationSeconds,
    required this.secondsLeft,
    required this.closingLeft,
    required this.registrationLeft,
    required this.present,
    required this.onMinimize,
    required this.onClose,
    required this.onDone,
    this.lesson,
    this.loading = false,
    this.expected,
    this.arrivals = const [],
  });

  final AttView view;
  final AttProjectorState state;

  /// False for the classmate-only method: no code, no QR, just the count.
  final bool usesCode;
  final String code;
  final int rotationSeconds, secondsLeft, closingLeft, present;
  final Duration registrationLeft;
  final String? lesson;
  final bool loading;

  /// How many students the lesson expects, and who came last (the course page opened it; else unknown).
  final int? expected;
  final List<AttArrival> arrivals;
  final VoidCallback onMinimize, onClose, onDone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = c.kit.role(AppRoleAccent.teacher);
    final onHero = c.onHero;
    final closing = state == AttProjectorState.closing;
    final ended = state == AttProjectorState.ended;
    final warn = Color.lerp(c.warning, onHero, 0.45)!;
    final qr = view == AttView.qr && usesCode && code.length == 6;
    final grouped = code.length == 6 ? '${code.substring(0, 3)}\u200E \u200E${code.substring(3)}' : code;
    // the two buttons are compact pills side by side in the middle (the reference), never two half-width slabs
    const pill = StadiumBorder();
    const pad = EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm);
    final bigButton = OutlinedButton.styleFrom(
        foregroundColor: onHero,
        backgroundColor: c.heroGlass,
        minimumSize: const Size(AppTouch.primary * 2, AppTouch.primary),
        side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
        padding: pad,
        shape: pill);
    return Scaffold(
      // Projector mode: a deep shade of the app's OWN primary colour (follows the theme).
      backgroundColor: c.heroShade,
      body: DecoratedBox(
        // the design's projector: the role's violet at the top centre falling into the deep shade
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -1), radius: 1.3, colors: [Color.alphaBlend(set.heroA.withValues(alpha: .45), c.heroShade), c.heroShade])),
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (lesson != null && lesson!.isNotEmpty)
                    Text(lesson!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: onHero)),
                  if (!ended && !closing)
                    Text(attT('t1_cl_left', args: {'t': _mmss(registrationLeft)}),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                ]),
              ),
              AppSpace.gapXs,
              if (!ended && !closing)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .4),
                  child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AttLiveDot(color: c.success),
                    Flexible(child: Text(attT('t1_cl_open_live'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: Color.lerp(c.success, onHero, 0.45)))),
                  ]),
                  ),
                ),
              IconTheme.merge(data: IconThemeData(color: onHero), child: const HelpInfoButton(pageId: 'attendance.checkin')),
            ]),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                // The ring takes what the screen gives it: the narrow side, never more than ~half the height.
                final ring = (box.maxWidth < box.maxHeight * 0.55 ? box.maxWidth : box.maxHeight * 0.55)
                    .clamp(AppSpace.xxxl * 2, AppSpace.xxxl * 6)
                    .toDouble();
                return Center(
                  child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (ended)
                        _Status(icon: CupertinoIcons.lock_fill, text: attT('att_t_closed'), size: ring / 3)
                      else if (closing)
                        _Status(icon: Icons.lock_clock_rounded, text: attT('att_t_closing', args: {'n': appNumber(closingLeft)}), size: ring / 3)
                      else ...[
                        Text(attT(qr ? 't1_cl_qr_instruction' : 't1_cl_code_instruction'),
                            textAlign: TextAlign.center, style: AppType.row(context).copyWith(color: c.onHeroMuted)),
                        AppSpace.gapMd,
                        if (usesCode && qr)
                          _QrFrame(code: code, side: ring * 0.8)
                        else if (usesCode)
                          SizedBox.square(
                            dimension: ring,
                            child: Stack(alignment: Alignment.center, children: [
                              SizedBox.square(
                                dimension: ring,
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(end: (secondsLeft / rotationSeconds).clamp(0.0, 1.0)),
                                  duration: AppMotion.of(context).slow,
                                  curve: AppMotion.curve,
                                  builder: (_, v, _) => CircularProgressIndicator(
                                    value: v,
                                    strokeWidth: AppSpace.sm,
                                    strokeCap: StrokeCap.round,
                                    color: Color.lerp(c.success, onHero, 0.1),
                                    backgroundColor: c.heroGlass,
                                  ),
                                ),
                              ),
                              // the code fills two thirds of the ring, "changes in 18 s" under it inside the ring
                              Column(mainAxisSize: MainAxisSize.min, children: [
                                SizedBox(
                                  width: ring * 0.64,
                                  child: FittedBox(
                                    child: Semantics(
                                      label: attT('att_code_hint'),
                                      value: code,
                                      excludeSemantics: true,
                                      child: Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(appDigits(grouped),
                                            style: AppType.figureLarge(context).copyWith(color: onHero, letterSpacing: AppSpace.xxs)),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: ring / 24),
                                SizedBox(
                                  width: ring * 0.64,
                                  child: Text(attT('t1_cl_code_change', args: {'n': appNumber(secondsLeft)}),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      style: AppType.label(context).copyWith(color: c.onHeroMuted)),
                                ),
                              ]),
                            ]),
                          )
                        else
                          Icon(Icons.groups_rounded, size: ring / 2.5, color: c.onHeroMuted),
                        if (usesCode && qr) ...[
                          AppSpace.gapSm,
                          Text(attT('t1_cl_code_change', args: {'n': appNumber(secondsLeft)}),
                              textAlign: TextAlign.center, style: AppType.label(context).copyWith(color: c.onHeroMuted)),
                        ],
                      ],
                      AppSpace.gapLg,
                      _CountTile(value: present, expected: expected),
                      if (arrivals.isNotEmpty) ...[
                        AppSpace.gapMd,
                        _Arrivals(arrivals: arrivals.take(6).toList()),
                      ],
                      if (!ended && !closing) ...[
                        AppSpace.gapMd,
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.warning_amber_rounded, size: AppIconSize.md, color: warn),
                          AppSpace.gapXs,
                          Flexible(child: Text(attT('t1_cl_hall_only'), style: AppType.label(context).copyWith(color: warn))),
                        ]),
                      ],
                    ]),
                  ),
                );
              }),
            ),
            Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
              OutlinedButton.icon(
                style: bigButton,
                onPressed: onMinimize,
                icon: const Icon(Icons.close_fullscreen_rounded, size: AppIconSize.md),
                label: Text(attT('att_t_minimize'), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              (ended || closing)
                    ? FilledButton(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(AppTouch.primary * 2, AppTouch.primary),
                            backgroundColor: onHero,
                            foregroundColor: c.primary,
                            padding: pad,
                            shape: pill),
                        onPressed: closing ? null : onDone,
                        child: Text(attT('att_done'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      )
                    : FilledButton.icon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(AppTouch.primary * 2, AppTouch.primary),
                            backgroundColor: c.dangerBase,
                            foregroundColor: appInkOnFill(context, c.dangerBase),
                            padding: pad,
                            shape: pill),
                        onPressed: loading ? null : onClose,
                        icon: const Icon(Icons.stop_rounded, size: AppIconSize.md),
                        label: Text(attT('att_t_close'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
            ]),
          ]),
        ),
      ),
      ),
    );
  }
}

/// The QR of the code on the light hero ink, in a deep frame: dark modules on light, in both modes.
class _QrFrame extends StatelessWidget {
  const _QrFrame({required this.code, required this.side});

  final String code;
  final double side;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: attT('att_code_hint'),
      value: code,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(color: c.onHero, borderRadius: BorderRadius.circular(AppRadius.sheet)),
        child: QrImageView(
          data: code,
          size: side,
          padding: EdgeInsets.zero,
          backgroundColor: c.onHero,
          eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: c.heroShade),
          dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: c.heroShade),
        ),
      ),
    );
  }
}

/// The present count in a glass tile; the digits roll when a student checks in.
class _CountTile extends StatelessWidget {
  const _CountTile({required this.value, this.expected});
  final int value;
  final int? expected;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '${attT('att_t_present')}: $value',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTouch.primary, minWidth: AppTouch.primary * 2),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        decoration: BoxDecoration(
            color: c.heroGlass,
            borderRadius: AppRadius.cardAll,
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.groups_outlined, color: c.onHero, size: AppIconSize.lg),
          AppSpace.gapSm,
          AppOdometer(appNumber(value), memoryKey: 'att_live_present', style: AppType.figureLarge(context).copyWith(color: c.onHero)),
          AppSpace.gapXs,
          Flexible(child: Text(expected == null ? attT('att_t_present') : attT('t1_cl_present_of', args: {'t': appNumber(expected!)}), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHeroMuted))),
        ]),
      ),
    );
  }
}

/// The last students who checked in, as small green pills.
class _Arrivals extends StatelessWidget {
  const _Arrivals({required this.arrivals});
  final List<AttArrival> arrivals;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = Color.lerp(c.success, c.onHero, 0.6)!;
    return Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final a in arrivals)
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xxs, AppSpace.sm, AppSpace.xxs),
          decoration: BoxDecoration(color: c.success.withValues(alpha: .18), borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AppAvatar(name: a.name, url: a.imageUrl, size: AppIconSize.lg),
            AppSpace.gapXs,
            Flexible(child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
          ]),
        ),
    ]);
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.icon, required this.text, required this.size});
  final IconData icon;
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: size, color: context.colors.onHeroMuted),
        AppSpace.gapMd,
        Text(text, textAlign: TextAlign.center, style: AppType.headline(context).copyWith(color: context.colors.onHero)),
      ]);
}
