// Loads the exams redesign's string sidecars (`docs/exams-redesign/strings/*.json`, `{key: {ar, en}}`) into the app's
// `translation` map, so workspace tests lay out and read the real words before P9 folds them into
// `assets/translation.json`. Call it in `setUpAll`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';

void loadXwSidecars() {
  final dir = Directory('docs/exams-redesign/strings');
  if (!dir.existsSync()) return;
  final merged = Map<String, dynamic>.of(translation);
  for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
    merged.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }
  translation = merged;
}
