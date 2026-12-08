// Chat sessions, the presentational side (Track E.5): the conversations panel ([RagSessionsPanel] — a bottom sheet
// on phones, a side panel on a wide window — with its rows [RagSessionRow]), the rename dialog ([RagRenameDialog])
// and the thumbs-down sheet ([RagRatingCommentSheet]: reason chips + comment). All take plain values and callbacks; [RagChatView]
// (rag_chat_screen.dart) owns the API calls. Texts come from translation.json (`rag_*` keys).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t, trp;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistantPrefs;
import 'package:flutter_education_app/features/rag/chat/rag_student_chat.dart' show RagGrapeButton;
import 'package:flutter_education_app/features/rag/rag_chat.dart';
import 'package:flutter_education_app/features/rag/rag_learning.dart' show RagDownVote, chatReasonLabel, chatReasons;

/// The asker's conversations, newest first, with New chat on top and the retention notice at the bottom.
/// [currentId] is highlighted; tapping a row opens it, its menu (and a long press) renames or deletes it.
class RagSessionsPanel extends StatelessWidget {
  const RagSessionsPanel({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onNew,
    this.currentId,
    this.retentionDays,
    this.onRename,
    this.onDelete,
    this.onClose,
    this.loading = false,
    this.now,
    this.student = false,
    this.aside = false,
  });
  final List<RagConversation> items;
  final int? currentId;
  final int? retentionDays;
  final ValueChanged<RagConversation> onOpen;
  final VoidCallback onNew;
  final ValueChanged<RagConversation>? onRename;
  final ValueChanged<RagConversation>? onDelete;

  /// Shown as a close button (the bottom sheet closes itself; the side panel hides).
  final VoidCallback? onClose;
  final bool loading;

  /// For tests: the instant the relative times count from.
  final DateTime? now;

  /// The student's assistant (Stu1Comm history sheet): a plain title with a round close button, one violet New chat
  /// button, and rows of a title over its date.
  final bool student;

  /// With [student], the wide window's side column: New chat on top, the list, and the floating-button tile at the foot
  /// (it fills the height it is given).
  final bool aside;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final retention = retentionText(retentionDays, AppConfig.lang);
    if (student && aside) return _asideBody(context);
    if (student) return _studentBody(context, retention);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.xxs, AppSpace.xxs),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('rag_chats'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ),
          ),
          AppIconButton(tooltip: 'rag_new_chat'.tr, onPressed: onNew, icon: Icons.add_comment_outlined, variant: AppIconButtonVariant.tonal),
          if (onClose != null) AppIconButton(tooltip: MaterialLocalizations.of(context).closeButtonLabel, onPressed: onClose, icon: Icons.close_rounded),
        ]),
      ),
      Flexible(
        child: loading
            ? const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xxs, AppSpace.sm, AppSpace.xs))
            : items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.md),
                    child: AppEmpty(icon: Icons.forum_outlined, title: 'rag_chats_empty'.tr, actionLabel: 'rag_new_chat'.tr, onAction: onNew))
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.xs),
                    itemCount: items.length,
                    itemBuilder: (_, i) => RagSessionRow(
                        item: items[i],
                        current: items[i].id == currentId,
                        now: now,
                        onTap: () => onOpen(items[i]),
                        onRename: onRename == null ? null : () => onRename!(items[i]),
                        onDelete: onDelete == null ? null : () => onDelete!(items[i]))),
      ),
      if (retention.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.auto_delete_outlined, size: AppIconSize.sm, color: c.textLight),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(retention, style: AppType.meta(context).copyWith(color: c.textLight))),
          ]),
        ),
    ]);
  }

  Widget _asideBody(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.xxs, vertical: AppSpace.md + AppSpace.hair),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RagGrapeButton(label: 'rag_new_chat'.tr, icon: Icons.add_rounded, onTap: onNew),
        const SizedBox(height: AppSpace.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          child: Text('rag_chats'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
        const SizedBox(height: AppSpace.xxs),
        Expanded(
          child: loading
              ? const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero)
              : items.isEmpty
                  ? AppEmpty(icon: Icons.forum_outlined, title: 'rag_chats_empty'.tr)
                  : ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: items.length,
                      itemBuilder: (_, i) => RagSessionRow(
                          item: items[i],
                          student: true,
                          current: items[i].id == currentId,
                          now: now,
                          onTap: () => onOpen(items[i]),
                          onRename: onRename == null ? null : () => onRename!(items[i]),
                          onDelete: onDelete == null ? null : () => onDelete!(items[i]))),
        ),
        const SizedBox(height: AppSpace.sm),
        const _BubbleTile(),
      ]),
    );
  }

  Widget _studentBody(BuildContext context, String retention) {
    final c = context.colors;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.md, AppSpace.ml, AppSpace.md),
        child: Row(children: [
          Expanded(
            child: Semantics(header: true, child: Text('rag_chats_title'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context))),
          ),
          if (onClose != null) ...[
            const SizedBox(width: AppSpace.sm),
            AppIconButton(tooltip: MaterialLocalizations.of(context).closeButtonLabel, onPressed: onClose, icon: Icons.close_rounded),
          ],
        ]),
      ),
      Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.md, AppSpace.ml, AppSpace.sm),
        child: RagGrapeButton(label: 'rag_new_chat'.tr, onTap: onNew),
      ),
      Flexible(
        child: loading
            ? const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.xxs, AppSpace.ml, AppSpace.xs))
            : items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.md),
                    child: AppEmpty(icon: Icons.forum_outlined, title: 'rag_chats_empty'.tr))
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(AppSpace.ml, 0, AppSpace.ml, AppSpace.md),
                    itemCount: items.length,
                    itemBuilder: (_, i) => RagSessionRow(
                        item: items[i],
                        student: true,
                        current: items[i].id == currentId,
                        now: now,
                        onTap: () => onOpen(items[i]),
                        onRename: onRename == null ? null : () => onRename!(items[i]),
                        onDelete: onDelete == null ? null : () => onDelete!(items[i]))),
      ),
      if (retention.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.xxs, AppSpace.ml, AppSpace.md),
          child: Text(retention, style: AppType.meta(context).copyWith(color: c.textLight)),
        ),
    ]);
  }
}

