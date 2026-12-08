// lib/features/parent/parent_link_screen.dart
// Parent: enter the student's code, fill the fields / attach the documents the super-admin asked for
// (shown according to the ACTIVE mode), and follow the status of every request.
//   easy      -> code only
//   advanced  -> code + dynamic fields + documents (stays "pending" until an admin decides)
//   external  -> code + dynamic fields (linked only if the external service really verifies)
// Needs: file_picker (image / PDF documents). Redesign: Pa2More `screen=link|linkadv` (phase 4) — the hero, the code
// box, the fields as kit inputs (a short select as chips, a phone through WorldPhoneField), "where does the code come
// from" and the requests.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../utils/helpers.dart';
import 'parent_consent.dart';
import 'parent_link_providers.dart';
import 'parent_widgets.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/world_phone_field.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'pa_kit.dart';
import '../../design/app_async.dart';

class ParentLinkPage extends StatefulWidget {
  const ParentLinkPage({super.key});

  @override
  State<ParentLinkPage> createState() => _ParentLinkPageState();
}

class _ParentLinkPageState extends State<ParentLinkPage> {
  final _code = TextEditingController();
  final _ctrls = <String, TextEditingController>{};
  final _selects = <String, String?>{};
  final _docs = <String, PlatformFile>{};
  String _modeSeen = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ParentLinkProvider>().ensureLoaded();
    });
  }

  @override
  void dispose() {
    _code.dispose();
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String key) => _ctrls.putIfAbsent(key, () => TextEditingController());

  void _resetFormIfConfigChanged(ParentLinkProvider p) {
    final sig = '${p.mode}|${p.fields.map((f) => f['key']).join(',')}|${p.documents.map((d) => d['key']).join(',')}';
    if (sig != _modeSeen) {
      _modeSeen = sig;
      _selects.clear();
      _docs.clear();
      for (final c in _ctrls.values) {
        c.clear();
      }
    }
  }

  Future<void> _pick(String key) async {
    // file_picker v12+: pickFile() returns PlatformFile? (null if cancelled).
    // The bytes are read later, when the request is submitted.
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (f == null) return;
    // PlatformFile.size was removed in v12 — length is now a method.
    final size = f.lengthSync() ?? await f.length() ?? 0;
    if (size > 8 * 1024 * 1024) {
      plToast('pl_file_too_big'.tr);
      return;
    }
    setState(() => _docs[key] = f);
  }

  Future<void> _submit(ParentLinkProvider p) async {
    final code = _code.text.trim();
    if (code.length < 4) {
      plToast('pl_enter_code'.tr);
      return;
    }
    final values = <String, String>{};
    for (final f in p.fields) {
      final key = '${f['key']}';
      final v = (f['type'] == 'select' ? _selects[key] : _ctrl(key).text.trim()) ?? '';
      if (f['required'] == true && v.isEmpty) {
        plToast('${'pl_field_required'.tr}: ${plLabel(f)}');
        return;
      }
      if (v.isNotEmpty) values[key] = v;
    }
    for (final d in p.documents) {
      if (d['required'] == true && !_docs.containsKey('${d['key']}')) {
        plToast('${'pl_doc_required'.tr}: ${plLabel(d)}');
        return;
      }
    }
    var r = await p.redeem(code, values, Map.of(_docs));
    if (!mounted) return;
    // an under-age child: ask for the parent's consent (version v1), then send the same request with it
    if (r == null && p.lastErrorCode == 'consent_required') {
      final agreed = await showParentConsentDialog(context);
      if (!mounted) return;
      if (agreed) {
        r = await p.redeem(code, values, Map.of(_docs), consent: true);
        if (!mounted) return;
      }
    }
    if (r == null) {
      plToast(p.errorMessage);
      return;
    }
    _code.clear();
    setState(() {
      _docs.clear();
      _selects.clear();
    });
    for (final c in _ctrls.values) {
      c.clear();
    }
    plToast(r['status'] == 'approved' ? 'pl_linked_ok'.tr : 'pl_submitted_pending'.tr, error: false);
  }

  /// A field's title with the required mark in red (Pa2More `.k-lbl i`).
  Widget _title(String text, bool required) => Text.rich(TextSpan(children: [
        TextSpan(text: text),
        if (required) TextSpan(text: ' *', style: TextStyle(color: context.colors.kit.live.color)),
      ]), style: AppType.tileTitle(context));

  Widget _fieldWidget(Map<String, dynamic> f) {
    final key = '${f['key']}';
    final label = '${plLabel(f)}${f['required'] == true ? ' *' : ''}';
    switch (f['type']) {
      case 'select':
        final options = [for (final o in (f['options'] as List? ?? [])) '$o'];
        // a short list reads as chips (the design's "صلتك بالطالب"), a long one as the kit's dropdown
        if (options.length <= 4) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _title(plLabel(f), f['required'] == true),
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final o in options)
                  AppChip(
                    key: ValueKey('pa.link.$key.$o'),
                    label: _optionLabel(o),
                    selected: _selects[key] == o,
                    onTap: () => setState(() => _selects[key] = _selects[key] == o ? null : o),
                  ),
              ]),
            ]),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppDropdown<String>(
            key: ValueKey('sel-$key-$_modeSeen-${_selects[key]}'),
            initialValue: _selects[key],
            decoration: InputDecoration(labelText: label),
            items: [for (final o in options) DropdownMenuItem(value: o, child: Text(_optionLabel(o)))],
            onChanged: (v) => setState(() => _selects[key] = v),
          ),
        );
      case 'date':
        final c = _ctrl(key);
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppAsyncTap(onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime(DateTime.now().year - 10),
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
              );
              if (d != null) c.text = plDate(d);
            }, builder: (busy, run) => GestureDetector(
            onTap: run,
            child: AbsorbPointer(child: AppField(controller: c, label: label, icon: Icons.calendar_month_rounded, readOnly: true)),
          )),
        );
      case 'phone':
        // any country (RULES §3): the picker builds the E.164 number
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: WorldPhoneField(controller: _ctrl(key), label: label, required: f['required'] == true, fieldKey: ValueKey('pa.link.$key')),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppField(
            controller: _ctrl(key),
            label: label,
            icon: f['type'] == 'number' ? Icons.badge_outlined : Icons.person_outline_rounded,
            keyboard: f['type'] == 'number' ? TextInputType.number : TextInputType.text,
          ),
        );
    }
  }

  /// A short list of choices reads as chips and takes the whole row (see [_fieldWidget]).
  static bool _isChips(Map<String, dynamic> f) => f['type'] == 'select' && ((f['options'] as List?)?.length ?? 0) <= 4;

  /// The form's fields: two inputs side by side on a wide screen (Pa2More `.ln-row`), chips on a row of their own.
  List<Widget> _fieldRows(List<Map<String, dynamic>> fields) {
    if (!paWide(context)) return [for (final f in fields) _fieldWidget(f)];
    final out = <Widget>[];
    final pending = <Map<String, dynamic>>[];
    void flush() {
      for (var i = 0; i < pending.length; i += 2) {
        out.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _fieldWidget(pending[i])),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: i + 1 < pending.length ? _fieldWidget(pending[i + 1]) : const SizedBox.shrink()),
        ]));
      }
      pending.clear();
    }

    for (final f in fields) {
      if (_isChips(f)) {
        flush();
        out.add(_fieldWidget(f));
      } else {
        pending.add(f);
      }
    }
    flush();
    return out;
  }

  // known option values get a translation, anything else is shown as typed
  String _optionLabel(String o) {
    final k = 'pl_opt_$o';
    final t = k.tr;
    return t == k ? o : t;
  }

  Widget _docWidget(Map<String, dynamic> d) {
    final key = '${d['key']}';
    final f = _docs[key];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: AppTile(
        icon: f == null ? Icons.upload_file_rounded : Icons.check_circle_rounded,
        tone: f == null ? null : context.colors.kit.ok,
        title: '${plLabel(d)}${d['required'] == true ? ' *' : ''}',
        subtitle: f?.name ?? 'pl_doc_hint'.tr,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          AppButton.secondary(label: f == null ? 'pl_choose'.tr : 'pl_change'.tr, size: AppButtonSize.sm, onPressed: () => _pick(key)),
          if (f != null)
            AppIconButton(icon: Icons.close_rounded, tooltip: 'pa_remove'.tr, onPressed: () => setState(() => _docs.remove(key))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ParentLinkProvider>();
    final c = context.colors;
    final set = AppAreaScope.of(context);
    _resetFormIfConfigChanged(p);
    final advanced = p.mode == 'advanced';
    final hero = PaHero(
      kicker: 'pa_link_child'.tr,
      title: 'pa_link_title'.tr,
      subtitle: 'pl_mode_hint_${p.mode}'.tr,
    );
    final form = AppCard(
      title: 'pa_link_child'.tr,
      action: Flexible(
        flex: 0,
        child: AppStatusBadge(
          label: advanced ? 'pa_link_needs_review'.tr : (p.mode == 'external' ? 'pa_link_verified'.tr : 'pa_link_direct'.tr),
          tone: advanced ? AppTone.warning : AppTone.success,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title('pl_student_code'.tr, true),
        const SizedBox(height: AppSpace.xs),
        // Pa2More `.ln-code`: one big spaced code box on the area's tint, the sample code as its hint
        TextField(
          key: const ValueKey('pa.link.code'),
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLength: 9,
          style: appText(AppIconSize.lg, w: FontWeight.w800, c: c.textDark).copyWith(letterSpacing: AppSpace.sm),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'pa_code_sample'.tr,
            hintStyle: appText(AppIconSize.lg, w: FontWeight.w800, c: c.textLight).copyWith(letterSpacing: AppSpace.sm),
            filled: true,
            fillColor: set.tint.withValues(alpha: .35),
            contentPadding: const EdgeInsets.symmetric(vertical: AppSpace.md, horizontal: AppSpace.md),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              borderSide: BorderSide(color: Color.lerp(set.tint, set.a, .35)!, width: AppBorder.focus),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              borderSide: BorderSide(color: set.a, width: AppBorder.focus),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
          ),
        ),
        const SizedBox(height: AppSpace.xxs),
        Text('pa_code_rules'.tr, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.md),
        ..._fieldRows(p.fields),
        if (advanced && p.documents.isNotEmpty) ...[
          Text('pl_documents'.tr, style: AppType.tileTitle(context)),
          const SizedBox(height: AppSpace.xs),
          for (final d in p.documents) _docWidget(d),
        ],
        const SizedBox(height: AppSpace.xs),
        AppButton.primary(
          key: const ValueKey('pa.link.submit'),
          label: advanced ? 'pl_submit_request'.tr : 'pa_link_now'.tr,
          icon: Icons.link_rounded,
          busy: p.isLoading,
          expand: true,
          onPressed: p.isLoading ? null : () => _submit(p),
        ),
      ]),
    );
    // "Where does the code come from" (Pa2More `.ln-phone`): the child's screen as a small dark card (the path, the
    // title, a sample code, when it ends, Copy / Share), the steps under it
    Widget pill(String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
          decoration: BoxDecoration(color: set.a, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(label, style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
        );
    final where = AppCard(
      title: 'pa_link_where'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTile.narrow),
            child: ExcludeSemantics(
              child: AppHeroSurface(
                borderRadius: BorderRadius.circular(AppRadius.cardWide),
                shapes: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(children: [
                    Text('pa_link_where_path'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                    const SizedBox(height: AppSpace.xs),
                    Text('pa_link_where_title'.tr, style: AppType.tileTitle(context).copyWith(color: c.onHero, fontWeight: FontWeight.w800)),
                    const SizedBox(height: AppSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.tile)),
                      child: Text('pa_code_sample'.tr,
                          textDirection: TextDirection.ltr,
                          style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w800, letterSpacing: AppSpace.xxs)),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text('pa_link_where_ends'.tr, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                    const SizedBox(height: AppSpace.xs),
                    Wrap(spacing: AppSpace.xs, children: [pill('pa_link_where_copy'.tr), pill('pa_link_where_share'.tr)]),
                  ]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text('pa_link_where_body'.tr, style: AppType.meta(context)),
      ]),
    );
    // "My requests" (Pa2More): the count, then one row each with a hairline between: the child, when it was sent, the
    // status, the admin's note in red, "Cancel the request" as a red link
    final requests = AppCard(
      title: 'pl_my_requests'.tr,
      action: p.requests.isEmpty ? null : Flexible(flex: 0, child: AppStatusBadge(label: appDigits('${p.requests.length}'))),
      child: p.requests.isEmpty
          ? Text('pl_no_requests'.tr, style: AppType.body(context).copyWith(color: c.textMedium))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, r) in p.requests.indexed) ...[
                if (i > 0) Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.kit.line),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r['student_name'] ?? ''}', style: AppType.tileTitle(context)),
                        Text(paFmt('pa_link_sent_on', {'date': plDateTime(r['created_at'])}), style: AppType.meta(context)),
                      ]),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    PlStatusChip('${r['status']}'),
                  ]),
                  if ('${r['decision_note'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text('${'pl_admin_note'.tr}: ${r['decision_note']}', style: AppType.meta(context).copyWith(color: c.kit.live.ink)),
                  ],
                  if (r['status'] == 'pending')
                    PaDangerLink(
                      key: ValueKey('pa.link.cancel.${r['id']}'),
                      label: 'pl_cancel_request'.tr,
                      onTap: () async {
                        final ok = await Helpers.confirmDialog(context);
                        if (ok == true && context.mounted) {
                          final done = await p.cancel(r['id'] as int);
                          if (!done) plToast(p.errorMessage);
                        }
                      },
                    ),
                ]),
              ],
            ]),
    );
    return PaHeroPage(
      onRefresh: p.loadAll,
      hero: hero,
      body: PaColumns(start: [form], end: [where, requests], startFlex: 3, endFlex: 2),
    );
  }
}
