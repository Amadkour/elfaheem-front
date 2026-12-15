// lib/features/admin/content/bank_frame.dart — the ONE shape of a content bank's list: the games bank
// (games/admin/v4/bank_page.dart) and the content manager's banks (content_bank_page.dart) draw this card and only bring
// their own filters and rows.
//
//   BankFrame        tabs?, search, filters (2 to 4 in a line; on a phone behind one "Filters" chip), a bar? (what is
//                    ticked), then the rows or their loading / error / empty state, and "Show more"
//   bankStatusTone   the tone of draft | pending_review | approved | rejected
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../adm_kit.dart';

AppTone bankStatusTone(String status) => switch (status) {
      'approved' => AppTone.success,
      'rejected' => AppTone.danger,
      'pending_review' => AppTone.warning,
      _ => AppTone.neutral,
    };

class BankFrame extends StatefulWidget {
  const BankFrame({
    super.key,
    required this.searchHint,
    required this.onSearch,
    required this.rows,
    required this.emptyIcon,
    required this.emptyTitle,
    this.emptyText,
    this.filters = const [],
    this.active = 0,
    this.searched = false,
    this.onClear,
    this.tabs,
    this.trailing = const [],
    this.bar,
    this.loading = false,
    this.moreBusy = false,
    this.hasMore = false,
    this.onMore,
    this.error,
    this.onRetry,
  });

  final String searchHint;
  final ValueChanged<String> onSearch;
  final Widget? tabs, bar;
  final List<Widget> filters, trailing, rows;

  /// How many filters are set (the search apart: [searched]).
  final int active;
  final bool searched;

  /// Clears every filter and the search.
  final VoidCallback? onClear;
  final IconData emptyIcon;
  final String emptyTitle;
  final String? emptyText, error;
  final bool loading, moreBusy, hasMore;
  final VoidCallback? onMore, onRetry;

  @override
  State<BankFrame> createState() => _BankFrameState();
}

class _BankFrameState extends State<BankFrame> {
  bool _open = false;

  /// A new search field after "Clear" (the field owns its text).
  int _cleared = 0;

  void _clear() {
    setState(() => _cleared++);
    widget.onClear?.call();
  }

  List<Widget> _rows(BuildContext context) {
    final w = widget;
    if (w.error != null && w.rows.isEmpty) return [AppErrorState(message: w.error, onRetry: w.onRetry)];
    if (w.loading && w.rows.isEmpty) return const [AppListSkeleton(items: 5, padding: EdgeInsets.zero)];
    if (w.rows.isEmpty) {
      final narrowed = w.active > 0 || w.searched;
      return [
        AppEmpty(
          icon: w.emptyIcon,
          title: narrowed ? 'cm_no_match'.tr : w.emptyTitle,
          message: narrowed ? 'cm_no_match_d'.tr : w.emptyText,
          actionLabel: narrowed && w.onClear != null ? 'cm_clear_filters'.tr : null,
          onAction: narrowed && w.onClear != null ? _clear : null,
        ),
      ];
    }
    return [
      ...w.rows,
      if (w.hasMore)
        Center(
          child: AppButton.secondary(
            key: const ValueKey('bank.more'),
            label: 'cm_show_more'.tr,
            busy: w.moreBusy,
            onPressed: w.moreBusy ? null : w.onMore,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < AppWidth.strip;
      return AdmListCard(children: [
        ?w.tabs,
        AdmToolbar(
          search: AppSearchField(key: ValueKey('bank.search.$_cleared'), hint: w.searchHint, onChanged: w.onSearch),
          trailing: [
            if (narrow && w.filters.isNotEmpty)
              AdmFiltersChip(
                key: const ValueKey('bank.filters'),
                label: 'cm_filters'.tr,
                icon: Icons.tune_rounded,
                count: w.active,
                onTap: () => setState(() => _open = !_open),
              ),
            ...w.trailing,
          ],
        ),
        if (w.filters.isNotEmpty && (!narrow || _open)) _BankFilterGrid(children: w.filters),
        ?w.bar,
        ..._rows(context),
      ]);
    });
  }
}

/// The filters in equal columns: 1 on a very narrow card, up to 4 on a wide one.
class _BankFilterGrid extends StatelessWidget {
  const _BankFilterGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = AppSpace.sm;
        final fit = (box.maxWidth / AppWidth.chip).floor().clamp(1, 4);
        final cols = fit > children.length ? children.length : fit;
        final w = ((box.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
        return Wrap(spacing: gap, runSpacing: gap, children: [for (final c in children) SizedBox(width: w, child: c)]);
      });
}
