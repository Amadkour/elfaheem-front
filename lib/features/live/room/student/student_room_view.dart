// lib/features/live/room/student/student_room_view.dart
//
// The student's private live room (SubjectProfile live + fullscreen live; RULES 1.7, backend D-1950). A student in a
// course class sees the stage — the teacher's camera, screen or board — with the teacher's small camera tile on it,
// "أنت والمعلم" and four controls: the microphone (off until the teacher gives the floor), the hand, a question to the
// teacher, and "اطلع من الحصة". No participant list, no count, no other tile, no chat author.
//
//   normal       the subject page's panel over the dimmed page (the room is not a route, D-059: the app stays painted
//                under it): a sheet from the bottom on a phone, an 820 px drawer from the end side on a wide window.
//                Title + close → the framed stage (the live tag and the full screen button on it) → "أنت والمعلم" →
//                the controls. Close and the dimmed page shrink the class to the floating box; only "اطلع" leaves it.
//   fullscreen   the stage in its navy frame over the whole window, one bar under it: who · hand · leave · "صغّر"
//
// Plain values: the room (room.dart) passes the stage widget and its overlays, the state and the callbacks.
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_panel.dart'
    show SubjectPanelFrame, kSubjectPanelPhoneHeight, kSubjectPanelWide;
import 'package:flutter_education_app/features/live/room/student/student_live_api.dart' show kLiveAskMaxLength;
import 'package:flutter_education_app/features/live/room/student/student_live_parts.dart';

/// The frame around the stage (`.pv-room` / `.pv-wb`): 14 on a wide window, 10 on a phone.
const double _kBezelWide = 14;
const double _kBezelPhone = 10;

/// The stage in the panel: 16:10 on a wide window, this tall on a phone; never under [_kStageMin].
const double _kStagePhone = 440;
const double _kStageMin = 220;
const double _kStageAspect = 16 / 10;

/// The round controls (`.pv-ctl button`), and the same ones on the full screen bar.
const double _kControl = 52;

/// "أنت والمعلم": the teacher's avatar.
const double _kWhoAvatar = 36;

/// The live tag on the stage.
const double _kTag = 28;

class StudentRoomView extends StatefulWidget {
  const StudentRoomView({
    super.key,
    required this.lessonTitle,
    required this.stage,
    required this.micOn,
    required this.micAllowed,
    required this.handUp,
    required this.fullScreen,
    required this.onToggleFullScreen,
    required this.onLeave,
    this.teacherName,
    this.liveFor,
    this.stageOverlays = const [],
    this.onToggleMic,
    this.onToggleHand,
    this.onAsk,
    this.onMinimize,
    this.handBusy = false,
    this.overPage = true,
  });

  final String lessonTitle;
  final String? teacherName;

  /// "05:12": how long the class has been live; null hides the clock.
  final String? liveFor;

  /// The stage (the room's main view: the teacher's video, the shared screen or the board) and what sits on it
  /// (the teacher's camera tile, the board dock …), laid out in one Stack.
  final Widget stage;
  final List<Widget> stageOverlays;

  final bool micOn;

  /// The teacher brought the student on stage: the microphone may be used.
  final bool micAllowed;
  final bool handUp;
  final bool handBusy;
  final bool fullScreen;
  final VoidCallback? onToggleMic;
  final VoidCallback? onToggleHand;
  final VoidCallback? onAsk;
  final VoidCallback onToggleFullScreen;
  final VoidCallback onLeave;

  /// The close button and a tap on the dimmed page; null (the room was pushed as a plain route): they leave the class.
  final VoidCallback? onMinimize;

  /// The app is painted under the room (it is dimmed); false draws the area's own surface there.
  final bool overPage;

  @override
  State<StudentRoomView> createState() => _StudentRoomViewState();
}

