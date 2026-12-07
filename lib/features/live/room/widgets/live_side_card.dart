// lib/features/live/room/widgets/live_side_card.dart
//
// The card beside the stage (Tea1Live) and the phone's sheet, in plain values: tabs (participants / chat / hands), a
// body, the host's footer. The participants are [LivePeopleList] of [LivePersonRow]s: avatar, name, what they do now,
// the raised hand, the microphone and camera buttons, and ⋮ with a white menu ([showLivePersonMenu]) of switches and
// actions. Who is here comes first; the enrolled who are not here are a dimmed part under them.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppSwitch;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/live/room/widgets/live_avatar.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart';
import 'package:flutter_education_app/features/live/room/widgets/live_room_frame.dart' show liveAvatarLetter, liveGlass;

/// The design's own sizes: a row's avatar and buttons, the tabs, the menu.
const double _kRowAvatar = 34;
const double _kRowButton = 30;
const double _kTab = 34;
const double _kMenuWidth = 230;
const double _kMenuRow = 44;
const Duration _kTipWait = Duration(milliseconds: 500);

class LiveSideTab {
  const LiveSideTab({required this.id, required this.label, required this.onTap, this.count = 0});

  final String id;
  final String label;

  /// Beside the label; 0 hides it.
  final int count;
  final VoidCallback onTap;
}

class LiveSideCard extends StatelessWidget {
  const LiveSideCard({super.key, required this.tabs, required this.selected, required this.child, this.footer, this.inSheet = false});

  final List<LiveSideTab> tabs;
  final String selected;
  final Widget child;
  final Widget? footer;

  /// In the phone's sheet: no card of its own.
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.all(AppSpace.sm),
          padding: const EdgeInsets.all(AppSpace.xxs),
          decoration: BoxDecoration(color: LivePalette.ink(.06), borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Row(children: [for (final tab in tabs) Expanded(child: _Tab(tab: tab, on: tab.id == selected))]),
        ),
        Expanded(child: child),
        if (footer != null) footer!,
      ],
    );
    return Material(
      type: MaterialType.transparency,
      child: inSheet
          ? body
          : DecoratedBox(
              decoration: liveGlass(AppRadius.block),
              child: ClipRRect(borderRadius: BorderRadius.circular(AppRadius.block), child: body),
            ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.on});

  final LiveSideTab tab;
  final bool on;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: tab.count > 0 ? '${tab.label} ${tab.count}' : tab.label,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('live_side.tab.${tab.id}'),
          borderRadius: AppRadius.controlAll,
          onTap: tab.onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: _kTab),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            decoration: BoxDecoration(color: on ? LivePalette.ink(.16) : null, borderRadius: AppRadius.controlAll),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tab.count > 0 ? '${tab.label} ${appNumber(tab.count)}' : tab.label,
                maxLines: 1,
                style: AppType.label(context).copyWith(
                  color: on ? LivePalette.textHigh : LivePalette.textMid,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
}

/// One line of ⋮. [on] makes it a switch.
class LivePersonAction {
  const LivePersonAction({required this.id, required this.label, required this.onTap, this.icon, this.on, this.danger = false});

  final String id;
  final String label;
  final IconData? icon;
  final bool? on;
  final bool danger;
  final VoidCallback onTap;
}

class LivePerson {
  const LivePerson({
    required this.id,
    required this.name,
    required this.note,
    this.imageUrl,
    this.tip,
    this.here = true,
    this.handUp = false,
    this.micOn = false,
    this.camOn = false,
    this.devices = true,
    this.busy = false,
    this.onHand,
    this.onMic,
    this.onCam,
    this.actions = const [],
  });

  final String id;
  final String name;

  /// "معيد", "يتحدث الآن", "رفع يده", "طالب", …
  final String note;
  final String? imageUrl;

  /// How long they have been in (the row's tooltip).
  final String? tip;

  /// In the room now; false puts them in the "not here yet" part, dimmed, without buttons.
  final bool here;
  final bool handUp;
  final bool micOn;
  final bool camOn;

  /// The microphone and camera are shown.
  final bool devices;

  /// An action on them is on its way: a spinner instead of ⋮.
  final bool busy;

