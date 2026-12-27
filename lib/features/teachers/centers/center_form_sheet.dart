// lib/features/teachers/centers/center_form_sheet.dart — one centre, created or edited: its name, where it is, and when
// it is open (one time and the days). How many classes run at once and a time per day are folded under "more options".
//
//   showCenterForm     the sheet; answers the centre to use: the saved one, or the existing one the teacher asked to join
//                      from the similar names (its status is then `pending`). null = closed
//   CenterFormSheet    its body. 409 `center_similar` turns it into the choice: one of these (join), or a new one anyway
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/design/map_picker/app_map_picker.dart' show AppPlace, showAppMapPicker;
import 'package:flutter_education_app/design/map_picker/maps_config.dart' show MapsConfig;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName, recurrenceTimeParse, recurrenceTimeWire;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaStepper;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/teachers/centers/centers_api.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show UserText;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode, teachersErrorText;

/// Creates a centre, or edits [center]. Answers the centre to use, null when the sheet was closed.
Future<TeachCenter?> showCenterForm(BuildContext context, {TeachCenter? center, CentersApi? api}) => _open(context, center: center, api: api);

/// A new centre whose name is typed already (the search that found nothing).
Future<TeachCenter?> showNewCenterNamed(BuildContext context, String name, {CentersApi? api}) => _open(context, name: name, api: api);

Future<TeachCenter?> _open(BuildContext context, {TeachCenter? center, String name = '', CentersApi? api}) =>
    showAppSheet<TeachCenter>(context, (_) => T2Scope(child: CenterFormSheet(center: center, name: name, api: api)));

class CenterFormSheet extends StatefulWidget {
  const CenterFormSheet({super.key, this.center, this.name = '', this.api});

  final TeachCenter? center;
  final String name;
  final CentersApi? api;

  @override
  State<CenterFormSheet> createState() => _CenterFormSheetState();
}

class _CenterFormSheetState extends State<CenterFormSheet> {
  static const int _maxRooms = 50;

  late final CentersApi _api = widget.api ?? CentersApi();
  late final TextEditingController _name = TextEditingController(text: widget.center?.name ?? widget.name);
  late final TextEditingController _address = TextEditingController(text: widget.center?.address ?? '');
  late int? _areaId = widget.center?.areaId;
  late double? _lat = widget.center?.lat, _lng = widget.center?.lng;
  late int _rooms = widget.center?.rooms ?? 1;

  // one time for the chosen days, or [_rows] when every day has its own
  String _from = '16:00', _to = '22:00';
  Set<int> _days = {5, 6, 0, 1, 2, 3};
  bool _perDay = false;
  List<CenterHours> _rows = const [];

  /// The folded part starts open when it says something (a time per day, more rooms than one).
  late final bool _moreOpen;
  late final String _start;
  bool _busy = false, _tried = false;
  final Map<String, String> _serverErrors = {};

  /// The centres of a similar name, once the server answered them; null = the form.
  List<CenterMatch>? _matches;
  String _similarText = '';
  int? _joining;