class _StudentRoomViewState extends State<StudentRoomView> {
  /// The stage keeps its state (its video renderer) when it moves between the panel and the full screen.
  final GlobalKey _stage = GlobalKey(debugLabel: 'student_room.stage');

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.learn,
        budget: false,
        child: Builder(builder: (context) => widget.fullScreen ? _full(context) : _panel(context)),
      );

  /// The stage on its white board, with the live tag in the top start corner.
  Widget _board(BuildContext context, {required double radius, required double inset, Widget? button}) {
    final live = widget.liveFor;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: context.colors.kit.deep),
          KeyedSubtree(key: _stage, child: Stack(fit: StackFit.expand, children: [widget.stage, ...widget.stageOverlays])),
          PositionedDirectional(
            top: inset,
            start: inset,
            child: StudentLiveTag(label: live == null ? 'kit_live_now'.tr : sbLiveTr('sb_live_live_for', {'time': live})),
          ),
          if (button != null) PositionedDirectional(bottom: inset, start: inset, child: button),
        ],
      ),
    );
  }

  /// `.pv-room`: lit from the top, deep at the bottom.
  BoxDecoration _bezel(BuildContext context, {double radius = 0}) {
    final field = context.colors.kit.field;
    final deep = context.colors.kit.deep;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: RadialGradient(
        center: const Alignment(.4, -1),
        radius: 1.2,
        colors: [field[1], Color.alphaBlend(deep.withValues(alpha: .6), field[1])],
      ),
    );
  }

  // ── The panel ──────────────────────────────────────────────────────────────

  Widget _panel(BuildContext context) {
    final c = context.colors;
    final motion = AppMotion.of(context);
    final close = widget.onMinimize ?? widget.onLeave;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < Breakpoints.mobile;
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final panel = DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: c.kit.deep.withValues(alpha: .35),
              blurRadius: AppSpace.xxxl,
              offset: phone ? const Offset(0, -AppSpace.xs) : Offset(rtl ? AppSpace.lg : -AppSpace.lg, 0),
            ),
          ],
        ),
        child: Material(
          key: const ValueKey('student_room.panel'),
          color: c.cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: phone ? const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)) : BorderRadius.zero,
          ),
          child: SafeArea(
            top: !phone,
            left: false,
            right: false,
            child: SubjectPanelFrame(title: widget.lessonTitle, onClose: close, child: _body(context, phone: phone)),
          ),
        ),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.overPage) const StudentLiveSurface(child: SizedBox.expand()),
          Semantics(
            button: true,
            label: 'sb_live_minimize_box'.tr,
            child: GestureDetector(
              key: const ValueKey('student_room.scrim'),
              behavior: HitTestBehavior.opaque,
              onTap: close,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: AppSideSheetFrame.kitBlur, sigmaY: AppSideSheetFrame.kitBlur),
                child: ColoredBox(color: appScrimColor(context), child: const SizedBox.expand()),
              ),
            ),
          ),
          Align(
            alignment: phone ? Alignment.bottomCenter : AlignmentDirectional.centerEnd,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: motion.off ? 0 : 1, end: 0),
              duration: motion.slow,
              curve: AppMotion.curve,
              builder: (_, v, child) => FractionalTranslation(
                translation: phone ? Offset(0, v) : Offset(rtl ? -v : v, 0),
                child: child,
              ),
              child: SizedBox(
                width: phone ? box.maxWidth : math.min(box.maxWidth, kSubjectPanelWide),
                height: phone ? box.maxHeight * kSubjectPanelPhoneHeight : box.maxHeight,
                child: panel,
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _body(BuildContext context, {required bool phone}) => LayoutBuilder(builder: (context, box) {
        final pad = phone ? AppSpace.md : AppSpace.ml;
        final width = box.maxWidth - 2 * pad;
        // the rows under the stage: who + the controls (one line of each), their gaps and the panel's padding
        const under = AppSpace.md + _kWhoAvatar + AppSpace.md + _kControl;
        final room = box.maxHeight - 2 * pad - under;
        final ideal = phone ? _kStagePhone : width / _kStageAspect;
        final height = math.max(_kStageMin, math.min(ideal, room));
        final bezel = phone ? _kBezelPhone : _kBezelWide;
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                key: const ValueKey('student_room.frame'),
                height: height,
                padding: EdgeInsets.all(bezel),
                decoration: _bezel(context, radius: AppRadius.card),
                child: _board(
                  context,
                  radius: AppRadius.control,
                  inset: phone ? AppSpace.sm : AppSpace.md,
                  button: _FullScreenButton(onTap: widget.onToggleFullScreen),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              StudentLiveWho(teacherName: widget.teacherName),
              const SizedBox(height: AppSpace.md),
              Center(child: _controls(context)),
            ],
          ),
        );
      });

  // ── Full screen ────────────────────────────────────────────────────────────

  Widget _full(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < Breakpoints.mobile;
      final who = StudentLiveWho(teacherName: widget.teacherName, onDark: true);
      final actions = [
        _handButton(size: AppTouch.min),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: _leaveButton(context, height: AppTouch.min)),
        const SizedBox(width: AppSpace.sm),
        Flexible(
          child: StudentLiveGlassPill(
            key: const ValueKey('student_room.full_exit'),
            icon: Icons.fullscreen_exit_rounded,
            label: 'sb_live_minimize'.tr,
            onTap: widget.onToggleFullScreen,
          ),
        ),
      ];
      return ColoredBox(
        color: c.kit.deep,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                decoration: _bezel(context),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.all(phone ? AppSpace.sm : AppSpace.ml),
                    child: _board(context, radius: AppRadius.tile, inset: phone ? AppSpace.sm : AppSpace.lg),
                  ),
                ),
              ),
            ),
            ColoredBox(
              color: c.kit.deep,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: phone ? AppSpace.sm : AppSpace.lg,
                    vertical: phone ? AppSpace.sm : AppSpace.md,
                  ),
                  child: phone
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            who,
                            const SizedBox(height: AppSpace.xs),
                            Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
                          ],
                        )
                      : Row(children: [
                          Expanded(child: who),
                          const SizedBox(width: AppSpace.sm),
                          Flexible(child: Row(mainAxisAlignment: MainAxisAlignment.end, children: actions)),
                        ]),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  // ── The controls ───────────────────────────────────────────────────────────

  Widget _handButton({double size = _kControl}) => StudentLiveRoundButton(
        icon: widget.handUp ? Icons.back_hand_rounded : Icons.back_hand_outlined,
        tooltip: widget.handUp ? 'sb_live_hand_down'.tr : 'sb_live_hand_up'.tr,
        selected: widget.handUp,
        tone: widget.handUp ? StudentLiveTone.raised : StudentLiveTone.warm,
        size: size,
        onTap: widget.handBusy ? null : widget.onToggleHand,
      );

  Widget _leaveButton(BuildContext context, {double height = _kControl}) {
    final kit = context.colors.kit;
    return AppJelly(
      child: Material(
        color: kit.live.tint,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: widget.onLeave,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.ml),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  'sb_live_leave'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: kit.live.ink, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final mic = widget.micOn && widget.micAllowed;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        StudentLiveRoundButton(
          icon: mic ? Icons.mic_none_rounded : Icons.mic_off_outlined,
          tooltip: !widget.micAllowed ? 'sb_live_mic_wait'.tr : (widget.micOn ? 'sb_live_mic_on'.tr : 'sb_live_mic_off'.tr),
          selected: mic,
          tone: StudentLiveTone.soft,
          size: _kControl,
          onTap: widget.micAllowed ? widget.onToggleMic : null,
        ),
        _handButton(),
        StudentLiveRoundButton(
          icon: Icons.chat_bubble_outline_rounded,
          tooltip: 'sb_live_ask'.tr,
          tone: StudentLiveTone.soft,
          size: _kControl,
          onTap: widget.onAsk,
        ),
        _leaveButton(context),
      ],
    );
  }
}

