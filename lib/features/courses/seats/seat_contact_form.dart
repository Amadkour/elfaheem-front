// lib/features/courses/seats/seat_contact_form.dart — the details a student gives for a HOME VISIT seat (server 0235,
// `course_seat_contacts`): name and phone (prefilled), the area, the address, a landmark, notes, and the line that says
// only the course's teacher reads them.
//
//   showSeatContactForm(context, initial:, prefill…, loadAreas:)   a sheet; resolves the SeatContact, or null on close
//   SeatContactFields                                              the fields from plain values (what the layout harness draws)
//
// Used twice: when the student picks «زيارة منزلية» (before the request is sent) and from "my request" to edit the
// details while the request is open (PUT …/seat-requests/mine/contact). The details are private: never logged
// (`phone`, `address`, `landmark`, `contact` are in `logSensitiveKeys`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/features/auth/world_phone_field.dart' show WorldCountries, WorldPhoneField;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';

/// The areas of [country] (Saudi Arabia when the account has none): the same catalog the course filters use.
EduAreaLoader seatAreaLoader(String? country) {
  final c = (country == null || country.isEmpty) ? 'SA' : country.toUpperCase();
  return (parent) => EduCatalog.instance.areas(c, parentId: parent);
}

/// A phone the server takes (features/courses/home_contact.py): 7 to 15 digits, only digits, spaces and `+ - ( )`.
bool seatPhoneOk(String phone) {
  final p = phone.trim();
  final digits = p.replaceAll(RegExp(r'\D'), '').length;
  return digits >= 7 && digits <= 15 && !RegExp(r'[^0-9+ ()\-]').hasMatch(p);
}

/// The world list of the phone field, asked once when a sheet with the contact fields opens (the fields themselves
/// are plain values and ask nothing).
void seatLoadPhoneCountries() => WorldCountries.instance.ensure();

/// See the file header. [prefillName] / [prefillPhone] are the account's own; [initial] wins when editing.
Future<SeatContact?> showSeatContactForm(
  BuildContext context, {
  SeatContact? initial,
  String prefillName = '',
  String prefillPhone = '',
  String? country,
  EduAreaLoader? loadAreas,
  String? subtitle,
  String? title,
  String? submitLabel,
  bool editing = false,
  bool addressRequired = true,
}) {
  seatLoadPhoneCountries();
  return showAppSheet<SeatContact>(
    context,
    (_) => _SeatContactSheet(
      initial: initial,
      prefillName: prefillName,
      prefillPhone: prefillPhone,
      loadAreas: loadAreas ?? seatAreaLoader(country),
      subtitle: subtitle,
      title: title,
      submitLabel: submitLabel,
      editing: editing,
      addressRequired: addressRequired,
    ),
  );
}

class _SeatContactSheet extends StatefulWidget {
  const _SeatContactSheet(
      {required this.initial, required this.prefillName, required this.prefillPhone, required this.loadAreas, this.subtitle, this.title, this.submitLabel, this.editing = false, this.addressRequired = true});

  final SeatContact? initial;
  final String prefillName, prefillPhone;
  final EduAreaLoader loadAreas;
  final String? subtitle, title, submitLabel;
  final bool editing;

  /// False (a remote or centre seat, D-2910): name and phone only are required.
  final bool addressRequired;

  @override
  State<_SeatContactSheet> createState() => _SeatContactSheetState();
}

class _SeatContactSheetState extends State<_SeatContactSheet> {
  late final _name = TextEditingController(text: (widget.initial?.name ?? '').isNotEmpty ? widget.initial!.name : widget.prefillName);
  late final _phone = TextEditingController(text: (widget.initial?.phone ?? '').isNotEmpty ? widget.initial!.phone : widget.prefillPhone);
  late final _address = TextEditingController(text: widget.initial?.address ?? '');
  late final _landmark = TextEditingController(text: widget.initial?.landmark ?? '');
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  EduArea? _l1, _l2;
  int? _areaId;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _areaId = widget.initial?.areaId;
    final n = widget.initial?.areaName;
    if (_areaId != null && n != null) _l1 = EduArea(id: _areaId!, key: '', nameAr: n, nameEn: n);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _landmark, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty && seatPhoneOk(_phone.text) && (!widget.addressRequired || _address.text.trim().isNotEmpty);