  @override
  void initState() {
    super.initState();
    final c = widget.center;
    if (c != null) {
      _days = {for (final h in c.hours) h.day};
      _rows = centerHoursInOrder(c.hours);
      if (_rows.isNotEmpty) {
        _from = _rows.first.open;
        _to = _rows.first.close;
        _perDay = _rows.length != _days.length || _rows.any((h) => h.open != _from || h.close != _to);
      }
    }
    _moreOpen = _perDay || _rooms > 1;
    _start = _snapshot();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  List<CenterHours> get _hours =>
      _perDay ? _rows : [for (final d in kCenterWeek) if (_days.contains(d)) CenterHours(day: d, open: _from, close: _to)];

  CenterDraft get _draft =>
      CenterDraft(name: _name.text, address: _address.text, areaId: _areaId, lat: _lat, lng: _lng, hours: _hours, rooms: _rooms);

  String _snapshot() => '${_draft.toJson()}';
  bool get _dirty => _snapshot() != _start;

  String? _error(String field) {
    if (_serverErrors[field] != null) return _serverErrors[field];
    if (!_tried) return null;
    final empty = switch (field) {
      'name' => _name.text.trim().isEmpty,
      'address' => _address.text.trim().isEmpty,
      // a centre that never had hours may stay so (no hours = no check)
      _ => _days.isEmpty && !(widget.center != null && widget.center!.hours.isEmpty),
    };
    return empty ? 'field_required'.tr : null;
  }

  void _edit(String field, [VoidCallback? change]) => setState(() {
        change?.call();
        _serverErrors.remove(field);
      });

  void _toggleDay(int day) => _edit('hours', () {
        if (_days.contains(day)) {
          _days = {..._days}..remove(day);
          _rows = [for (final h in _rows) if (h.day != day) h];
        } else {
          _days = {..._days, day};
          _rows = centerHoursInOrder([..._rows, CenterHours(day: day, open: _from, close: _to)]);
        }
      });

  void _setPerDay(bool on) => _edit('hours', () {
        if (on) {
          _rows = _hours;
        } else if (_rows.isNotEmpty) {
          _from = _rows.first.open;
          _to = _rows.first.close;
        }
        _perDay = on;
      });

  Future<String?> _pick(String now, String help) async {
    final at = recurrenceTimeParse(now) ?? 16 * 60;
    final t = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at ~/ 60, minute: at % 60),
      helpText: help,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: AppTime.use24h), child: child!),
    );
    return t == null || !mounted ? null : recurrenceTimeWire(t.hour * 60 + t.minute);
  }

  Future<void> _pickCommon(bool open) async {
    final t = await _pick(open ? _from : _to, 'ctr_hours'.tr);
    if (t != null) _edit('hours', () => open ? _from = t : _to = t);
  }

  Future<void> _pickRow(int i, bool open) async {
    final h = _rows[i];
    final t = await _pick(open ? h.open : h.close, recurrenceDayName(h.day));
    if (t == null) return;
    _edit('hours', () => _rows = [..._rows]..[i] = CenterHours(day: h.day, open: open ? t : h.open, close: open ? h.close : t));
  }

  Future<void> _map() async {
    final lat = _lat, lng = _lng;
    final r = await showAppMapPicker(context,
        initial: lat == null || lng == null ? null : AppPlace(lat: lat, lng: lng, address: _address.text), typed: _address.text);
    if (r == null || !mounted) return;
    _edit('address', () {
      _lat = r.lat;
      _lng = r.lng;
      _areaId = r.areaId ?? _areaId;
      if (r.address.trim().isNotEmpty) _address.text = r.address;
    });
  }

  Future<void> _save({bool force = false}) async {
    if (_busy) return;
    setState(() {
      _tried = true;
      _serverErrors.clear();
    });
    if (const ['name', 'address', 'hours'].any((f) => _error(f) != null)) return;
    setState(() => _busy = true);
    final id = widget.center?.id;
    try {
      final TeachCenter saved;
      var affected = const <String>[];
      if (id == null) {
        saved = await _api.create(_draft, force: force);
      } else {
        (center: saved, :affected) = await _api.update(id, _draft);
      }
      if (!mounted) return;
      showAppNotice('ctr_saved'.tr);
      if (affected.isNotEmpty) {
        await showAppDialog<void>(context,
            title: 'ctr_saved'.tr, icon: Icons.event_busy_outlined, body: Text('ctr_affected'.tr.replaceAll('{list}', affected.join('، '))));
        if (!mounted) return;
      }
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      final code = teachersErrorCode(e);
      final detail = e is ApiException ? e.detail : const {};
      final field = '${detail['field'] ?? ''}';
      setState(() {
        _busy = false;
        if (code == 'center_similar') {
          _matches = CenterMatch.listFrom(detail['matches']);
          _similarText = teachersErrorText(e);
        } else if (code == 'bad_value' && const {'name', 'address', 'hours'}.contains(field)) {
          _matches = null;
          _serverErrors[field] = teachersErrorText(e);
        }
      });
      if (code != 'center_similar' && !_serverErrors.containsKey(field)) showAppNotice(teachersErrorText(e), error: true);
    }
  }

  /// The teacher works at [m]: asks to join it, or takes it when the link exists already.
  Future<void> _take(CenterMatch m) async {
    if (_joining != null || _busy) return;
    setState(() => _joining = m.id);
    var status = m.linkStatus;
    try {
      if (status != 'pending' && status != 'approved') {
        try {
          await _api.join(m.id);
          status = 'pending';
          showAppNotice('ctr_joined'.tr);
        } catch (e) {
          if (teachersErrorCode(e) != 'already_linked') rethrow;
        }
      }
      TeachCenter? mine;
      try {
        mine = (await _api.mine()).where((c) => c.id == m.id).firstOrNull;
      } catch (_) {
        // the link is made: what the search said of the centre is enough to go on
      }
      if (mounted) Navigator.of(context).pop(mine ?? TeachCenter(id: m.id, name: m.name, area: m.area, status: status ?? 'pending'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _joining = null);
      showAppNotice(teachersErrorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    return AppUnsavedGuard(
      dirty: _dirty && !_busy && _joining == null,
      child: matches != null ? _similar(context, matches) : _form(context),
    );
  }

  Widget _similar(BuildContext context, List<CenterMatch> matches) => AppSheetContent(
        key: const ValueKey('center.similar'),
        title: 'ctr_choose'.tr,
        icon: Icons.storefront_outlined,
        footer: AppButtonRow(
          primary: AppButton.secondary(
            key: const ValueKey('center.similar.new'),
            label: 'ctr_similar_new'.tr,
            icon: Icons.add_rounded,
            busy: _busy,
            onPressed: _busy || _joining != null ? null : () => _save(force: true),
          ),
          secondary: [
            AppButton.ghost(
              key: const ValueKey('center.similar.back'),
              label: 'edit'.tr,
              onPressed: _busy || _joining != null ? null : () => setState(() => _matches = null),
            ),
          ],
        ),
        children: [
          Text(_similarText, style: AppType.body(context)),
          AppSpace.gapSm,
          for (final m in matches) ...[
            CenterMatchRow(match: m, busy: _joining == m.id, onTake: _busy || _joining != null ? null : () => _take(m), linkedToo: true),
            AppSpace.gapXs,
          ],
        ],
      );

  Widget _form(BuildContext context) {
    final hoursError = _error('hours');
    return AppSheetContent(
      title: (widget.center == null ? 'ctr_new' : 'ctr_edit').tr,
      icon: Icons.storefront_outlined,
      footer: AppButton.primary(
        key: const ValueKey('center.save'),
        label: 'save'.tr,
        icon: Icons.check_rounded,
        expand: true,
        busy: _busy,
        onPressed: _busy ? null : _save,
      ),
      children: [
        AppField(
          key: const ValueKey('center.name'),
          controller: _name,
          label: 'ctr_name'.tr,
          icon: Icons.storefront_outlined,
          required: true,
          errorText: _error('name'),
          textInputAction: TextInputAction.next,
          onChanged: (_) => _edit('name'),
        ),
        AppSpace.gapMd,
        AppField(
          key: const ValueKey('center.address'),
          controller: _address,
          label: 'ctr_address'.tr,
          hint: 'pko_center_address_hint'.tr,
          icon: Icons.place_outlined,
          required: true,
          errorText: _error('address'),
          onChanged: (_) => _edit('address'),
        ),
        ListenableBuilder(
          listenable: MapsConfig.instance,
          builder: (context, _) => MapsConfig.instance.available
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xs),
                  child: AppButton.tonal(
                    key: const ValueKey('center.map'),
                    label: 'ctr_map'.tr,
                    icon: _lat == null ? Icons.map_outlined : Icons.where_to_vote_outlined,
                    expand: true,
                    onPressed: _map,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        AppSpace.gapMd,
        if (!_perDay) ...[
          AppFieldLabel('ctr_hours'.tr),
          _range(from: _from, to: _to, id: 'all', onPick: _pickCommon),
          AppSpace.gapMd,
        ],
        AppFieldLabel('ctr_days'.tr),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final d in kCenterWeek)
            CenterDayChip(key: ValueKey('center.day.$d'), day: d, selected: _days.contains(d), onTap: () => _toggleDay(d)),
        ]),
        if (hoursError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Text(hoursError,
                key: const ValueKey('center.error.hours'), style: AppType.meta(context).copyWith(color: context.colors.danger)),
          ),
        AppSpace.gapSm,
        AppExpandCard(
          key: const ValueKey('center.more'),
          card: false,
          expanded: _moreOpen,
          header: Text('more_sec_more_options'.tr, style: AppType.label(context)),
          child: _more(context),
        ),
      ],
    );
  }

  Widget _range({required String from, required String to, required String id, required void Function(bool open) onPick}) => Row(children: [
        Expanded(child: CenterTimeWell(key: ValueKey('center.from.$id'), label: 't1_wz_from'.tr, time: from, onTap: () => onPick(true))),
        AppSpace.gapXs,
        Expanded(child: CenterTimeWell(key: ValueKey('center.to.$id'), label: 'cal_recur_to'.tr, time: to, onTap: () => onPick(false))),
      ]);

  Widget _more(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text('ctr_rooms'.tr, style: AppType.row(context))),
          AppSpace.gapXs,
          TeaStepper(
            value: '$_rooms',
            valueKey: const ValueKey('center.rooms'),
            label: 'ctr_rooms'.tr,
            less: 'ds_num_decrease'.tr,
            more: 'ds_num_increase'.tr,
            onMinus: _rooms > 1 ? () => _edit('rooms', () => _rooms--) : null,
            onPlus: _rooms < _maxRooms ? () => _edit('rooms', () => _rooms++) : null,
          ),
        ]),
        AppSwitchTile(key: const ValueKey('center.per_day'), title: 'ctr_per_day'.tr, value: _perDay, onChanged: _setPerDay),
        if (_perDay)
          for (final (i, h) in _rows.indexed)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: LayoutBuilder(builder: (context, box) {
                final name = Text(recurrenceDayName(h.day), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700));
                final range = _range(from: h.open, to: h.close, id: '$i', onPick: (open) => _pickRow(i, open));
                // a narrow phone or large text: the day over its times
                if (box.maxWidth < MediaQuery.textScalerOf(context).scale(AppWidth.chip * 2)) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [name, const SizedBox(height: AppSpace.xxs), range]);
                }
                return Row(children: [Expanded(child: name), AppSpace.gapXs, Expanded(flex: 3, child: range)]);
              }),
            ),
      ]);
}

