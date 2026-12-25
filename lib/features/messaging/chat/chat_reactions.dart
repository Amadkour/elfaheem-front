// lib/features/messaging/chat/chat_reactions.dart — reactions on a message (D-2903). Plain values only.
//
//   ChatReactionChips       "emoji count" under a bubble, mine tinted: tap toggles mine, long press says who
//   showChatMessageMenu     ONE card at the bubble: the six emoji, then the message's actions
//   ChatReactorsList        who reacted
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/messaging/chat/chat_models.dart';
import 'package:flutter_education_app/features/messaging/chat/chat_widgets.dart';

class ChatReactionChips extends StatelessWidget {
  const ChatReactionChips({super.key, required this.reactions, this.mine, this.onToggle, this.onWho});
  final List<ChatReaction> reactions;
  final String? mine;
  final ValueChanged<String>? onToggle;
  final VoidCallback? onWho;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
      for (final r in reactions)
        Semantics(
          button: true,
          selected: r.emoji == mine,
          label: '${r.emoji} ${appDigits('${r.count}')}',
          excludeSemantics: true,
          child: Material(
            color: r.emoji == mine ? c.primaryTint : c.cardBg,
            shape: StadiumBorder(side: BorderSide(color: r.emoji == mine ? chatInk(c) : c.divider, width: AppBorder.hairline)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onToggle == null ? onWho : () => onToggle!(r.emoji),
              onLongPress: onWho,
              onSecondaryTap: onWho,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(r.emoji, style: appText(13, h: 1.25)),
                  const SizedBox(width: AppSpace.xxs),
                  Text(appDigits('${r.count}'), style: appText(12, w: FontWeight.w600, c: r.emoji == mine ? c.textDark : c.textMedium, h: 1.25)),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// One entry under the emoji.
typedef ChatMenuEntry = ({IconData icon, String label, bool danger, VoidCallback onTap});

/// The card at [anchor] (the bubble's rectangle on screen): above it when there is room, else below.
Future<void> showChatMessageMenu(
  BuildContext context, {
  required Rect anchor,
  String? myReaction,
  ValueChanged<String>? onReact,
  List<ChatMenuEntry> entries = const [],
}) {
  if (onReact == null && entries.isEmpty) return Future.value();
  HapticFeedback.selectionClick();
  final motion = AppMotion.of(context).fast;
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: context.colors.textDark.withValues(alpha: 0.12),
    transitionDuration: motion,
    transitionBuilder: (_, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: AppMotion.curve), child: child),
    pageBuilder: (dialog, _, _) {
      void close() => Navigator.of(dialog).pop();
      return SafeArea(
        child: LayoutBuilder(builder: (_, box) {
          final origin = MediaQuery.paddingOf(context);
          return CustomSingleChildLayout(
            delegate: _MenuPlace(anchor.shift(Offset(-origin.left, -origin.top))),
            child: ChatMessageMenuCard(
              myReaction: myReaction,
              onReact: onReact == null
                  ? null
                  : (e) {
                      close();
                      onReact(e);
                    },
              entries: [
                for (final e in entries)
                  (
                    icon: e.icon,
                    label: e.label,
                    danger: e.danger,
                    onTap: () {
                      close();
                      e.onTap();
                    }
                  ),
              ],
            ),
          );
        }),
      );
    },
  );
}

class _MenuPlace extends SingleChildLayoutDelegate {
  _MenuPlace(this.anchor);
  final Rect anchor;
  static const _edge = AppSpace.xs;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints.loose(Size(math.max(0, constraints.maxWidth - 2 * _edge), math.max(0, constraints.maxHeight - 2 * _edge)));

  @override
  Offset getPositionForChild(Size size, Size child) {
    // on the bubble's own side of the screen
    final left = anchor.center.dx > size.width / 2 ? anchor.right - child.width : anchor.left;
    final above = anchor.top - child.height - AppSpace.xxs;
    final below = anchor.bottom + AppSpace.xxs;
    final top = above >= _edge ? above : (below + child.height <= size.height - _edge ? below : (size.height - child.height) / 2);
    return Offset(left.clamp(_edge, math.max(_edge, size.width - child.width - _edge)), top);
  }

  @override
  bool shouldRelayout(_MenuPlace old) => old.anchor != anchor;
}

class ChatMessageMenuCard extends StatelessWidget {
  const ChatMessageMenuCard({super.key, this.myReaction, this.onReact, this.entries = const []});
  final String? myReaction;
  final ValueChanged<String>? onReact;
  final List<ChatMenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.cardBg,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(entries.isEmpty ? AppRadius.pill : AppRadius.card), side: BorderSide(color: c.divider, width: AppBorder.hairline)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 6 * 44 + 2 * AppSpace.xxs),
        child: SingleChildScrollView(
          child: IntrinsicWidth(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (onReact != null)
                Padding(
                  padding: const EdgeInsets.all(AppSpace.xxs),
                  child: Row(children: [
                    for (final e in kChatReactions)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: e == myReaction,
                          label: 'chat_react_with'.tr.replaceAll('{emoji}', e),
                          excludeSemantics: true,
                          child: InkResponse(
                            onTap: () => onReact!(e),
                            radius: 24,
                            child: Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: e == myReaction ? c.primaryTint : null),
                              child: Text(e, textScaler: TextScaler.noScaling, style: appText(24, h: 1.2)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              if (onReact != null && entries.isNotEmpty) Divider(height: 1, color: c.divider),
              for (final e in entries)
                InkWell(
                  onTap: e.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                    child: Row(children: [
                      Icon(e.icon, size: AppIconSize.md, color: e.danger ? c.danger : c.textMedium),
                      const SizedBox(width: AppSpace.sm),
                      Flexible(child: Text(e.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w500, c: e.danger ? c.danger : c.textDark))),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class ChatReactorsList extends StatelessWidget {
  const ChatReactorsList({super.key, required this.items});
  final List<ChatReactor> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            AppAvatar(name: r.user?.name ?? '', url: r.user?.imageUrl, size: 36),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(r.mine ? 'chat_you'.tr : (r.user?.name ?? 'ow_a_student'.tr), maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w500, c: c.textDark))),
            const SizedBox(width: AppSpace.xs),
            Text(r.emoji, style: appText(20, h: 1.2)),
          ]),
        ),
    ]);
  }
}
