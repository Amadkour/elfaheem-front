// The Grade Cam screens read their text from assets/translation.json (gc_* keys): the tests that check that text
// load it once. setUpAll in a main() runs before that file's tests.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void gcLoadStrings() {
  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);
  tearDownAll(() => translation = {});
}