  /// Null: shown, not a button.
  final VoidCallback? onHand;
  final VoidCallback? onMic;
  final VoidCallback? onCam;
  final List<LivePersonAction> actions;
}

class LivePeopleList extends StatelessWidget {
  const LivePeopleList({super.key, required this.people, this.loading = false, this.awayTitle});

  final List<LivePerson> people;
  final bool loading;

  /// Over the people who are not here.
  final String? awayTitle;

  @override
  Widget build(BuildContext context) {
    final here = [for (final p in people) if (p.here) p];
    final away = [for (final p in people) if (!p.here) p];
    if (people.isEmpty) {
      return Center(
        child: loading
            ? const SizedBox.square(
                dimension: AppIconSize.lg,
                child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: LivePalette.textMid),
              )
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.people_outline_rounded, size: AppIconSize.xl, color: LivePalette.textSoft),
                const SizedBox(height: AppSpace.xs),
                Text(t('لا يوجد مشاركون بعد', 'Nobody here yet'),
                    textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: LivePalette.textMid)),
              ]),
      );
    }
    return ListView.builder(
      key: const ValueKey('live_side.people'),
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
      itemCount: here.length + (away.isEmpty ? 0 : 1) + away.length,
      itemBuilder: (context, i) {
        if (i < here.length) return LivePersonRow(key: ValueKey(here[i].id), person: here[i]);
        if (i == here.length) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.sm, AppSpace.xs, AppSpace.xxs),
            child: Text(awayTitle ?? t('لم يدخلوا بعد', 'Not here yet'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: LivePalette.textMid, fontWeight: FontWeight.w700)),
          );
        }
        final p = away[i - here.length - 1];
        return LivePersonRow(key: ValueKey(p.id), person: p);
      },
    );
  }
}

class LivePersonRow extends StatefulWidget {
  const LivePersonRow({super.key, required this.person});

  final LivePerson person;

  @override
  State<LivePersonRow> createState() => _LivePersonRowState();
}

class _LivePersonRowState extends State<LivePersonRow> {
  /// The row stays lit while its menu is open.
  bool _open = false;

  Future<void> _menu(BuildContext anchor) async {
    setState(() => _open = true);
    final picked = await showLivePersonMenu(anchor, widget.person.actions);
    if (mounted) setState(() => _open = false);
    picked?.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final row = Container(
      key: ValueKey('live_side.person.${p.id}'),
      constraints: const BoxConstraints(minHeight: AppTouch.primary),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      decoration: BoxDecoration(color: _open ? LivePalette.ink(.06) : null, borderRadius: AppRadius.controlAll),
      child: Row(children: [
        LiveAvatar(
            name: p.name, initials: liveAvatarLetter(p.name), imageUrl: p.imageUrl, size: _kRowAvatar, ring: false, shadow: false),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: LivePalette.textHigh, fontWeight: FontWeight.w700)),
              Text(p.note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context).copyWith(color: LivePalette.textMid)),
            ],
          ),
        ),
        if (p.here) ...[
          if (p.handUp)
            _RowButton(
              id: 'hand.${p.id}',
              icon: Icons.back_hand_outlined,
              label: t('رفع يده', 'Hand up'),
              fill: LivePalette.warning,
              ink: LivePalette.bg,
              onTap: p.onHand,
            ),
          if (p.devices) ...[
            _RowButton(
              id: 'mic.${p.id}',
              icon: p.micOn ? Icons.mic_none_rounded : Icons.mic_off_outlined,
              label: p.onMic == null
                  ? (p.micOn ? t('الميكروفون يعمل', 'Microphone on') : t('الميكروفون مغلق', 'Microphone off'))
                  : (p.micOn ? t('كتم الميكروفون', 'Mute microphone') : t('السماح بالميكروفون', 'Allow microphone')),
              off: !p.micOn,
              onTap: p.onMic,
            ),
            _RowButton(
              id: 'cam.${p.id}',
              icon: p.camOn ? Icons.videocam_outlined : Icons.videocam_off_outlined,
              label: p.onCam == null
                  ? (p.camOn ? t('الكاميرا تعمل', 'Camera on') : t('الكاميرا مغلقة', 'Camera off'))
                  : t('إيقاف الكاميرا', 'Stop camera'),
              off: !p.camOn,
              onTap: p.onCam,
            ),
          ],
          if (p.busy)
            const SizedBox(
              width: _kRowButton + AppSpace.xs,
              child: Center(
                child: SizedBox.square(
                  dimension: AppIconSize.xs,
                  child: CircularProgressIndicator(strokeWidth: AppBorder.focus, color: LivePalette.textMid),
                ),
              ),
            )
          else if (p.actions.isNotEmpty)
            Builder(
              builder: (anchor) => _RowButton(
                id: 'more.${p.id}',
                icon: Icons.more_vert_rounded,
                label: t('إدارة ${p.name}', 'Controls for ${p.name}'),
                onTap: () => _menu(anchor),
              ),
            ),
        ],
      ]),
    );
    final child = p.here ? row : Opacity(opacity: .6, child: row);
    return p.tip == null ? child : Tooltip(message: p.tip!, waitDuration: _kTipWait, child: child);
  }
}

