// lib/features/teachers/centers/center_search_sheet.dart — find a centre that is on the platform already and ask to join
// it. The admins say yes or no, so after a request the sheet says what happens next. Nothing found: a new centre with
// the name that was typed.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaNote;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/teachers/centers/center_form_sheet.dart' show CenterMatchRow;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode, teachersErrorText;

/// The search. [onJoined]: a request was sent (the list under the sheet reads again). Answers the typed name when the
/// teacher chose to create that centre, null otherwise.
Future<String?> showCenterSearch(BuildContext context, {CentersApi? api, VoidCallback? onJoined}) =>
    showAppSheet<String>(context, (_) => T2Scope(child: CenterSearchSheet(api: api, onJoined: onJoined)));

class CenterSearchSheet extends StatefulWidget {
  const CenterSearchSheet({super.key, this.api, this.onJoined});

  final CentersApi? api;
  final VoidCallback? onJoined;

  @override
  State<CenterSearchSheet> createState() => _CenterSearchSheetState();
}

class _CenterSearchSheetState extends State<CenterSearchSheet> {
  late final CentersApi _api = widget.api ?? CentersApi();
  String _q = '';
  List<CenterMatch>? _found;
  String? _error;
  int? _joining;
  bool _joined = false;

  /// The latest search: an older answer that arrives late is dropped.
  int _turn = 0;

  Future<void> _search(String text) async {
    final q = text.trim();
    final turn = ++_turn;
    setState(() {
      _q = q;
      _found = null;
      _error = null;
    });
    if (q.length < 2) return;
    try {
      final r = await _api.search(q);
      if (mounted && turn == _turn) setState(() => _found = r);
    } catch (e) {
      if (mounted && turn == _turn) setState(() => _error = teachersErrorText(e));
    }
  }

  Future<void> _join(CenterMatch m) async {
    if (_joining != null) return;
    setState(() => _joining = m.id);
    var ok = true;
    try {
      await _api.join(m.id);
    } catch (e) {
      ok = teachersErrorCode(e) == 'already_linked';
      if (mounted) showAppNotice(teachersErrorText(e), error: true);
    }
    if (ok) widget.onJoined?.call();
    if (!mounted) return;
    setState(() {
      _joining = null;
      if (!ok) return;
      _joined = true;
      _found = [
        for (final x in _found ?? const <CenterMatch>[])
          x.id == m.id ? CenterMatch(id: x.id, name: x.name, area: x.area, linkStatus: 'pending') : x,
      ];
    });
  }

  void _create() => Navigator.of(context).pop(_q);

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final Widget body;
    if (_q.length < 2) {
      body = AppInfoRow(Icons.search_rounded, 'ctr_search_hint'.tr, key: const ValueKey('center.search.hint'));
    } else if (_error != null) {
      body = AppErrorState(message: _error, onRetry: () => _search(_q));
    } else if (found == null) {
      body = const AppListSkeleton(items: 3, padding: EdgeInsets.zero);
    } else if (found.isEmpty) {
      body = AppEmpty(
        icon: Icons.storefront_outlined,
        title: 'ctr_search_none'.tr,
        actionLabel: 'ctr_create'.tr,
        actionIcon: Icons.add_rounded,
        onAction: _create,
      );
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final m in found) ...[
          CenterMatchRow(match: m, busy: _joining == m.id, onTake: _joining != null ? null : () => _join(m)),
          AppSpace.gapXs,
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.ghost(
            key: const ValueKey('center.search.create'),
            label: 'ctr_similar_new'.tr,
            icon: Icons.add_rounded,
            onPressed: _joining != null ? null : _create,
          ),
        ),
      ]);
    }
    return AppSheetContent(
      title: 'ctr_search'.tr,
      icon: Icons.search_rounded,
      children: [
        AppSearchField(key: const ValueKey('center.search'), hint: 'ctr_name'.tr, autofocus: true, onChanged: _search),
        AppSpace.gapSm,
        if (_joined) ...[
          TeaNote(key: const ValueKey('center.search.joined'), icon: Icons.hourglass_top_rounded, text: '${'ctr_joined'.tr}. ${'ctr_pending_note'.tr}'),
          AppSpace.gapSm,
        ],
        body,
      ],
    );
  }
}
