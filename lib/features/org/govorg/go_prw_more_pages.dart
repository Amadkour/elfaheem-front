// lib/features/org/govorg/go_prw_more_pages.dart — the Phase 9 screens added after the first pass (a `part` of
// go_prw_pages.dart, so it shares its private card / chip helpers): the receive wizard and the committee decision, the
// KPI page, the thresholds / matrix / controllers settings, suppliers, and the case actions (budget, committees,
// sessions, offers, award, complaint, order). Every body takes plain values; money and award steps ask appConfirm.
part of 'go_prw_pages.dart';

// ═════ a plain-values form sheet (pickers, never typed ids) ═════

enum PwKind { text, multiline, number, date, flag, choice, person, people }

class PwFormField {
  const PwFormField(this.key, this.label, this.kind, {this.required = false, this.options = const [], this.initial, this.helper});

  final String key;
  final String label;
  final PwKind kind;
  final bool required;
  final List<(String, String)> options;

  /// text → String, number → num, date → ISO string, flag → bool, choice → key, person → (id, name), people → List of (id, name).
  final Object? initial;
  final String? helper;
}

String _isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PwFormSheet extends StatefulWidget {
  const PwFormSheet({super.key, required this.title, required this.fields, this.saveLabel, this.onPick});

  final String title;
  final List<PwFormField> fields;
  final String? saveLabel;

  /// Opens the people picker (the ids already chosen are left out); null when dismissed.
  final Future<(int, String)?> Function(Set<int> exclude)? onPick;

  @override
  State<PwFormSheet> createState() => _PwFormSheetState();
}

class _PwFormSheetState extends State<PwFormSheet> {
  final _ctl = <String, TextEditingController>{};
  final _val = <String, Object?>{};

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      switch (f.kind) {
        case PwKind.text || PwKind.multiline || PwKind.number:
          final i = f.initial;
          _ctl[f.key] = TextEditingController(text: i == null ? '' : (i is num ? pwQty(i.toDouble()) : '$i'));
        case PwKind.flag:
          _val[f.key] = f.initial == true;
        case PwKind.choice:
          _val[f.key] = f.initial ?? (f.options.isEmpty ? null : f.options.first.$1);
        case PwKind.people:
          _val[f.key] = <(int, String)>[...((f.initial as List<(int, String)>?) ?? const <(int, String)>[])];
        case PwKind.date || PwKind.person:
          _val[f.key] = f.initial;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready {
    for (final f in widget.fields) {
      if (!f.required) continue;
      switch (f.kind) {
        case PwKind.text || PwKind.multiline:
          if (_ctl[f.key]!.text.trim().isEmpty) return false;
        case PwKind.number:
          if (double.tryParse(_ctl[f.key]!.text.trim()) == null) return false;
        case PwKind.people:
          if ((_val[f.key] as List).isEmpty) return false;
        case PwKind.date || PwKind.person || PwKind.choice:
          if (_val[f.key] == null) return false;
        case PwKind.flag:
          break;
      }
    }
    return true;
  }

  Map<String, dynamic> _result() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      switch (f.kind) {
        case PwKind.text || PwKind.multiline:
          final s = _ctl[f.key]!.text.trim();
          if (s.isNotEmpty) out[f.key] = s;
        case PwKind.number:
          final v = double.tryParse(_ctl[f.key]!.text.trim());
          if (v != null) out[f.key] = v;
        case PwKind.flag:
          out[f.key] = _val[f.key] == true;
        case PwKind.person:
          final p = _val[f.key] as (int, String)?;
          if (p != null) out[f.key] = p.$1;
        case PwKind.people:
          out[f.key] = [for (final p in _val[f.key] as List<(int, String)>) p.$1];
        case PwKind.date || PwKind.choice:
          if (_val[f.key] != null) out[f.key] = _val[f.key];
      }
    }
    return out;
  }

  Widget _field(PwFormField f) {
    switch (f.kind) {
      case PwKind.text || PwKind.multiline || PwKind.number:
        return AppField(
          controller: _ctl[f.key]!,
          label: f.label,
          helper: f.helper,
          required: f.required,
          maxLines: f.kind == PwKind.multiline ? 3 : 1,
          keyboard: f.kind == PwKind.number ? const TextInputType.numberWithOptions(decimal: true) : null,
          onChanged: (_) => setState(() {}),
        );
      case PwKind.date:
        final v = _val[f.key] as String?;
        return AppButton(
          label: '${f.label}: ${v == null ? gs('pw_pick_date') : goDate(v)}',
          variant: AppButtonVariant.secondary,
          icon: Icons.event_rounded,
          onPressed: () async {
            final now = DateTime.now();
            final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 5), initialDate: v == null ? now : (DateTime.tryParse(v) ?? now));
            if (d != null) setState(() => _val[f.key] = _isoDay(d));
          },
        );
      case PwKind.flag:
        return AppSwitchTile(title: f.label, value: _val[f.key] == true, onChanged: (v) => setState(() => _val[f.key] = v));
      case PwKind.choice:
        return AppDropdown<String>(
          value: _val[f.key] as String?,
          decoration: InputDecoration(labelText: f.label),
          items: [for (final (k, label) in f.options) DropdownMenuItem(value: k, child: Text(label, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _val[f.key] = v),
        );
      case PwKind.person:
        final p = _val[f.key] as (int, String)?;
        return AppButton(
          label: '${f.label}: ${p?.$2 ?? gs('pw_pick_person')}',
          variant: AppButtonVariant.secondary,
          icon: Icons.person_search_rounded,
          onPressed: widget.onPick == null
              ? null
              : () async {
                  final r = await widget.onPick!(const {});
                  if (r != null) setState(() => _val[f.key] = r);
                },
        );
      case PwKind.people:
        final xs = _val[f.key] as List<(int, String)>;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(f.label, style: AppType.bodyStrong(context)),
          if (f.helper != null) Text(f.helper!, style: AppType.meta(context)),
          _gap,
          if (xs.isNotEmpty)
            _chips([
              for (final p in xs)
                InputChip(label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 200), child: Text(p.$2, overflow: TextOverflow.ellipsis)), onDeleted: () => setState(() => xs.remove(p))),
            ]),
          _gap,
          AppButton(
            label: gs('pw_add_person'),
            variant: AppButtonVariant.secondary,
            icon: Icons.person_add_alt_1_rounded,
            onPressed: widget.onPick == null
                ? null
                : () async {
                    final r = await widget.onPick!({for (final p in xs) p.$1});
                    if (r != null) setState(() => xs.add(r));
                  },
          ),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetContent(title: widget.title, children: [
        for (final f in widget.fields) ...[_field(f), _gap],
        AppButtonRow(
          primary: AppButton(label: widget.saveLabel ?? gs('pw_save'), onPressed: _ready ? () => Navigator.of(context).pop(_result()) : null),
          secondary: [AppButton(label: gs('pw_cancel'), variant: AppButtonVariant.ghost, onPressed: () => Navigator.of(context).pop())],
        ),
      ]);
}