/// A 30 px rounded square in a 38 × 48 target.
class _RowButton extends StatelessWidget {
  const _RowButton({required this.id, required this.icon, required this.label, this.off = false, this.fill, this.ink, this.onTap});

  final String id;
  final IconData icon;
  final String label;

  /// The device is off: red glass.
  final bool off;
  final Color? fill;
  final Color? ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final red = LivePalette.danger;
    final face = SizedBox(
      width: _kRowButton + AppSpace.xs,
      height: AppTouch.min,
      child: Center(
        child: Container(
          width: _kRowButton,
          height: _kRowButton,
          decoration: BoxDecoration(
            color: fill ?? (off ? red.withValues(alpha: .2) : LivePalette.ink(.1)),
            borderRadius: AppRadius.chipAll,
          ),
          child: Icon(icon, size: AppIconSize.sm, color: ink ?? (off ? Color.alphaBlend(LivePalette.ink(.45), red) : LivePalette.textHigh)),
        ),
      ),
    );
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        waitDuration: _kTipWait,
        child: onTap == null
            ? face
            : MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                    key: ValueKey('live_side.$id'), behavior: HitTestBehavior.opaque, onTap: onTap, child: face),
              ),
      ),
    );
  }
}

/// The white menu under a row's ⋮: the picked line, null when dismissed.
Future<LivePersonAction?> showLivePersonMenu(BuildContext anchor, List<LivePersonAction> actions) {
  final box = anchor.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null || actions.isEmpty) return Future.value();
  final rect = MatrixUtils.transformRect(box.getTransformTo(overlay), Offset.zero & box.size);
  return showMenu<LivePersonAction>(
    context: anchor,
    color: anchor.colors.cardBg,
    surfaceTintColor: Colors.transparent,
    elevation: AppSpace.md,
    constraints: const BoxConstraints.tightFor(width: _kMenuWidth),
    menuPadding: const EdgeInsets.all(AppSpace.xs),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.nav)),
    position: RelativeRect.fromLTRB(rect.left, rect.bottom - AppSpace.xxs, overlay.size.width - rect.right, 0),
    items: [
      for (final (i, a) in actions.indexed)
        PopupMenuItem<LivePersonAction>(
          key: ValueKey('live_side.action.${a.id}'),
          value: a,
          height: _kMenuRow,
          padding: EdgeInsets.zero,
          child: _ActionLine(action: a, last: i == actions.length - 1),
        ),
    ],
  );
}

/// The words, then a switch or an icon.
class _ActionLine extends StatelessWidget {
  const _ActionLine({required this.action, required this.last});

  final LivePersonAction action;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = action;
    final ink = a.danger ? c.kit.error.ink : c.kit.ink;
    return Semantics(
      toggled: a.on,
      child: Container(
        constraints: const BoxConstraints(minHeight: _kMenuRow),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
        decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line))),
        child: Row(children: [
          Expanded(
            child: Text(a.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: AppSpace.xs),
          if (a.on != null)
            ExcludeSemantics(child: IgnorePointer(child: AppSwitch(value: a.on!, onChanged: (_) {}, focusable: false)))
          else if (a.icon != null)
            Icon(a.icon, size: AppIconSize.md, color: ink),
        ]),
      ),
    );
  }
}
