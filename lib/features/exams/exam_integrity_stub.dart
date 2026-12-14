// Mobile / desktop: the lifecycle observer in exam_integrity.dart does the work (`background`, `resumed`, and in the
// exam hall the `inactive` > 3 s rule); nothing platform-specific here.
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// Phones watch `inactive` (a system sheet over the app); the web reports its own focus changes instead.
const bool watchInactive = true;

void attach(void Function(String kind, Map<String, dynamic> meta) onEvent, {bool hall = false}) {}

void detach() {}

/// Nothing to leave on a phone.
bool isFullscreen() => true;

List<String> capabilities() => [
      t('يُسجَّل خروج التطبيق إلى الخلفية', 'Leaving the app (background) is recorded'),
      t('لا تُمنع لقطات الشاشة على كل الأجهزة — تُسجَّل فقط حيث يسمح النظام', 'Screenshots cannot be blocked on every device — recorded only where the system allows'),
    ];