/// A centre found by its name: never its address. [onTake] asks to join it. [linkedToo]: a centre the teacher has a link
/// with already can be taken as well (the similar-name choice); a search only says the link's state.
class CenterMatchRow extends StatelessWidget {
  const CenterMatchRow({super.key, required this.match, this.onTake, this.busy = false, this.linkedToo = false});

  final CenterMatch match;
  final VoidCallback? onTake;
  final bool busy, linkedToo;

  @override
  Widget build(BuildContext context) {
    final m = match;
    final linked = m.linkStatus == 'pending' || m.linkStatus == 'approved';
    final state = m.linkStatus == 'pending' ? 'ctr_pending'.tr : null;
    return AppCard(
      variant: AppCardVariant.flat,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: LayoutBuilder(builder: (context, box) {
        // a narrow phone or large text: the button under the name
        final narrow = box.maxWidth < MediaQuery.textScalerOf(context).scale(AppWidth.chip * 1.8);
        final end = linked && !linkedToo
            ? Icon(m.linkStatus == 'approved' ? Icons.check_circle_rounded : Icons.hourglass_top_rounded, size: AppIconSize.md, color: context.colors.textMedium)
            : AppButton(
                key: ValueKey('center.join.${m.id}'),
                label: (linked ? 'ctr_choose' : 'ctr_join').tr,
                size: AppButtonSize.sm,
                busy: busy,
                onPressed: onTake,
              );
        final under = narrow && end is AppButton;
        final row = Row(children: [
          const AppIconBox(icon: Icons.storefront_outlined),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(m.name, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
              if (m.area != null) Text(m.area!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              if (state != null) ...[const SizedBox(height: AppSpace.xxs), AppStatusBadge(label: state, tone: AppTone.warning, dense: true)],
            ]),
          ),
          if (!under) ...[AppSpace.gapXs, end],
        ]);
        if (!under) return row;
        return Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [row, AppSpace.gapXs, end]);
      }),
    );
  }
}
