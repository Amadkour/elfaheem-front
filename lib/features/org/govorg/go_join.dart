// lib/features/org/govorg/go_join.dart — a faculty's public admission page `/gov/join/<org>` (F1-00, F1-04).
// The shared link of the admission cycle: a nominee goes to the activation (after a sign-in), and, while the cycle
// takes applications, anyone may apply with national ID, seat number, total, name and phone. Signed out it makes
// only public calls (`auth: false`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../admin/admin_common.dart' show asBool, asMap, t;
import '../org_page_header.dart' show OrgPushedPage;
import '../org_v3.dart' show orgCall;
import 'go_activation.dart' show GoActivationPending;
import 'go_models.dart';
import 'go_sa_pages.dart' show GoSaActivatePage;

class GoJoinPage extends StatefulWidget {
  const GoJoinPage({super.key, required this.orgId, required this.signedIn, this.client});

  final int orgId;
  final bool signedIn;
  final ApiClient? client;

  @override
  State<GoJoinPage> createState() => _GoJoinPageState();
}

class _GoJoinPageState extends State<GoJoinPage> {
  late final ApiClient _api = widget.client ?? ApiClient();
  late Future<Map<String, dynamic>> _load = _fetch();
  bool _received = false;

  String get _base => '/api/v1/public/govorg/admission/${widget.orgId}';

  Future<Map<String, dynamic>> _fetch() async => asMap(await _api.get(_base, auth: false));

  void _activate() {
    if (widget.signedIn) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => GoSaActivatePage(orgId: widget.orgId)));
      return;
    }
    GoActivationPending.setJoin(widget.orgId);
    showAppNotice(gs('join_sign_in_first'));
    Navigator.of(context).pushNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return OrgPushedPage(
      title: gs('join_title'),
      width: AppWidth.form,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const AppListSkeleton();
          if (snap.hasError) {
            return AppEmpty(
              icon: Icons.school_outlined,
              title: gs('join_unavailable'),
              message: ApiException.from(snap.error!).message,
              actionLabel: t('إعادة المحاولة', 'Try again'),
              onAction: () => setState(() => _load = _fetch()),
            );
          }
          final m = snap.data ?? const {};
          return GoJoinBody(
            orgName: goName('${m['org_name'] ?? ''}', '${m['org_name_en'] ?? ''}'),
            selfApply: asBool(m['self_apply']),
            received: _received,
            onActivate: _activate,
            onApply: (values) async {
              final r = await orgCall(() => _api.post('$_base/apply', body: values, auth: false));
              if (r.ok && mounted) setState(() => _received = true);
            },
          );
        },
      ),
    );
  }
}

/// Plain values, for the layout harness.
class GoJoinBody extends StatefulWidget {
  const GoJoinBody({super.key, required this.orgName, this.selfApply = false, this.received = false, this.onActivate, this.onApply});

  final String orgName;
  final bool selfApply;
  final bool received;
  final VoidCallback? onActivate;
  final Future<void> Function(Map<String, String> values)? onApply;

  @override
  State<GoJoinBody> createState() => _GoJoinBodyState();
}

class _GoJoinBodyState extends State<GoJoinBody> {
  static const _keys = ['national_id', 'name', 'seat_no', 'total', 'phone'];
  final _c = {for (final k in _keys) k: TextEditingController()};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ok => _c.values.every((c) => c.text.trim().isNotEmpty);

  Widget _field(String key, String label, {TextInputType? keyboard}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: AppField(controller: _c[key]!, label: label, keyboard: keyboard, onChanged: (_) => setState(() {})),
      );

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await widget.onApply!({for (final e in _c.entries) e.key: e.value.text.trim()});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
      Text(widget.orgName, style: AppType.pageTitle(context)),
      const SizedBox(height: AppSpace.md),
      AppActionCard(icon: Icons.verified_user_outlined, title: gs('join_activate'), subtitle: gs('join_activate_body'), onTap: () async => widget.onActivate?.call()),
      const SizedBox(height: AppSpace.md),
      if (widget.received)
        AppEmpty(icon: Icons.mark_email_read_outlined, title: gs('join_received'), message: gs('join_received_body'))
      else if (widget.selfApply) ...[
        Text(gs('join_apply'), style: AppType.section(context)),
        Text(gs('join_apply_body'), style: AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        _field('national_id', gs('sa_f_national_id'), keyboard: TextInputType.number),
        _field('name', gs('join_name')),
        _field('seat_no', gs('sa_f_seat_no')),
        _field('total', gs('sa_f_total'), keyboard: const TextInputType.numberWithOptions(decimal: true)),
        _field('phone', gs('sa_mobile'), keyboard: TextInputType.phone),
        AppButton(label: gs('join_send'), busy: _busy, onPressed: !_ok || _busy || widget.onApply == null ? null : _send),
      ],
    ]);
  }
}