Future<(int, String)?> _pickPerson(BuildContext context, int orgId, Set<int> exclude) async {
  final u = await pickGovPerson(context, orgId, title: gs('pw_pick_person'), excludeIds: exclude);
  return u == null ? null : (u.id, u.name);
}

Future<Map<String, dynamic>?> _form(BuildContext context, int orgId, String title, List<PwFormField> fields, {String? save}) =>
    showAppSheet<Map<String, dynamic>>(context, (ctx) => PwFormSheet(title: title, fields: fields, saveLabel: save, onPick: (ex) => _pickPerson(ctx, orgId, ex)));

// ═════ the receive wizard (screen 2): source → quantities → provisional receipt ═════

class GoReceiveWizardBody extends StatefulWidget {
  const GoReceiveWizardBody({super.key, required this.warehouses, required this.orders, required this.items, this.onSave});

  final List<(int, String)> warehouses;
  final List<PwOpenOrder> orders;
  final List<PwItem> items;
  final void Function(Map<String, dynamic> body)? onSave;

  @override
  State<GoReceiveWizardBody> createState() => _GoReceiveWizardBodyState();
}

class _GoReceiveWizardBodyState extends State<GoReceiveWizardBody> {
  static const _sources = ['supply_order', 'university_transfer', 'donation', 'imprest_purchase'];
  int _step = 0;
  String _source = 'supply_order';
  int? _warehouse;
  int? _order;
  final _qty = <int, TextEditingController>{};
  final _invoice = TextEditingController();

  @override
  void initState() {
    super.initState();
    _warehouse = widget.warehouses.isEmpty ? null : widget.warehouses.first.$1;
    if (widget.orders.isEmpty) _source = 'donation';
  }

  @override
  void dispose() {
    for (final c in _qty.values) {
      c.dispose();
    }
    _invoice.dispose();
    super.dispose();
  }

  PwItem _item(int id) => widget.items.firstWhere((i) => i.id == id, orElse: () => PwItem(id: id, name: '#$id'));

  PwOpenOrder? get _openOrder => widget.orders.where((o) => o.id == _order).firstOrNull;

  List<int> get _lineIds => _qty.keys.toList();

  double _q(int id) => double.tryParse(_qty[id]?.text.trim() ?? '') ?? 0;

  bool get _stepOk => switch (_step) {
        0 => _warehouse != null && (_source != 'supply_order' || _order != null),
        _ => _lineIds.any((id) => _q(id) > 0),
      };

  void _resetLines() {
    for (final c in _qty.values) {
      c.dispose();
    }
    _qty.clear();
    final o = _openOrder;
    if (_source == 'supply_order' && o != null) {
      for (final (id, owed) in o.lines) {
        _qty[id] = TextEditingController(text: owed > 0 ? pwQty(owed) : '');
      }
    }
  }

