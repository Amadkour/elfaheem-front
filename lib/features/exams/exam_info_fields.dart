// Information fields (back D-2730): details the teacher asks every student before the first question, with no
// grade — an academic e-mail, a student number, a section. Pure part: the model, the teacher's edits, the student's
// checks, the start body, the result columns and the codes in words. The widgets are `exam_info_fields_widgets.dart`.
//
//   on the exam      settings.info_fields = [{key, label, kind: text | email | number, required}]   (≤ 5)
//   student list     item.info_fields (same list)
//   start            POST /exams/{id}/attempts {…, info: {key: value}}  → 422 info_required {missing, fields}
//                                                                       / info_invalid {field, fields}
//   teacher rows     GET /exams/{id}/attempts → items[].info = {key: value} (empty when grading is anonymous)
//   live settings    GET|PUT …/live-settings  info_fields (editable while the exam runs, not once it is closed)
//
// Never a question: no paper row, no score, no analytics.
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;

/// The most fields an exam may ask (the engine refuses more).
const kMaxInfoFields = 5;

/// What a field holds.
enum InfoKind { text, email, number }

InfoKind infoKindOf(Object? v) => switch ('$v') {
      'email' => InfoKind.email,
      'number' => InfoKind.number,
      _ => InfoKind.text,
    };

String infoKindLabel(InfoKind k) => switch (k) {
      InfoKind.text => t('نص', 'Text'),
      InfoKind.email => t('بريد إلكتروني', 'E-mail'),
      InfoKind.number => t('رقم', 'Number'),
    };

/// One field the student fills in.
class ExamInfoField {
  const ExamInfoField({this.key = '', required this.label, this.kind = InfoKind.text, this.required = false});

  /// Stable id the values are stored under (the engine makes one when it is empty: f1, f2, …).
  final String key;
  final String label;
  final InfoKind kind;
  final bool required;

  factory ExamInfoField.fromJson(Map<String, dynamic> j) => ExamInfoField(
        key: '${j['key'] ?? ''}',
        label: '${j['label'] ?? ''}'.trim(),
        kind: infoKindOf(j['kind']),
        required: j['required'] == true,
      );

  Map<String, dynamic> toJson() => {
        if (key.isNotEmpty) 'key': key,
        'label': label.trim(),
        'kind': kind.name,
        'required': required,
      };

  ExamInfoField copyWith({String? label, InfoKind? kind, bool? required}) =>
      ExamInfoField(key: key, label: label ?? this.label, kind: kind ?? this.kind, required: required ?? this.required);

  @override
  bool operator ==(Object other) =>
      other is ExamInfoField && other.key == key && other.label == label && other.kind == kind && other.required == required;

  @override
  int get hashCode => Object.hash(key, label, kind, required);
}

/// The fields from a stored list (`settings.info_fields`, a list item's `info_fields`, a refusal's `fields`).
List<ExamInfoField> examInfoFieldsOf(Object? raw) => [
      if (raw is List)
        for (final f in raw)
          if (f is Map) ExamInfoField.fromJson(asMap(f)),
    ].where((f) => f.label.isNotEmpty).toList();

/// The fields as the engine stores them (blank labels dropped).
List<Map<String, dynamic>> examInfoFieldsJson(List<ExamInfoField> fields) =>
    [for (final f in fields) if (f.label.trim().isNotEmpty) f.toJson()];