/// "Floating assistant button" at the foot of the side column: its name, where it shows, and the switch.
class _BubbleTile extends StatelessWidget {
  const _BubbleTile();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: AppAssistantPrefs.instance,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.control), border: Border.all(color: c.kit.line, width: AppBorder.hairline)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.xxs, vertical: AppSpace.sm),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('assistant_bubble_show'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                Text('assistant_bubble_show_sub'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            AppSwitch(
              value: !AppAssistantPrefs.instance.bubbleHidden,
              onChanged: (v) => AppAssistantPrefs.instance.setBubbleHidden(!v),
              semanticLabel: 'assistant_bubble_show'.tr,
            ),
          ]),
        ),
      ),
    );
  }
}

/// One conversation: title, when its last question was, how many turns; the current one is tinted.
class RagSessionRow extends StatelessWidget {
  const RagSessionRow({super.key, required this.item, required this.onTap, this.current = false, this.onRename, this.onDelete, this.now, this.student = false});

  /// The student's sheet: a title over its date, the open chat on the violet tint, the menu on a long press only.
  final bool student;
  final RagConversation item;
  final bool current;
  final VoidCallback onTap;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final meta = [
      if (item.lastAt != null) ragRelativeTime(item.lastAt, now: now),
      if (item.turns > 0) trp('rag_turns', {'n': item.turns}),
    ].join(' · ');
    final menu = onRename != null || onDelete != null;
    if (student) {
      final grape = c.kit.accent(AppAccent.grape);
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
        child: Material(
          color: current ? grape.tint : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.control + AppSpace.hair),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.control + AppSpace.hair),
            onTap: onTap,
            onLongPress: menu ? () => _menuAt(context, null) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm + AppSpace.xxs),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(item.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: current ? grape.ink : c.textDark, fontWeight: current ? FontWeight.w600 : FontWeight.w500)),
                  if (item.lastAt != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(appDigits(ragRelativeTime(item.lastAt, now: now)), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
    }
    // the open conversation wears the selection tone (the emerald tint), the others sit on the panel
    return Material(
      color: current ? Color.alphaBlend(c.primaryTint, c.cardBg) : Colors.transparent,
      borderRadius: AppRadius.controlAll,
      child: InkWell(
        borderRadius: AppRadius.controlAll,
        onTap: onTap,
        onLongPress: menu ? () => _menuAt(context, null) : null,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
          child: Row(children: [
            Icon(current ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded, size: AppIconSize.md, color: current ? appInk(context, c.primary) : c.textLight),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(item.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: AppType.row(context).copyWith(fontWeight: current ? FontWeight.w600 : FontWeight.w500)),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs / 2),
                  Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
                ],
              ]),
            ),
            if (menu)
              PopupMenuButton<String>(
                  tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
                  padding: EdgeInsets.zero,
                  onSelected: _pick,
                  itemBuilder: (_) => _entries(context, c),
                  icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textLight))
            else
              const SizedBox(width: AppSpace.xs),
          ]),
        ),
      ),
    );
  }

  List<PopupMenuEntry<String>> _entries(BuildContext context, ThemeConfigProvider c) => [
        if (onRename != null)
          PopupMenuItem(
              value: 'rename',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.edit_outlined, size: AppIconSize.md),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text('rag_chat_rename'.tr, overflow: TextOverflow.ellipsis)),
              ])),
        if (onDelete != null)
          PopupMenuItem(
              value: 'delete',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.delete_outline_rounded, size: AppIconSize.md, color: appInk(context, c.danger)),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text('rag_chat_delete'.tr, overflow: TextOverflow.ellipsis, style: TextStyle(color: appInk(context, c.danger)))),
              ])),
      ];

  void _pick(String? v) {
    if (v == 'rename') onRename?.call();
    if (v == 'delete') onDelete?.call();
  }

  /// The long-press menu, beside the row (the overflow button has its own PopupMenuButton).
  Future<void> _menuAt(BuildContext context, Offset? global) async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final at = global ?? box.localToGlobal(box.size.center(Offset.zero));
    final pick = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(at.dx, at.dy, overlay.size.width - at.dx, overlay.size.height - at.dy),
        items: _entries(context, context.colors));
    _pick(pick);
  }
}