  Future<void> _addItem() async {
    final left = [for (final i in widget.items) if (!_qty.containsKey(i.id)) i];
    final k = await showAppDialog<int>(
      context,
      title: gs('pw_pick_item'),
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final i in left) ListTile(title: Text(i.name, overflow: TextOverflow.ellipsis), subtitle: Text(i.uom), onTap: () => Navigator.pop(context, i.id)),
          ]),
        ),
      ),
    );
    if (k != null) setState(() => _qty[k] = TextEditingController());
  }

  Map<String, dynamic> _body() => {
        'source': _source,
        'warehouse_id': _warehouse,
        if (_source == 'supply_order') 'order_id': _order,
        if (_invoice.text.trim().isNotEmpty) 'invoice_ref': _invoice.text.trim(),
        'lines': [
          for (final id in _lineIds)
            if (_q(id) > 0) {'catalog_id': id, 'delivered': _q(id)},
        ],
      };

  @override
  Widget build(BuildContext context) {
    final steps = [gs('pw_rw_source'), gs('pw_rw_qty'), gs('pw_rw_review')];
    return ListView(padding: _pad, children: [
      Text(gs('pw_step_of').replaceAll('{n}', '${_step + 1}').replaceAll('{t}', '${steps.length}'), style: AppType.meta(context)),
      LinearProgressIndicator(value: (_step + 1) / steps.length, minHeight: AppSpace.xs),
      _gap,
      _section(context, steps[_step]),
      if (_step == 0) ...[
        AppDropdown<String>(
          value: _source,
          decoration: InputDecoration(labelText: gs('pw_rw_source')),
          items: [for (final s in _sources) DropdownMenuItem(value: s, child: Text(_l('pw_src_$s', s), overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() {
            _source = v ?? _source;
            _order = null;
            _resetLines();
          }),
        ),
        _gap,
        if (widget.warehouses.length > 1) ...[
          AppDropdown<int>(
            value: _warehouse,
            decoration: InputDecoration(labelText: gs('pw_warehouse')),
            items: [for (final (id, name) in widget.warehouses) DropdownMenuItem(value: id, child: Text(name, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _warehouse = v),
          ),
          _gap,
        ],
        if (_source == 'supply_order')
          widget.orders.isEmpty
              ? Text(gs('pw_no_open_orders'), style: AppType.meta(context))
              : AppDropdown<int>(
                  value: _order,
                  decoration: InputDecoration(labelText: gs('pw_rw_order')),
                  items: [for (final o in widget.orders) DropdownMenuItem(value: o.id, child: Text('#${o.id} · ${o.supplier}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() {
                    _order = v;
                    _resetLines();
                  }),
                ),
      ],
      if (_step == 1) ...[
        for (final id in _lineIds)
          _card(context, [
            Row(children: [
              Expanded(child: Text(_item(id).name, style: AppType.bodyStrong(context))),
              if (_source != 'supply_order') IconButton(tooltip: gs('pw_remove'), icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _qty.remove(id)?.dispose())),
            ]),
            _gap,
            AppField(
              controller: _qty[id]!,
              label: '${gs('pw_delivered')} (${_item(id).uom})',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
          ]),
        if (_source != 'supply_order') AppButton(label: gs('pw_add_item'), variant: AppButtonVariant.secondary, icon: Icons.add_rounded, onPressed: widget.items.isEmpty ? null : _addItem),
        _gap,
        AppField(controller: _invoice, label: gs('pw_invoice_ref')),
      ],
      if (_step == 2) ...[
        _card(context, [
          _chips([
            AppStatusBadge(label: _l('pw_src_$_source', _source), tone: AppTone.info, dense: true),
            if (_order != null) AppStatusBadge(label: '#$_order', dense: true),
          ]),
          _gap,
          for (final id in _lineIds)
            if (_q(id) > 0) Text('${_item(id).name} × ${pwQty(_q(id))} ${_item(id).uom}', style: AppType.body(context)),
          if (_invoice.text.trim().isNotEmpty) Text('${gs('pw_invoice_ref')}: ${_invoice.text.trim()}', style: AppType.meta(context)),
        ]),
        Text(gs('pw_rw_note'), style: AppType.meta(context)),
      ],
      _gap,
      AppButtonRow(
        primary: _step < 2
            ? AppButton(label: gs('pw_next'), onPressed: _stepOk ? () => setState(() => _step++) : null)
            : AppButton(label: gs('pw_rw_save'), onPressed: widget.onSave == null ? null : () => widget.onSave!(_body())),
        secondary: [if (_step > 0) AppButton(label: gs('pw_back'), variant: AppButtonVariant.ghost, onPressed: () => setState(() => _step--))],
      ),
    ]);
  }
}

class GoReceiveWizardPage extends StatelessWidget {
  const GoReceiveWizardPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_rw_title'),
      width: AppWidth.reading,
      child: GoLoader<(PwReceiptsData, List<PwItem>, PwShelves)>(
        load: () async => (await api.receiptsData(), await api.items(), await api.shelves()),
        builder: (context, d, _) => GoReceiveWizardBody(
          warehouses: d.$3.warehouses,
          orders: d.$1.orders,
          items: d.$2,
          onSave: (body) async {
            if ((await orgCall(() => api.createReceipt(body), ok: gs('pw_receipt_saved'))).ok && context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}

// ═════ the committee decision on a provisional receipt (PRW-R14 – R17) ═════

class GoReceiptDecisionBody extends StatefulWidget {
  const GoReceiptDecisionBody({super.key, required this.receipt, this.onCommittee, this.onDecide});

  final PwReceiptDecision receipt;
  final VoidCallback? onCommittee;
  final void Function(Map<String, dynamic> body)? onDecide;

  @override
  State<GoReceiptDecisionBody> createState() => _GoReceiptDecisionBodyState();
}

class _GoReceiptDecisionBodyState extends State<GoReceiptDecisionBody> {
  final _acc = <int, TextEditingController>{};
  final _ded = <int, TextEditingController>{};
  final _why = <int, TextEditingController>{};
  final _consent = <int, bool>{};
  final _minutes = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final l in widget.receipt.lines) {
      _acc[l.catalogId] = TextEditingController(text: pwQty(l.delivered));
      _ded[l.catalogId] = TextEditingController();
      _why[l.catalogId] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in [..._acc.values, ..._ded.values, ..._why.values, _minutes]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  bool get _ok {
    if (widget.receipt.orderId != null && !widget.receipt.hasCommittee) return false;
    for (final l in widget.receipt.lines) {
      final a = _num(_acc[l.catalogId]!);
      if (a < 0 || a > l.delivered) return false;
      if (a < l.delivered && _why[l.catalogId]!.text.trim().isEmpty) return false;
      if (_num(_ded[l.catalogId]!) > 0 && _consent[l.catalogId] != true) return false;
    }
    return true;
  }

  Map<String, dynamic> _body() => {
        if (_minutes.text.trim().isNotEmpty) 'minutes_ref': _minutes.text.trim(),
        'lines': [
          for (final l in widget.receipt.lines)
            {
              'catalog_id': l.catalogId,
              'accepted': _num(_acc[l.catalogId]!),
              'deduction': _num(_ded[l.catalogId]!),
              'supplier_consent': _consent[l.catalogId] == true,
              if (_why[l.catalogId]!.text.trim().isNotEmpty) 'reason': _why[l.catalogId]!.text.trim(),
            },
        ],
      };

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    return ListView(padding: _pad, children: [
      _card(context, [
        Row(children: [Expanded(child: Text('#${r.id}', style: AppType.bodyStrong(context))), _status(r.status)]),
        if (r.inspectionDue != null) Text('${gs('pw_inspection_due')} ${goDate(r.inspectionDue!)}', style: AppType.meta(context)),
        _gap,
        Text(r.hasCommittee ? gs('pw_committee_n').replaceAll('{n}', '${r.members.length + 1}') : gs('pw_committee_none'), style: AppType.body(context)),
        if (widget.onCommittee != null) ...[_gap, AppButton(label: gs('pw_committee_set'), variant: AppButtonVariant.secondary, icon: Icons.groups_rounded, onPressed: widget.onCommittee)],
      ]),
      _section(context, gs('pw_decision')),
      for (final l in r.lines)
        _card(context, [
          Text('${l.name} · ${gs('pw_delivered')} ${pwQty(l.delivered)} ${l.uom}', style: AppType.bodyStrong(context)),
          _gap,
          AppField(controller: _acc[l.catalogId]!, label: gs('pw_accepted'), keyboard: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {})),
          _gap,
          AppField(controller: _why[l.catalogId]!, label: gs('pw_reject_reason'), onChanged: (_) => setState(() {})),
          _gap,
          AppField(controller: _ded[l.catalogId]!, label: gs('pw_deduction_pct'), keyboard: const TextInputType.numberWithOptions(decimal: true), helper: gs('pw_deduction_help'), onChanged: (_) => setState(() {})),
          if (_num(_ded[l.catalogId]!) > 0)
            AppSwitchTile(title: gs('pw_supplier_consent'), value: _consent[l.catalogId] == true, onChanged: (v) => setState(() => _consent[l.catalogId] = v)),
        ]),
      AppField(controller: _minutes, label: gs('pw_minutes_ref')),
      _gap,
      AppButton(label: gs('pw_decide'), onPressed: _ok && widget.onDecide != null ? () => widget.onDecide!(_body()) : null),
    ]);
  }
}

class GoReceiptDecisionPage extends StatelessWidget {
  const GoReceiptDecisionPage({super.key, required this.orgId, required this.id});

  final int orgId;
  final int id;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_decision'),
      width: AppWidth.reading,
      child: GoLoader<PwReceiptDecision>(
        load: () async => (await api.receiptsData()).receipts.firstWhere((r) => r.id == id),
        builder: (context, r, reload) => GoReceiptDecisionBody(
          receipt: r,
          onCommittee: () async {
            final f = await _form(context, orgId, gs('pw_committee_set'), [
              PwFormField('chair', gs('pw_chair'), PwKind.person, required: true),
              PwFormField('members', gs('pw_members'), PwKind.people, required: true, helper: gs('pw_committee_rule')),
            ]);
            if (f == null) return;
            if ((await orgCall(() => api.setCommittee(id, f['chair'] as int?, (f['members'] as List).cast<int>()), ok: gs('saved'))).ok) await reload();
          },
          onDecide: (body) async {
            if (!await appConfirm(context, message: gs('pw_decide_confirm'))) return;
            if ((await orgCall(() => api.inspect(id, body), ok: gs('saved'))).ok && context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}

// ═════ KPIs (the «التقارير» tile) ═════

class GoPrwKpisBody extends StatelessWidget {
  const GoPrwKpisBody({super.key, required this.kpis});

  final PwKpis kpis;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String, bool)>[
      ('from_stock', kpis.fromStockPct == null ? '—' : '${kpis.fromStockPct}%', false),
      ('below_min', '${kpis.belowMin}', kpis.belowMin > 0),
      ('unacknowledged', '${kpis.unacknowledged}', kpis.unacknowledged > 0),
      ('open_losses', '${kpis.openLosses}', kpis.openLosses > 0),
      ('without_photo', '${kpis.withoutPhoto}', kpis.withoutPhoto > 0),
      ('stagnant', '${kpis.stagnant}', kpis.stagnant > 0),
    ];
    return ListView(padding: _pad, children: [
      for (final (k, v, warn) in rows)
        _card(context, [
          Row(children: [
            Expanded(child: Text(gs('pw_kpi_$k'), style: AppType.body(context))),
            AppStatusBadge(label: v, tone: warn ? AppTone.warning : AppTone.success),
          ]),
        ]),
    ]);
  }
}

class GoPrwKpisPage extends StatelessWidget {
  const GoPrwKpisPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: gs('pw_tile_reports'),
        width: AppWidth.reading,
        child: GoLoader<PwKpis>(load: GoPrwApi(orgId).kpis, builder: (context, k, _) => GoPrwKpisBody(kpis: k)),
      );
}

// ═════ thresholds, approval matrix and stock controllers ═════

class GoPrwSettingsBody extends StatelessWidget {
  const GoPrwSettingsBody({super.key, required this.settings, this.onNewVersion, this.onEditRow, this.onControllers});

  final PwSettings settings;
  final VoidCallback? onNewVersion;
  final void Function(PwMatrixRow r)? onEditRow;
  final VoidCallback? onControllers;

  @override
  Widget build(BuildContext context) {
    final cur = settings.inForce;
    return ListView(padding: _pad, children: [
      _section(context, gs('pw_thresholds')),
      if (cur != null)
        _card(context, [
          Text('${gs('pw_in_force_from')} ${goDate(cur.from)}', style: AppType.bodyStrong(context)),
          if (cur.citation.isNotEmpty) Text(cur.citation, style: AppType.meta(context)),
          _gap,
          for (final k in pwThresholdKeys)
            if (cur.values.containsKey(k))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(gs('pw_th_$k'), style: AppType.body(context))),
                  const SizedBox(width: AppSpace.sm),
                  Text(pwQty(cur.values[k]!), style: AppType.bodyStrong(context)),
                ]),
              ),
        ]),
      if (settings.versions.length > 1) ...[
        Text(gs('pw_versions'), style: AppType.meta(context)),
        for (final v in settings.versions) Text('${goDate(v.from)}${v.citation.isEmpty ? '' : ' · ${v.citation}'}', style: AppType.meta(context)),
      ],
      if (onNewVersion != null) ...[_gap, AppButton(label: gs('pw_th_new'), variant: AppButtonVariant.secondary, icon: Icons.add_rounded, onPressed: onNewVersion)],
      _section(context, gs('pw_matrix')),
      if (settings.matrix.isEmpty) Text(gs('pw_none'), style: AppType.meta(context)),
      for (final r in settings.matrix)
        _card(context, [
          Text(r.methodName.isEmpty ? r.method : r.methodName, style: AppType.bodyStrong(context)),
          _gap,
          _chips([
            AppStatusBadge(label: _l('pw_nature_${r.nature}', r.nature), dense: true),
            AppStatusBadge(label: '${pwQty(r.bandMin)} – ${r.bandMax == null ? '∞' : pwQty(r.bandMax!)}', tone: AppTone.info, dense: true),
            AppStatusBadge(label: _l('pw_appr_${r.approver}', r.approver), dense: true),
            if (r.delegable) AppStatusBadge(label: gs('pw_delegable'), tone: AppTone.success, dense: true),
            if (r.locked) AppStatusBadge(label: gs('pw_locked'), tone: AppTone.warning, icon: Icons.lock_rounded, dense: true),
          ]),
          if (r.citation.isNotEmpty) Text(r.citation, style: AppType.meta(context)),
        ], onTap: onEditRow == null ? null : () => onEditRow!(r)),
      _section(context, gs('pw_controllers')),
      if (settings.roles.controllers.isEmpty) Text(gs('pw_none'), style: AppType.meta(context)),
      if (settings.roles.controllers.isNotEmpty) _chips([for (final (_, name) in settings.roles.controllers) AppStatusBadge(label: name, dense: true)]),
      if (onControllers != null) ...[_gap, AppButton(label: gs('pw_controllers_edit'), variant: AppButtonVariant.secondary, icon: Icons.groups_rounded, onPressed: onControllers)],
    ]);
  }
}

class GoPrwSettingsPage extends StatelessWidget {
  const GoPrwSettingsPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_settings_title'),
      width: AppWidth.reading,
      child: GoLoader<PwSettings>(
        load: api.settings,
        builder: (context, s, reload) {
          final lead = s.roles.procurementHead || s.roles.dean;
          return GoPrwSettingsBody(
            settings: s,
            onNewVersion: !lead
                ? null
                : () async {
                    final cur = s.inForce?.values ?? const <String, double>{};
                    final f = await _form(context, orgId, gs('pw_th_new'), [
                      PwFormField('effective_from', gs('pw_effective_from'), PwKind.date, required: true),
                      PwFormField('citation', gs('pw_citation'), PwKind.multiline),
                      for (final k in pwThresholdKeys)
                        if (cur.containsKey(k)) PwFormField(k, gs('pw_th_$k'), PwKind.number, required: true, initial: cur[k]),
                    ]);
                    if (f == null) return;
                    final values = {for (final k in pwThresholdKeys) if (f.containsKey(k)) k: f[k]};
                    if (!context.mounted || !await appConfirm(context, message: gs('pw_th_confirm').replaceAll('{d}', goDate('${f['effective_from']}')))) return;
                    if ((await orgCall(() => api.addThresholds({'effective_from': f['effective_from'], 'citation': f['citation'] ?? '', 'values': values}), ok: gs('saved'))).ok) await reload();
                  },
            onEditRow: !lead
                ? null
                : (r) async {
                    final f = await _form(context, orgId, r.methodName.isEmpty ? r.method : r.methodName, [
                      PwFormField('band_min', gs('pw_band_min'), PwKind.number, initial: r.bandMin),
                      PwFormField('band_max', gs('pw_band_max'), PwKind.number, initial: r.bandMax, helper: gs('pw_band_max_help')),
                      PwFormField('approver', gs('pw_approver'), PwKind.choice, initial: r.approver, options: [for (final a in const ['dean', 'external']) (a, gs('pw_appr_$a'))]),
                      PwFormField('delegable', gs('pw_delegable'), PwKind.flag, initial: r.delegable, helper: r.method == 'direct_agreement' ? gs('pw_art63') : null),
                      PwFormField('citation', gs('pw_citation'), PwKind.multiline, initial: r.citation),
                    ]);
                    if (f == null) return;
                    // the band end is sent as null when emptied (the server reads null as open-ended)
                    final body = {'band_min': f['band_min'] ?? 0, 'band_max': f['band_max'], 'approver': f['approver'], 'delegable': f['delegable'], 'citation': f['citation'] ?? ''};
                    if ((await orgCall(() => api.saveMatrix(r.id, body), ok: gs('saved'))).ok) await reload();
                  },
            onControllers: !lead
                ? null
                : () async {
                    final f = await _form(context, orgId, gs('pw_controllers_edit'), [PwFormField('ids', gs('pw_controllers'), PwKind.people, initial: s.roles.controllers, helper: gs('pw_controllers_help'))]);
                    if (f == null) return;
                    if ((await orgCall(() => api.putControllers((f['ids'] as List).cast<int>()), ok: gs('saved'))).ok) await reload();
                  },
          );
        },
      ),
    );
  }
}

// ═════ suppliers ═════

class GoSuppliersBody extends StatelessWidget {
  const GoSuppliersBody({super.key, required this.suppliers, this.onAdd});

  final List<PwSupplier> suppliers;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(padding: _pad, children: [
        if (onAdd != null) ...[AppButton(label: gs('pw_supplier_add'), icon: Icons.add_business_rounded, onPressed: onAdd), _gap],
        if (suppliers.isEmpty) AppEmpty(icon: Icons.storefront_rounded, title: gs('pw_suppliers_empty')),
        for (final s in suppliers)
          _card(context, [
            Text(s.name, style: AppType.bodyStrong(context)),
            _gap,
            _chips([
              if (s.taxNo != null) AppStatusBadge(label: '${gs('pw_tax_no')} ${s.taxNo}', dense: true),
              if (s.crNo != null) AppStatusBadge(label: '${gs('pw_cr_no')} ${s.crNo}', dense: true),
              if (s.governorate != null) AppStatusBadge(label: s.governorate!, dense: true),
              if (s.msme) AppStatusBadge(label: gs('pw_msme'), tone: AppTone.info, dense: true),
              if (s.local) AppStatusBadge(label: gs('pw_local'), tone: AppTone.success, dense: true),
              if (s.portalReg != null) AppStatusBadge(label: '${gs('pw_portal_reg')} ${s.portalReg}', dense: true),
            ]),
          ]),
      ]);
}

List<PwFormField> _supplierFields() => [
      PwFormField('name', gs('pw_supplier_name'), PwKind.text, required: true),
      PwFormField('tax_no', gs('pw_tax_no'), PwKind.text),
      PwFormField('cr_no', gs('pw_cr_no'), PwKind.text),
      PwFormField('governorate', gs('pw_governorate'), PwKind.text),
      PwFormField('portal_reg', gs('pw_portal_reg'), PwKind.text),
      PwFormField('msme', gs('pw_msme'), PwKind.flag),
      PwFormField('local', gs('pw_local'), PwKind.flag),
    ];

class GoSuppliersPage extends StatelessWidget {
  const GoSuppliersPage({super.key, required this.orgId});

  final int orgId;

  @override
  Widget build(BuildContext context) {
    final api = GoPrwApi(orgId);
    return OrgPushedPage(
      title: gs('pw_suppliers_title'),
      width: AppWidth.reading,
      child: GoLoader<List<PwSupplier>>(
        load: api.suppliers,
        builder: (context, xs, reload) => GoSuppliersBody(
          suppliers: xs,
          onAdd: () async {
            final f = await _form(context, orgId, gs('pw_supplier_add'), _supplierFields());
            if (f == null) return;
            if ((await orgCall(() => api.addSupplier(f), ok: gs('saved'))).ok) await reload();
          },
        ),
      ),
    );
  }
}

// ═════ the case actions ═════

bool _windowOpen(String? until) {
  final d = until == null ? null : DateTime.tryParse(until);
  if (d == null) return false;
  final now = DateTime.now();
  return !DateTime(now.year, now.month, now.day).isAfter(d);
}

/// What a case still lets the signed-in person do, with the committees, sessions, complaint and orders. The server
/// stays the judge: a button only shows when the status and the person's role make the step possible.
List<Widget> pwCaseExtras(BuildContext context, PwCase c, PwCaseMore m, PwRoles r, void Function(String action)? on) {
  final sourcing = c.status == 'method_approved' || c.status == 'sourcing';
  final headStep = r.procurementHead || r.dean;
  Widget btn(String label, String action, {IconData? icon, bool primary = false, bool danger = false}) => AppButton(
        label: label,
        icon: icon,
        variant: primary ? AppButtonVariant.primary : (danger ? AppButtonVariant.ghost : AppButtonVariant.secondary),
        onPressed: on == null ? null : () => on(action),
      );
  final actions = <Widget>[
    if (c.status == 'stock_cleared' && r.finance) btn(gs('pw_act_budget'), 'budget', icon: Icons.account_balance_wallet_rounded, primary: true),
    if (sourcing && headStep) btn(gs('pw_act_committees'), 'committees', icon: Icons.groups_rounded),
    if (sourcing && r.procurement) btn(gs('pw_act_session'), 'session', icon: Icons.event_note_rounded),
    if (sourcing && r.procurement) btn(gs('pw_act_offer'), 'offers', icon: Icons.request_quote_rounded),
    if (c.status == 'sourcing' && headStep && c.offers.isNotEmpty) btn(gs('pw_act_award'), 'award', icon: Icons.emoji_events_rounded, primary: true),
    if (c.status == 'awarded' && r.procurement && _windowOpen(m.complaintUntil)) btn(gs('pw_act_complaint'), 'complaint', icon: Icons.report_gmailerrorred_rounded),
    if (c.status == 'on_hold' && headStep) btn(gs('pw_act_resolve'), 'resolve', icon: Icons.gavel_rounded, primary: true),
    if (c.status == 'awarded' && headStep) btn(gs('pw_act_order'), 'order', icon: Icons.local_shipping_rounded, primary: true),
    if (headStep && !const ['ordered', 'receiving', 'closed', 'cancelled'].contains(c.status)) btn(gs('pw_act_cancel'), 'cancel', icon: Icons.cancel_outlined, danger: true),
  ];
  final awarded = c.offers.where((o) => o.id == m.awardOfferId).firstOrNull;
  return [
    if (m.committees.counts.values.any((n) => n > 0) || m.committees.separate) ...[
      _section(context, gs('pw_committees')),
      _card(context, [
        _chips([
          for (final e in m.committees.counts.entries)
            if (e.value > 0) AppStatusBadge(label: '${gs('pw_com_${e.key}')}: ${e.value}', dense: true),
          if (m.committees.separate) AppStatusBadge(label: gs('pw_com_separate'), tone: AppTone.warning, dense: true),
        ]),
      ]),
    ],
    if (m.sessions.isNotEmpty) ...[
      _section(context, gs('pw_sessions')),
      for (final s in m.sessions)
        _card(context, [
          Text('${_l('pw_session_${s.kind}', s.kind)} · ${goDate(s.on)}', style: AppType.bodyStrong(context)),
          if (s.mofRep != null) Text('${gs('pw_mof_rep')}: ${s.mofRep}', style: AppType.meta(context)),
          if (s.stateCouncilRep != null) Text('${gs('pw_state_council')}: ${s.stateCouncilRep}', style: AppType.meta(context)),
          if (s.minutesRef != null) Text('${gs('pw_minutes_ref')}: ${s.minutesRef}', style: AppType.meta(context)),
        ]),
    ],
    if (awarded != null)
      _card(context, [
        Text('${gs('pw_awarded_to')} ${awarded.supplier} · ${pwQty(awarded.total)}', style: AppType.bodyStrong(context)),
        if (m.complaintUntil != null) Text('${gs('pw_complaint_until')} ${goDate(m.complaintUntil!)}', style: AppType.meta(context)),
      ]),
    if (m.complaintGrounds != null)
      _card(context, [
        Text(gs('pw_complaint'), style: AppType.bodyStrong(context)),
        Text(m.complaintGrounds!, style: AppType.body(context)),
        if (m.complaintReplyBy != null) Text('${gs('pw_reply_by')} ${goDate(m.complaintReplyBy!)}', style: AppType.meta(context)),
        if (m.complaintReply != null) Text('${gs('pw_reply')}: ${m.complaintReply}', style: AppType.body(context)),
      ]),
    if (m.orders.isNotEmpty) ...[
      _section(context, gs('pw_orders')),
      for (final o in m.orders)
        _card(context, [
          Row(children: [Expanded(child: Text('#${o.id} · ${o.supplier}', style: AppType.bodyStrong(context))), _status(o.status)]),
          if (o.deliveryOn != null) Text('${gs('pw_delivery_on')} ${goDate(o.deliveryOn!)}', style: AppType.meta(context)),
          if (o.warrantyMonths != null) Text('${gs('pw_warranty')}: ${o.warrantyMonths}', style: AppType.meta(context)),
        ]),
    ],
    if (actions.isNotEmpty) ...[_section(context, gs('pw_actions')), _chips(actions)],
  ];
}

/// Runs one case action: the form, the confirmation on money / award steps, the call.
Future<void> pwRunCaseAction(BuildContext context, GoPrwApi api, int orgId, PwCase c, PwCaseMore m, String action, Future<void> Function() reload) async {
  Future<void> send(String a, Map<String, dynamic> body) async {
    if ((await orgCall(() => api.caseAction(c.id, a, body), ok: gs('saved'))).ok) await reload();
  }

  switch (action) {
    case 'budget':
      final f = await _form(context, orgId, gs('pw_act_budget'), [PwFormField('commitment_no', gs('pw_commitment_no'), PwKind.text, required: true)]);
      if (f == null || !context.mounted || !await appConfirm(context, message: gs('pw_budget_confirm').replaceAll('{n}', '${f['commitment_no']}').replaceAll('{v}', pwQty(c.estimate)))) return;
      await send('budget', f);
    case 'committees':
      final f = await _form(context, orgId, gs('pw_act_committees'), [
        PwFormField('opening', gs('pw_com_opening'), PwKind.people, helper: gs('pw_committee_rule')),
        PwFormField('award', gs('pw_com_award'), PwKind.people, helper: gs('pw_committee_rule')),
        PwFormField('inspection', gs('pw_com_inspection'), PwKind.people, helper: gs('pw_committee_rule')),
        PwFormField('standing', gs('pw_com_standing'), PwKind.people, helper: gs('pw_committee_rule')),
      ]);
      if (f == null) return;
      // the first person of a committee chairs it
      final chairs = {
        for (final k in const ['opening', 'award', 'inspection', 'standing'])
          if ((f[k] as List).isNotEmpty) k: (f[k] as List).first,
      };
      await send('committees', {...f, 'chairs': chairs});
    case 'session':
      final f = await _form(context, orgId, gs('pw_act_session'), [
        PwFormField('kind', gs('pw_session_kind'), PwKind.choice, initial: 'opening', options: [for (final k in const ['opening', 'award']) (k, gs('pw_session_$k'))]),
        PwFormField('on', gs('pw_session_on'), PwKind.date, initial: _isoDay(DateTime.now()), required: true),
        if (m.committees.mofRep) PwFormField('mof_rep', gs('pw_mof_rep'), PwKind.text, required: true),
        if (m.committees.stateCouncil) PwFormField('state_council_rep', gs('pw_state_council'), PwKind.text, required: true),
        PwFormField('minutes_ref', gs('pw_minutes_ref'), PwKind.text),
        if (m.method == 'low_value_purchase') ...[
          PwFormField('market_check', gs('pw_market_check'), PwKind.flag),
          PwFormField('supplier_tax_no', gs('pw_tax_no'), PwKind.text, required: true),
        ],
      ]);
      if (f == null) return;
      await send('session', f);
    case 'offers':
      final suppliers = await api.suppliers();
      if (!context.mounted) return;
      if (suppliers.isEmpty) {
        showAppNotice(gs('pw_no_suppliers'), error: true);
        return;
      }
      final f = await _form(context, orgId, gs('pw_act_offer'), [
        PwFormField('supplier_id', gs('pw_supplier'), PwKind.choice, required: true, options: [for (final s in suppliers) ('${s.id}', s.name)]),
        PwFormField('total', gs('pw_offer_total'), PwKind.number, required: true),
        PwFormField('egyptian', gs('pw_egyptian'), PwKind.flag),
        PwFormField('compliant', gs('pw_compliant'), PwKind.flag, initial: true),
      ]);
      if (f == null) return;
      await send('offers', {...f, 'supplier_id': int.tryParse('${f['supplier_id']}')});
    case 'award':
      final pick = await _pick(context, gs('pw_pick_offer'), [for (final o in c.offers) ('${o.id}', '${o.supplier} — ${pwQty(o.total)}${o.id == c.lowestId ? ' · ${gs('pw_lowest')}' : ''}')]);
      if (pick == null || !context.mounted) return;
      final offer = c.offers.firstWhere((o) => '${o.id}' == pick);
      String? why;
      if (offer.id != c.lowestId) {
        why = await askText(context, title: gs('pw_award_reason'));
        if (why == null || why.trim().isEmpty || !context.mounted) return;
      }
      if (!await appConfirm(context, message: gs('pw_award_confirm').replaceAll('{s}', offer.supplier).replaceAll('{v}', pwQty(offer.total)))) return;
      await send('award', {'offer_id': offer.id, 'reason': ?why});
    case 'complaint':
      final f = await _form(context, orgId, gs('pw_act_complaint'), [PwFormField('grounds', gs('pw_grounds'), PwKind.multiline, required: true)]);
      if (f == null) return;
      await send('complaint', f);
    case 'resolve':
      final f = await _form(context, orgId, gs('pw_act_resolve'), [
        PwFormField('outcome', gs('pw_outcome'), PwKind.choice, initial: 'rejected', options: [for (final k in const ['rejected', 'upheld']) (k, gs('pw_outcome_$k'))]),
        PwFormField('reply', gs('pw_reply'), PwKind.multiline, required: true),
      ]);
      if (f == null) return;
      await send('resolve', f);
    case 'order':
      final awarded = c.offers.where((o) => o.id == m.awardOfferId).firstOrNull;
      final f = await _form(context, orgId, gs('pw_act_order'), [
        PwFormField('delivery_on', gs('pw_delivery_on'), PwKind.date),
        PwFormField('warranty_months', gs('pw_warranty'), PwKind.number),
      ]);
      if (f == null || !context.mounted) return;
      if (!await appConfirm(context, message: gs('pw_order_confirm').replaceAll('{s}', awarded?.supplier ?? '—').replaceAll('{v}', pwQty(awarded?.total ?? c.estimate)))) return;
      await send('order', {...f, if (f['warranty_months'] != null) 'warranty_months': (f['warranty_months'] as double).round()});
    case 'cancel':
      if (!await appConfirm(context, message: gs('pw_cancel_confirm'), danger: true)) return;
      await send('cancel', const {});
  }
}

/// The method step with what the server asks for: the justification, the Art. 62 case of a direct agreement and the
/// outside approver's decision number and date.
Future<void> pwChooseMethod(BuildContext context, GoPrwApi api, int orgId, PwCase c, PwCaseMore m, PwMethod method, Future<void> Function() reload) async {
  final f = await _form(context, orgId, method.name, [
    if (method.justification) PwFormField('justification', gs('pw_justification'), PwKind.multiline, required: true),
    if (method.method == 'direct_agreement' && m.directCases.isNotEmpty)
      PwFormField('direct_case', gs('pw_direct_case'), PwKind.choice, required: true, options: [for (final d in m.directCases) (d, d)]),
    if (method.method != 'low_value_purchase') ...[
      PwFormField('decision_no', gs('pw_ext_decision_no'), PwKind.text, helper: gs('pw_ext_help')),
      PwFormField('decision_date', gs('pw_ext_decision_date'), PwKind.date),
    ],
  ]);
  if (f == null) return;
  final ext = f['decision_no'] != null && f['decision_date'] != null ? {'decision_no': f['decision_no'], 'date': f['decision_date']} : null;
  final body = {'method': method.method, 'justification': ?f['justification'], 'direct_case': ?f['direct_case'], 'external_decision': ?ext};
  if ((await orgCall(() => api.caseAction(c.id, 'method', body), ok: gs('saved'))).ok) await reload();
}