bool sameInfoFields(List<ExamInfoField> a, List<ExamInfoField> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Ready-made fields the teacher adds with one tap.
List<ExamInfoField> infoFieldPresets() => [
      ExamInfoField(label: t('البريد الأكاديمي', 'Academic e-mail'), kind: InfoKind.email, required: true),
      ExamInfoField(label: t('الرقم الجامعي', 'Student number'), kind: InfoKind.number),
      ExamInfoField(label: t('الشعبة', 'Section')),
    ];

// ── the teacher's list ─────────────────────────────────────────────────────────────────────────────────────────────

/// A problem with the teacher's list before saving (null: fine).
String? infoFieldsProblem(List<ExamInfoField> fields) {
  if (fields.length > kMaxInfoFields) {
    return t('خمسة حقول على الأكثر', 'At most $kMaxInfoFields fields');
  }
  if (fields.any((f) => f.label.trim().isEmpty)) return t('اكتب اسم كل حقل', 'Give every field a name');
  return null;
}

// ── the student's values ───────────────────────────────────────────────────────────────────────────────────────────

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final _number = RegExp(r'^[0-9٠-٩][0-9٠-٩ \-/]*$');

/// What is wrong with [value] for [f] (null: fine). An empty optional field is fine; an empty required one is
/// reported only when [strict] (after the student taps Start), so the form does not open full of red.
String? infoValueProblem(ExamInfoField f, String value, {bool strict = false}) {
  final v = value.trim();
  if (v.isEmpty) return f.required && strict ? t('هذا الحقل مطلوب', 'This field is required') : null;
  return switch (f.kind) {
    InfoKind.email when !_email.hasMatch(v) => t('اكتب بريداً إلكترونياً صحيحاً', 'Type a valid e-mail address'),
    InfoKind.number when !_number.hasMatch(v) => t('أرقام فقط', 'Digits only'),
    _ => null,
  };
}

/// Every required field filled and every filled one valid: «ابدأ الاختبار» may run.
bool infoValuesReady(List<ExamInfoField> fields, Map<String, String> values) =>
    fields.every((f) => infoValueProblem(f, values[f.key] ?? '', strict: true) == null);

/// How many of the required fields are filled.
({int done, int total}) infoRequiredCount(List<ExamInfoField> fields, Map<String, String> values) {
  final req = fields.where((f) => f.required).toList();
  return (done: req.where((f) => (values[f.key] ?? '').trim().isNotEmpty).length, total: req.length);
}

/// The start body's part: `{info: {key: value}}` (blank values left out), or nothing.
Map<String, dynamic> infoStartBody(List<ExamInfoField> fields, Map<String, String> values) {
  final out = <String, String>{
    for (final f in fields)
      if ((values[f.key] ?? '').trim().isNotEmpty) f.key: values[f.key]!.trim(),
  };
  return out.isEmpty ? const {} : {'info': out};
}

/// The fields a refusal carries (`info_required` / `info_invalid`), for a start that came without the list.
List<ExamInfoField> infoFieldsOfRefusal(Map<String, dynamic> detail) => examInfoFieldsOf(detail['fields']);

bool isInfoRefusal(String? code) => code == 'info_required' || code == 'info_invalid';

/// Server codes in words (null: not ours).
String? infoFieldsCodeText(String? code) => switch (code) {
      'info_required' => t('أكمل البيانات المطلوبة قبل بدء الاختبار', 'Fill in the required details before you start'),
      'info_invalid' => t('بعض البيانات غير صحيحة، راجعها', 'Some details are not valid: check them'),
      'bad_info_fields' => t('حقول البيانات غير صالحة: اكتب اسم كل حقل، وخمسة حقول على الأكثر',
          'The information fields are not valid: name every field, at most five'),
      _ => null,
    };

// ── what the teacher reads ─────────────────────────────────────────────────────────────────────────────────────────

/// An attempt row's values (`info`), `{}` when it has none.
Map<String, String> infoValuesOf(Object? raw) => {
      if (raw is Map)
        for (final e in raw.entries)
          if ('${e.value ?? ''}'.trim().isNotEmpty) '${e.key}': '${e.value}'.trim(),
    };

/// One result column: the label, and the key the values are under.
class InfoColumn {
  const InfoColumn(this.key, this.label);
  final String key, label;

  @override
  bool operator ==(Object other) => other is InfoColumn && other.key == key && other.label == label;

  @override
  int get hashCode => Object.hash(key, label);
}

/// The extra columns of a results table: the exam's fields in their order, then any key an attempt holds that the
/// list no longer has (a field removed while the exam ran keeps its answers visible).
List<InfoColumn> infoColumnsOf(List<ExamInfoField> fields, Iterable<Map<String, String>> rows) {
  final out = <InfoColumn>[for (final f in fields) InfoColumn(f.key, f.label)];
  final known = {for (final c in out) c.key};
  for (final r in rows) {
    for (final k in r.keys) {
      if (known.add(k)) out.add(InfoColumn(k, k));
    }
  }
  return out;
}

/// "البريد الأكاديمي: a@uni.edu · الشعبة: 3" for a header (empty when nothing was filled).
String infoSummary(List<InfoColumn> columns, Map<String, String> values) => [
      for (final c in columns)
        if ((values[c.key] ?? '').isNotEmpty) '${c.label}: ${values[c.key]}',
    ].join(' · ');