/// "Chat title" with the current title to edit; pops the new title (trimmed), null when cancelled.
class RagRenameDialog extends StatefulWidget {
  const RagRenameDialog({super.key, required this.title});
  final String title;

  static Future<String?> show(BuildContext context, String title) =>
      showAppDialog<String>(context, title: 'rag_chat_rename'.tr, body: RagRenameDialog(title: title));

  @override
  State<RagRenameDialog> createState() => _RagRenameDialogState();
}

class _RagRenameDialogState extends State<RagRenameDialog> {
  late final _ctrl = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final v = _ctrl.text.trim();
    if (v.isEmpty) return;
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    return Directionality(
      textDirection: pageDirection,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppField(controller: _ctrl, label: 'rag_chat_title'.tr, onSubmitted: (_) => _save()),
        AppSpace.gapMd,
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          AppButton.ghost(label: l.cancelButtonLabel, onPressed: () => Navigator.of(context).pop()),
          AppSpace.gapSm,
          AppButton.primary(label: l.saveButtonLabel, onPressed: _save),
        ]),
      ]),
    );
  }
}

/// After a thumbs-down: why (reason chips, Track F — one or none) and an optional comment. Pops a [RagDownVote] on
/// Send (the comment possibly empty) and on Skip (the picked reason, no comment); a dismissed sheet pops null — the
/// caller sends the rating either way. [reasons] false (an older server) shows the comment only.
class RagRatingCommentSheet extends StatefulWidget {
  const RagRatingCommentSheet({super.key, this.reasons = true});
  final bool reasons;

  @override
  State<RagRatingCommentSheet> createState() => _RagRatingCommentSheetState();
}

class _RagRatingCommentSheetState extends State<RagRatingCommentSheet> {
  final _ctrl = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() => Navigator.of(context).pop(RagDownVote(reason: _reason, comment: _ctrl.text.trim()));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.md + AppSpace.xxs, AppSpace.xxs, AppSpace.md + AppSpace.xxs, AppSpace.md),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.xxs, end: AppSpace.xs),
            child: Icon(Icons.thumb_down_alt_outlined, color: appInk(context, c.danger), size: AppIconSize.md),
          ),
          Expanded(
            child: Semantics(header: true, child: Text('rag_feedback_title'.tr, style: AppType.section(context))),
          ),
        ]),
        if (widget.reasons) ...[
          const SizedBox(height: AppSpace.md),
          Text(t('ما المشكلة؟', 'What was wrong?'), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final r in chatReasons)
              AppChoiceChip(label: chatReasonLabel(r), selected: _reason == r, onTap: () => setState(() => _reason = _reason == r ? null : r)),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        EnterSubmits(onSubmit: _send, child: AppField(controller: _ctrl, label: 'rag_feedback_hint'.tr, maxLines: 4)),
        const SizedBox(height: AppSpace.xxs),
        AppButtonRow(
          primary: AppButton.primary(label: 'rag_feedback_send'.tr, icon: Icons.send_rounded, onPressed: _send),
          secondary: [AppButton.ghost(label: 'rag_feedback_skip'.tr, onPressed: () => Navigator.of(context).pop(RagDownVote(reason: _reason)))],
        ),
      ]),
    );
  }
}
