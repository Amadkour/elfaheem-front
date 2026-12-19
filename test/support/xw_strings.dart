// Loads the exam workspace's real words (the `xw_` keys of `assets/translation.json`) into `translation`, so workspace
// tests lay out and read them; every other key stays itself, as in the other suites. Call it in `setUpAll`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';

void loadXwSidecars() {
  final all = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  translation = {...translation, for (final e in all.entries) if (e.key.startsWith('xw_')) e.key: e.value};
}
