// lib/features/certificates/cert_auto_card.dart — "Automatic sending" (Tea2Certs): which of my courses send their
// certificate by themselves at 100 %.
//
//   CertAutoCard   loads GET /api/v1/teacher/certificates/auto; a switch sends PUT /course-profile/{course}/certificates/
//                  {certificate} {scope, auto_send}. Nothing is drawn without certificates (or on an older server).
//   CertAutoView   the card from plain values
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_switch.dart';

class CertAutoItem {
  const CertAutoItem({required this.courseId, required this.certificateId, required this.name, required this.on, required this.scope});

  final int courseId, certificateId;

  /// The course, with the certificate's title when the course has several.
  final String name;
  final bool on;

  /// lecture · section · both: sent back as it came.
  final String scope;

  static List<CertAutoItem> listOf(Object? r) {
    final rows = [
      for (final x in r is Map && r['items'] is List ? r['items'] as List : const [])
        if (x is Map && x['course_id'] is num && x['certificate_id'] is num) x,
    ];
    final en = AppConfig.lang != 'ar';
    String name(Map x) {
      final a = '${x['course_name'] ?? ''}', e = '${x['course_name_en'] ?? ''}';
      final course = en && e.isNotEmpty ? e : (a.isEmpty ? e : a);
      final many = rows.where((y) => y['course_id'] == x['course_id']).length > 1;
      final title = '${x['title'] ?? ''}';
      return many && title.isNotEmpty ? '$course${en ? ', ' : '، '}$title' : course;
    }

    return [
      for (final x in rows)
        CertAutoItem(
          courseId: (x['course_id'] as num).toInt(),
          certificateId: (x['certificate_id'] as num).toInt(),
          name: name(x),
          on: x['on'] == true,
          scope: '${x['scope'] ?? 'both'}',
        ),
    ];
  }

  CertAutoItem turned(bool v) => CertAutoItem(courseId: courseId, certificateId: certificateId, name: name, on: v, scope: scope);
}

class CertAutoCard extends StatefulWidget {
  const CertAutoCard({super.key, this.api});

  final ApiClient? api;

  @override
  State<CertAutoCard> createState() => _CertAutoCardState();
}

class _CertAutoCardState extends State<CertAutoCard> {
  late final ApiClient _api = widget.api ?? ApiClient();
  List<CertAutoItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = CertAutoItem.listOf(await _api.get('/api/v1/teacher/certificates/auto'));
      if (mounted) setState(() => _items = items);
    } catch (_) {
      // the card stays hidden
    }
  }

  void _put(CertAutoItem x) => setState(() => _items = [for (final y in _items) y.certificateId == x.certificateId ? x : y]);

  Future<void> _turn(CertAutoItem x, bool on) async {
    _put(x.turned(on));
    try {
      await _api.put('/api/v1/course-profile/${x.courseId}/certificates/${x.certificateId}', body: {'scope': x.scope, 'auto_send': on});
    } catch (e) {
      if (mounted) _put(x);
      showAppNotice(apiErrorText(ApiException.from(e)), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => _items.isEmpty
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(top: AppSpace.md), child: CertAutoView(items: _items, onChanged: _turn));
}

class CertAutoView extends StatelessWidget {
  const CertAutoView({super.key, required this.items, required this.onChanged});

  final List<CertAutoItem> items;
  final void Function(CertAutoItem item, bool on) onChanged;

  @override
  Widget build(BuildContext context) => AppCard(
        title: 'w3_auto_title'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('w3_auto_sub'.tr, style: AppType.body(context)),
          AppSpace.gapXs,
          for (final x in items)
            AppSwitchTile(
              key: ValueKey('cert.auto.${x.certificateId}'),
              title: x.name,
              value: x.on,
              onChanged: (v) => onChanged(x, v),
            ),
        ]),
      );
}