  void _submit() {
    if (!_valid) {
      setState(() => _tried = true);
      return;
    }
    Navigator.of(context).pop(SeatContact(
      name: _name.text,
      phone: _phone.text,
      address: _address.text,
      landmark: _landmark.text,
      notes: _notes.text,
      areaId: _areaId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      title: widget.title ?? (widget.addressRequired ? 'r2_seat_contact_title' : 'bkr_contact_title').tr,
      subtitle: widget.subtitle,
      icon: widget.addressRequired ? Icons.home_outlined : Icons.person_outline_rounded,
      footer: AppButton.primary(
          key: const ValueKey('seat_contact.submit'),
          label: widget.submitLabel ?? (widget.editing ? 'r2_seat_contact_save' : 'r2_seat_contact_send').tr,
          expand: true,
          onPressed: _submit),
      children: [
        SeatContactFields(
          name: _name,
          phone: _phone,
          address: _address,
          landmark: _landmark,
          notes: _notes,
          loadAreas: widget.loadAreas,
          area1: _l1,
          area2: _l2,
          onArea: (a, b) => setState(() {
            _l1 = a;
            _l2 = b;
            _areaId = (b ?? a).id;
          }),
          showErrors: _tried,
          addressRequired: widget.addressRequired,
          // only a class at the student's home asks where
          addressFields: widget.addressRequired,
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    );
  }
}

/// The fields and the lock line, from plain values.
class SeatContactFields extends StatelessWidget {
  const SeatContactFields({
    super.key,
    required this.name,
    required this.phone,
    required this.address,
    required this.landmark,
    required this.notes,
    required this.loadAreas,
    required this.onArea,
    this.area1,
    this.area2,
    this.showErrors = false,
    this.addressRequired = true,
    this.addressFields = true,
    this.areaRequired = false,
  });

  final TextEditingController name, phone, address, landmark, notes;

  /// False: only the name and the phone (and the notes) are drawn: no area picker, address or landmark (a package
  /// that is not at the student's home, D-2955).
  final bool addressFields;

  /// False: the address is optional (a remote or centre seat, D-2910).
  final bool addressRequired;

  /// True: the area must be picked (a home package that names the area it covers: the server checks mine is inside).
  final bool areaRequired;
  final EduAreaLoader loadAreas;
  final EduArea? area1, area2;
  final void Function(EduArea level1, EduArea? level2) onArea;

  /// After a send was tried: the empty required fields say so.
  final bool showErrors;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String? need(TextEditingController t) => showErrors && t.text.trim().isEmpty ? 'r2_seat_contact_required'.tr : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppField(
          key: const ValueKey('seat_contact.name'),
          controller: name,
          label: 'r2_seat_contact_name'.tr,
          required: true,
          maxLength: 120,
          errorText: need(name),
          textInputAction: TextInputAction.next),
      const SizedBox(height: AppSpace.md),
      // the platform's phone field: Saudi Arabia first (+966), a number saved without its code stays readable,
      // and a wrong length says so once a send was tried
      Form(
        autovalidateMode: showErrors ? AutovalidateMode.always : AutovalidateMode.disabled,
        child: WorldPhoneField(
            key: const ValueKey('seat_contact.phone'), controller: phone, label: 'r2_seat_contact_phone'.tr, required: true, loadCountries: false),
      ),
      const SizedBox(height: AppSpace.md),
      if (addressFields) ...[
        EduAreaPicker(
            key: const ValueKey('seat_contact.area'), loadAreas: loadAreas, level1: area1, level2: area2, onChanged: onArea, required: areaRequired),
        if (areaRequired && showErrors && area1 == null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.xxs, start: AppSpace.sm),
            child: Text('pkb_area_required'.tr, key: const ValueKey('seat_contact.area.error'), style: AppType.meta(context).copyWith(color: c.danger)),
          ),
        const SizedBox(height: AppSpace.md),
        AppField(
            key: const ValueKey('seat_contact.address'),
            controller: address,
            label: 'r2_seat_contact_address'.tr,
            hint: 'r2_seat_contact_address_hint'.tr,
            required: addressRequired,
            maxLines: 2,
            maxLength: 300,
            errorText: addressRequired ? need(address) : null),
        const SizedBox(height: AppSpace.md),
        AppField(
            key: const ValueKey('seat_contact.landmark'),
            controller: landmark,
            label: 'r2_seat_contact_landmark'.tr,
            hint: 'r2_seat_contact_landmark_hint'.tr,
            maxLength: 200),
        const SizedBox(height: AppSpace.md),
      ],
      AppField(key: const ValueKey('seat_contact.notes'), controller: notes, label: 'r2_seat_contact_notes'.tr, maxLines: 3, maxLength: 500),
      const SizedBox(height: AppSpace.md),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lock_outline_rounded, size: AppIconSize.md, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('r2_seat_contact_lock'.tr, style: AppType.meta(context))),
      ]),
    ]);
  }
}