/// "أنت والمعلم" with the teacher's initial: the only "who is here" a student is shown.
class StudentLiveWho extends StatelessWidget {
  const StudentLiveWho({super.key, this.teacherName, this.onDark = false});

  final String? teacherName;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'sb_live_you_and_teacher'.tr,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppBorder.focus),
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.kit.ok.color),
            child: StudentLiveAvatar(name: teacherName, size: _kWhoAvatar),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(
              'sb_live_you_and_teacher'.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: onDark ? c.onHero : c.textDark, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// "مباشر ٠٥:١٢": a solid red pill on the stage.
class StudentLiveTag extends StatelessWidget {
  const StudentLiveTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(minHeight: _kTag),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        decoration: BoxDecoration(color: c.kit.live.color, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppSpace.xs,
              height: AppSpace.xs,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.onHero),
            ),
            const SizedBox(width: AppSpace.xs),
            Text(
              label,
              maxLines: 1,
              style: AppType.overline(context).copyWith(color: c.onHero, letterSpacing: 0, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// The teacher's tile on a shared screen or a board while the camera is off: the initial and the name, the green ring
/// of who is presenting. (With the camera on the room draws the real one, presenter_cam_box.dart.)
class StudentTeacherTile extends StatelessWidget {
  const StudentTeacherTile({super.key, this.name});

  final String? name;

  /// The tile's width on a stage [stage] wide: 96 on a phone, 130 in the panel, 190 over the whole window.
  static double widthFor(double stage) => stage < 420 ? 96 : (stage < 900 ? 130 : 190);

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(builder: (context, box) {
            final c = context.colors;
            final set = AppAreaScope.of(context);
            final w = widthFor(box.maxWidth);
            final teacher = (name ?? '').trim();
            return Align(
              alignment: AlignmentDirectional.topEnd,
              child: Container(
                key: const ValueKey('student_room.teacher_tile'),
                width: w,
                height: w * 3 / 4,
                margin: const EdgeInsets.all(AppSpace.sm),
                padding: const EdgeInsets.all(AppSpace.xxs),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.glyph),
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [set.b, set.a]),
                  boxShadow: [
                    BoxShadow(color: c.kit.deep.withValues(alpha: .25), blurRadius: AppSpace.ml, offset: const Offset(0, AppSpace.xs)),
                    BoxShadow(color: c.kit.ok.color, spreadRadius: AppBorder.line),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(liveInitial(name), style: AppType.headline(context).copyWith(color: c.onHero, height: 1.2)),
                      if (teacher.isNotEmpty)
                        Text(teacher,
                            maxLines: 1,
                            style: AppType.overline(context)
                                .copyWith(color: c.onHero, letterSpacing: 0, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      );
}

/// "ملء الشاشة": a light square in the board's bottom start corner.
class _FullScreenButton extends StatelessWidget {
  const _FullScreenButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: 'sb_live_fullscreen'.tr,
      child: Material(
        color: c.kit.well,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: c.kit.line, width: AppBorder.hairline),
        ),
        child: InkWell(
          key: const ValueKey('student_room.full'),
          borderRadius: AppRadius.controlAll,
          onTap: onTap,
          child: SizedBox.square(
            dimension: AppTouch.min,
            child: Icon(Icons.fullscreen_rounded, color: c.textDark, size: AppIconSize.lg),
          ),
        ),
      ),
    );
  }
}

/// The question to the teacher: one field, sent to the teacher only. Resolves to the text, or null.
Future<String?> showStudentAskSheet(BuildContext context) {
  final ctrl = TextEditingController();
  return showAppSheet<String>(
    context,
    (ctx) => AppSheetContent(
      title: 'sb_live_ask'.tr,
      icon: Icons.chat_bubble_outline_rounded,
      children: [
        AppField(
          controller: ctrl,
          label: 'sb_live_ask_label'.tr,
          hint: 'sb_live_ask_hint'.tr,
          maxLength: kLiveAskMaxLength,
          maxLines: 4,
        ),
        const SizedBox(height: AppSpace.md),
        AppButton.primary(
          label: 'sb_live_ask_send'.tr,
          icon: Icons.send_rounded,
          expand: true,
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
        ),
      ],
    ),
  ).whenComplete(ctrl.dispose);
}
