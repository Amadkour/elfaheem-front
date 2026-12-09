// The session's history: who decided what, old to new, when. Every decision the server logged, newest first, a page at a
// time, including ignoring and retaking. Also the corrected sheet's download, used by every screen of the run.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show p8SaveBytes;
import 'package:flutter_education_app/features/exams/hub/revision/revision_api.dart';
import 'package:flutter_education_app/features/exams/hub/revision/revision_models.dart';
import 'package:flutter_education_app/features/exams/hub/revision/revision_wizard_steps.dart' show revisionAccent;
import '../tea_sections.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// `sheet.xlsx`: the teacher's own file with the applied changes written in.
Future<bool> downloadCorrectedSheet(RevisionApi api, RevisionSession s) async {
  try {
    final bytes = await api.sheetFile(s.id);
    await p8SaveBytes(bytes, 'corrected-sheet-${s.id}.xlsx', mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    showAppNotice(t('نُزّل الملف المصحّح', 'The corrected sheet was downloaded'));
    return true;
  } catch (e) {
    showAppNotice(ApiException.from(e).message, error: true);
    return false;
  }
}

class RevisionHistoryScreen extends StatelessWidget {
  const RevisionHistoryScreen({super.key, required this.sessionId, this.api});
  final int sessionId;
  final RevisionApi? api;

  @override
  Widget build(BuildContext context) => T2Scope(child: _RevisionHistoryPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _RevisionHistoryPage extends StatefulWidget {
  const _RevisionHistoryPage(this.page);
  final RevisionHistoryScreen page;

  @override
  State<_RevisionHistoryPage> createState() => _RevisionHistoryScreenState();
}

class _RevisionHistoryScreenState extends State<_RevisionHistoryPage> {
  late final RevisionApi _api = widget.page.api ?? RevisionApi();
  final _items = <RevisionHistoryItem>[];
  int? _next;
  bool _loading = true, _more = false, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    setState(() {
      if (more) {
        _more = true;
      } else {
        _loading = _items.isEmpty;
        _failed = false;
      }
    });
    final p = await _api.history(widget.page.sessionId, before: more ? _next : null);
    if (!mounted) return;
    setState(() {
      _loading = _more = false;
      if (p == null) {
        if (!more) _failed = true;
        return;
      }
      if (!more) _items.clear();
      _items.addAll(p.items);
      _next = p.nextBefore;
    });
    if (p == null && more) showAppNotice(t('تعذّر تحميل المزيد', 'Could not load more'), error: true);
  }

  @override
  Widget build(BuildContext context) {
    return TeaPage(
      bar: t('سجل القرارات', 'Decision history'),
      barActions: [AppRefreshAction(onRefresh: _load)],
      title: t('سجل القرارات', 'Decision history'),
      subtitle: t('كل قرار في هذه المراجعة مع صاحبه ووقته', 'Every decision of this revision, with who and when'),
      width: AppWidth.reading,
      onRefresh: _load,
      children: [
        AppCard(
          child: _loading
              ? const SizedBox(height: 320, child: AppListSkeleton(items: 6))
              : _failed
                  ? AppEmpty(icon: Icons.cloud_off_rounded, title: t('تعذّر تحميل السجل', 'The history could not be loaded'), actionLabel: t('إعادة المحاولة', 'Try again'), onAction: _load)
                  : _items.isEmpty
                      ? AppEmpty(icon: Icons.history_rounded, title: t('لا قرارات بعد', 'No decisions yet'), message: t('كل تحديث أو تجاهل أو إعادة تصوير يظهر هنا مع صاحبه ووقته.', 'Every update, ignore or retake appears here with who did it and when.'))
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                          for (final x in _items) RevisionHistoryTile(key: ValueKey('rv.history.${x.id}'), item: x, last: x == _items.last),
                          if (_next != null)
                            Center(child: AppButton.link(key: const ValueKey('rv.history.more'), label: t('تحميل المزيد', 'Load more'), icon: Icons.expand_more_rounded, onPressed: _more ? null : () => _load(more: true))),
                        ]),
        ),
      ],
    );
  }
}

class RevisionHistoryTile extends StatelessWidget {
  const RevisionHistoryTile({super.key, required this.item, this.last = true});
  final bool last;
  final RevisionHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = revisionChangeText(item);
    final (icon, tone) = switch (item.action) {
      'apply' => (Icons.check_circle_outline_rounded, c.success),
      'keep' => (Icons.lock_outline_rounded, c.textMedium),
      'retake' => (Icons.replay_rounded, c.warning),
      'dismiss' => (Icons.close_rounded, c.textMedium),
      _ => (Icons.edit_outlined, revisionAccent(context)),
    };
    final who = [
      if ((item.byName ?? '').isNotEmpty) item.byName!,
      if (item.at != null) AppTime.dateTime(item.at!),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIconBox(icon: icon, tone: teaTone(context, tone), size: TeaRow.glyph),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((item.studentName ?? '').isNotEmpty ? item.studentName! : t('ورقة بلا طالب', 'Paper with no student'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            Text(revisionActionLabel(item.action), style: AppType.row(context)),
            if (change.isNotEmpty) Text(change, textDirection: TextDirection.ltr, style: AppType.figure(context).copyWith(color: revisionAccent(context))),
            if (item.reason != null) Text(item.reason!, style: AppType.meta(context)),
            if (who.isNotEmpty) Text(who, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}
