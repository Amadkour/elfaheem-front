// "Who can use it": the sheet of one feature's per-user access (D-2341). `FeatureUserAccessBody` is plain values
// (mode, chosen people, search results, callbacks) so the layout harness pumps it; `FeatureUserAccessSheet` is the
// stateful wrapper that loads, searches and saves through feature_user_access_api.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'admin_common.dart' show t;
import 'feature_user_access_api.dart';

String featureAccessModeLabel(FeatureAccessMode m) => switch (m) {
      FeatureAccessMode.all => t('الجميع', 'Everyone'),
      FeatureAccessMode.onlyListed => t('هؤلاء فقط', 'Only these people'),
      FeatureAccessMode.allExceptListed => t('الجميع إلا هؤلاء', 'Everyone except these people'),
    };

class FeatureUserAccessBody extends StatelessWidget {
  const FeatureUserAccessBody({
    super.key,
    required this.title,
    required this.mode,
    required this.chosen,
    required this.results,
    required this.searchController,
    required this.onMode,
    required this.onSearch,
    required this.onAdd,
    required this.onRemove,
    required this.onSave,
    this.busy = false,
    this.error,
  });

  final String title;
  final FeatureAccessMode mode;
  final List<FeatureUser> chosen, results;
  final TextEditingController searchController;
  final ValueChanged<FeatureAccessMode> onMode;
  final ValueChanged<String> onSearch;
  final ValueChanged<FeatureUser> onAdd, onRemove;
  final VoidCallback onSave;
  final bool busy;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final listed = mode != FeatureAccessMode.all;
    final chosenIds = {for (final u in chosen) u.id};
    return AppSheetContent(
      title: t('من يستطيع استخدامها', 'Who can use it'),
      subtitle: title,
      icon: Icons.groups_2_outlined,
      footer: AppButton.primary(key: const ValueKey('feat.access.save'), label: t('حفظ', 'Save'), icon: Icons.check_rounded, busy: busy, expand: true, onPressed: onSave),
      children: [
        for (final m in FeatureAccessMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: AppCard(
              key: ValueKey('feat.access.${m.wire}'),
              highlight: m == mode,
              onTap: () => onMode(m),
              child: Row(children: [
                Icon(m == mode ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: m == mode ? c.primary : c.textMedium),
                AppSpace.gapSm,
                Expanded(child: Text(featureAccessModeLabel(m), style: AppType.row(context).copyWith(color: c.textDark))),
              ]),
            ),
          ),
        if (listed) ...[
          AppSpace.gapSm,
          AppSearchField(key: const ValueKey('feat.access.search'), controller: searchController, hint: t('ابحث عن مستخدم بالاسم أو البريد', 'Search a user by name or email'), onChanged: onSearch),
          for (final u in results.where((u) => !chosenIds.contains(u.id)).take(8))
            ListTile(
              key: ValueKey('feat.access.result.${u.id}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(u.username.isNotEmpty ? '@${u.username}' : u.email, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.add_circle_outline_rounded),
              onTap: () => onAdd(u),
            ),
          AppSpace.gapSm,
          if (chosen.isEmpty)
            Text(
              mode == FeatureAccessMode.onlyListed ? t('لم يُضف أحد: لن يستخدمها أحد.', 'Nobody added: nobody can use it.') : t('لم يُضف أحد: الجميع يستخدمها.', 'Nobody added: everyone can use it.'),
              style: AppType.meta(context).copyWith(color: c.textMedium),
            )
          else
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final u in chosen) InputChip(key: ValueKey('feat.access.chip.${u.id}'), label: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis), onDeleted: () => onRemove(u)),
            ]),
        ],
        if (error != null) ...[
          AppSpace.gapSm,
          Text(error!, key: const ValueKey('feat.access.error'), style: AppType.meta(context).copyWith(color: c.danger)),
        ],
      ],
    );
  }
}

/// Loads the feature's access, searches users and saves; [api] is for tests.
class FeatureUserAccessSheet extends StatefulWidget {
  const FeatureUserAccessSheet({super.key, required this.featureKey, required this.title, this.api, this.onSaved});
  final String featureKey, title;
  final ApiClient? api;
  final VoidCallback? onSaved;

  @override
  State<FeatureUserAccessSheet> createState() => _FeatureUserAccessSheetState();
}

class _FeatureUserAccessSheetState extends State<FeatureUserAccessSheet> {
  final _search = TextEditingController();
  FeatureAccessMode _mode = FeatureAccessMode.all;
  final List<FeatureUser> _chosen = [];
  List<FeatureUser> _results = const [];
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final a = await loadFeatureUserAccess(widget.featureKey, api: widget.api);
      if (!mounted) return;
      setState(() {
        _mode = a.mode;
        _chosen
          ..clear()
          ..addAll(a.users);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ApiException.from(e).message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _find(String q) async {
    try {
      final r = await searchFeatureUsers(q, api: widget.api);
      if (mounted && q == _search.text) setState(() => _results = r);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await saveFeatureUserAccess(widget.featureKey, _mode, [for (final u in _chosen) u.id], api: widget.api);
      if (!mounted) return;
      widget.onSaved?.call();
      Navigator.pop(context);
      showAppNotice(t('تم الحفظ', 'Saved'));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = ApiException.from(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(AppSpace.xl), child: Center(child: AppLogoLoader()));
    return FeatureUserAccessBody(
      title: widget.title,
      mode: _mode,
      chosen: _chosen,
      results: _results,
      searchController: _search,
      busy: _busy,
      error: _error,
      onMode: (m) => setState(() => _mode = m),
      onSearch: _find,
      onAdd: (u) => setState(() {
        if (!_chosen.any((x) => x.id == u.id)) _chosen.add(u);
      }),
      onRemove: (u) => setState(() => _chosen.removeWhere((x) => x.id == u.id)),
      onSave: _save,
    );
  }
}

/// Opens the sheet for one feature.
Future<void> showFeatureUserAccess(BuildContext context, {required String featureKey, required String title}) =>
    showAppSheet<void>(context, (_) => FeatureUserAccessSheet(featureKey: featureKey, title: title));
