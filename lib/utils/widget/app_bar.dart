import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_header.dart';
import 'package:flutter_education_app/features/parent/parent_widgets.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';

class ScreenAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final bool showBack;

  /// Kept for existing callers: every page wears the same header (D-360).
  final Color? background;
  final Color? titleColor;

  /// The page id of the Info button (help entry); null = no button.
  final String? helpPageId;

  const ScreenAppBar({
    super.key,
    required this.title,
    this.actions,
    this.showBack = true,
    this.background,
    this.titleColor,
    this.helpPageId,
    this.compact = false,
    this.subtitle,
    this.onRefresh,
  });

  /// The page's reload: a refresh button in its own colour, first among the actions (D-2862).
  final Future<void> Function()? onRefresh;

  /// One line under the title (a person's name, a context), so the title itself stays short on a phone.
  final String? subtitle;

  /// Tool screens: always the compact height.
  final bool compact;

  AppHeader get _header => AppHeader(
        title: title,
        subtitle: subtitle,
        showBack: showBack,
        compact: compact,
        onRefresh: onRefresh,
        actions: [...?actions, if (helpPageId != null) HelpInfoButton(pageId: helpPageId!)],
      );

  @override
  Size get preferredSize => _header.preferredSize;

  // Follows the app language: Arabic = back button and title on the right, English = on the left.
  @override
  Widget build(BuildContext context) => Directionality(textDirection: Helpers.pageDirection, child: _header);
}
