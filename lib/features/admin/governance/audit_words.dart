// lib/features/admin/governance/audit_words.dart
//
// The activity log in words: the server keeps an action ("publish_queue.approve") or the route of the call
// ("PUT /admin/courses/{id}"); this file turns either into a sentence ("Edited a course"), its area and its icon.
// A `title` the server sends (need_adm.md §5) wins. Pure.
library;

import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter_education_app/config/app_config.dart';

import '../admin_common.dart' show t;
import 'gov_api.dart' show AuditRow;

/// The areas the chips offer: the key and the text the server's `action` filter looks for.
const auditAreas = <(String, String)>[
  ('approvals', 'approve'),
  ('accounts', 'users'),
  ('courses', 'courses'),
  ('exports', 'export'),
  ('messages', 'message'),
];

typedef _Thing = ({String ar, String en, String area, IconData icon});

/// What was changed, by the first word of the action or of the path after `/admin/`.
const _things = <String, _Thing>{
  'users': (ar: 'حساب', en: 'an account', area: 'accounts', icon: Icons.person_outline_rounded),
  'accounts': (ar: 'حساب جديد', en: 'a new account', area: 'accounts', icon: Icons.how_to_reg_outlined),
  'admins': (ar: 'مشرف', en: 'an admin', area: 'accounts', icon: Icons.admin_panel_settings_outlined),
  'roles': (ar: 'دور مشرف', en: 'an admin role', area: 'accounts', icon: Icons.badge_outlined),
  'parents': (ar: 'ولي أمر', en: 'a parent', area: 'accounts', icon: Icons.family_restroom_rounded),
  'parent-links': (ar: 'ربط ولي أمر', en: 'a parent link', area: 'accounts', icon: Icons.link_rounded),
  'sessions': (ar: 'جلسة', en: 'a session', area: 'security', icon: Icons.devices_rounded),
  'devices': (ar: 'أجهزة طالب', en: "a student's devices", area: 'security', icon: Icons.phonelink_setup_rounded),
  'courses': (ar: 'دورة', en: 'a course', area: 'courses', icon: Icons.menu_book_rounded),
  'publish_queue': (ar: 'نشر دورة', en: 'publishing a course', area: 'courses', icon: Icons.fact_check_outlined),
  'categories': (ar: 'قسم', en: 'a category', area: 'courses', icon: Icons.sell_outlined),
  'certificate_queue': (ar: 'شهادة', en: 'a certificate', area: 'courses', icon: Icons.workspace_premium_outlined),
  'package_review': (ar: 'باقة معلّم', en: "a teacher's package", area: 'money', icon: Icons.inventory_2_outlined),
  'packages': (ar: 'باقة', en: 'a package', area: 'money', icon: Icons.inventory_2_outlined),
  'subscriptions': (ar: 'اشتراك', en: 'a subscription', area: 'money', icon: Icons.card_membership_rounded),
  'plans': (ar: 'خطة اشتراك', en: 'a plan', area: 'money', icon: Icons.card_membership_rounded),
  'payments': (ar: 'دفعة', en: 'a payment', area: 'money', icon: Icons.payments_outlined),
  'transfers': (ar: 'تحويل', en: 'a transfer', area: 'money', icon: Icons.receipt_long_rounded),
  'withdrawals': (ar: 'سحب', en: 'a withdrawal', area: 'money', icon: Icons.account_balance_wallet_outlined),
  'payouts': (ar: 'مستحقات معلّم', en: "a teacher's payout", area: 'money', icon: Icons.account_balance_wallet_outlined),
  'points': (ar: 'نقاط', en: 'points', area: 'money', icon: Icons.bolt_rounded),
  'fees': (ar: 'رسوم', en: 'fees', area: 'money', icon: Icons.percent_rounded),
  'exports': (ar: 'ملف بيانات', en: 'a data file', area: 'exports', icon: Icons.file_download_outlined),
  'datacenter': (ar: 'بيانات', en: 'data', area: 'exports', icon: Icons.storage_rounded),
  'messages': (ar: 'رسالة', en: 'a message', area: 'messages', icon: Icons.campaign_outlined),
  'notifications': (ar: 'رسالة', en: 'a message', area: 'messages', icon: Icons.campaign_outlined),
  'complaints': (ar: 'تذكرة دعم', en: 'a support ticket', area: 'messages', icon: Icons.support_agent_rounded),
  'games': (ar: 'لعبة', en: 'a game', area: 'courses', icon: Icons.sports_esports_outlined),
  'quran': (ar: 'معلّم قرآن', en: 'a Quran teacher', area: 'courses', icon: Icons.auto_stories_rounded),
  'store': (ar: 'عنصر في المتجر', en: 'a store item', area: 'money', icon: Icons.shopping_bag_outlined),
  'help': (ar: 'صفحة مساعدة', en: 'a help page', area: 'settings', icon: Icons.help_outline_rounded),
  'settings': (ar: 'الإعدادات', en: 'the settings', area: 'settings', icon: Icons.settings_outlined),
  'theme': (ar: 'المظهر', en: 'the look', area: 'settings', icon: Icons.palette_outlined),
  'organizations': (ar: 'مؤسسة', en: 'an organization', area: 'accounts', icon: Icons.apartment_rounded),
};

const _verbs = <String, (String, String)>{
  'approve': ('الموافقة على {x}', 'Approved {x}'),
  'reject': ('رفض {x}', 'Rejected {x}'),
  'create': ('إضافة {x}', 'Added {x}'),
  'delete': ('حذف {x}', 'Deleted {x}'),
  'update': ('تعديل {x}', 'Edited {x}'),
  'assign': ('إسناد {x}', 'Assigned {x}'),
  'issue': ('إصدار {x}', 'Issued {x}'),
  'remind': ('تذكير بشأن {x}', 'Sent a reminder about {x}'),
  'run': ('تصدير {x}', 'Exported {x}'),
  'export': ('تصدير {x}', 'Exported {x}'),
  'import': ('استيراد {x}', 'Imported {x}'),
  'send': ('إرسال {x}', 'Sent {x}'),
  'suspend': ('إيقاف {x}', 'Suspended {x}'),
  'deactivate': ('إيقاف {x}', 'Suspended {x}'),
  'activate': ('تفعيل {x}', 'Activated {x}'),
  'verify': ('توثيق {x}', 'Verified {x}'),
  'publish': ('نشر {x}', 'Published {x}'),
  'restore': ('استعادة {x}', 'Restored {x}'),
  'purge': ('حذف {x} نهائيًا', 'Deleted {x} for good'),
  'reset': ('إعادة ضبط {x}', 'Reset {x}'),
  'settings': ('تعديل إعدادات {x}', 'Edited the settings of {x}'),
  'end': ('إنهاء {x}', 'Ended {x}'),
};

/// (the thing's key, the verb's key) of an action.
(String, String) _parse(String action) {
  final m = RegExp(r'^(POST|PUT|PATCH|DELETE)\s+(\S+)').firstMatch(action);
  if (m == null) {
    final dot = action.indexOf('.');
    return dot < 0 ? (action, 'update') : (action.substring(0, dot), action.substring(dot + 1));
  }
  final parts = [
    for (final s in m[2]!.split('/'))
      if (s.isNotEmpty && s != 'admin' && s != 'api' && s != 'v1' && !s.startsWith('{') && int.tryParse(s) == null) s,
  ];
  final thing = parts.where(_things.containsKey).firstOrNull ?? (parts.isEmpty ? '' : parts.first);
  final last = parts.isEmpty ? '' : parts.last;
  final verb = last != thing && _verbs.containsKey(last)
      ? last
      : switch (m[1]) { 'DELETE' => 'delete', 'POST' => 'create', _ => 'update' };
  return (thing, verb);
}

/// "publish_queue.approve" / "PUT /admin/courses/{id}" as a sentence; an action no word fits stays as the server's text.
String auditActionLabel(String action) {
  final key = 'ow_al_act_${action.replaceAll('.', '_')}';
  if (key.tr != key) return key.tr;
  final (thing, verb) = _parse(action);
  final x = _things[thing];
  final v = _verbs[verb];
  if (x == null || v == null) return action;
  return t(v.$1, v.$2).replaceAll('{x}', t(x.ar, x.en));
}

String auditTitle(AuditRow r) => (r.title ?? '').isNotEmpty ? r.title! : auditActionLabel(r.action);

String auditAreaLabel(String area) => 'ad6_aa_$area'.tr;

/// The area of a row's tag ("Courses"); `other` when nothing fits.
String auditArea(String action) {
  final (thing, verb) = _parse(action);
  if (verb == 'approve' || verb == 'reject') return 'approvals';
  return _things[thing]?.area ?? 'other';
}

IconData auditIcon(String action) {
  final (thing, verb) = _parse(action);
  return switch (verb) {
    'approve' => Icons.check_rounded,
    'reject' => Icons.close_rounded,
    'delete' || 'purge' => Icons.delete_outline_rounded,
    _ => _things[thing]?.icon ?? Icons.edit_outlined,
  };
}

/// "Windows, Chrome" of a browser's long name; a short text stays as it is.
String? auditDevice(String? agent) {
  if (agent == null || agent.isEmpty) return null;
  String? first(Map<String, String> names) => names.entries.where((e) => agent.contains(e.key)).firstOrNull?.value;
  if (!agent.contains('/')) return agent;
  final os = first({
    'Windows': t('ويندوز', 'Windows'),
    'iPhone': t('آيفون', 'iPhone'),
    'iPad': t('آيباد', 'iPad'),
    'Android': t('أندرويد', 'Android'),
    'Mac OS': t('ماك', 'Mac'),
    'Linux': t('لينكس', 'Linux'),
  });
  final app = first({
    'Edg/': t('إيدج', 'Edge'),
    'Firefox': t('فايرفوكس', 'Firefox'),
    'Chrome': t('كروم', 'Chrome'),
    'Safari': t('سفاري', 'Safari'),
    'Dart': t('التطبيق', 'the app'),
  });
  final both = [?os, ?app];
  return both.isEmpty ? agent : both.join('، ');
}

/// An address without its third part ("185.24.•••.12"); other shapes stay.
String? auditIp(String? ip) {
  final p = ip?.split('.');
  return p == null || p.length != 4 ? ip : '${p[0]}.${p[1]}.•••.${p[3]}';
}

const _fields = <String, (String, String)>{
  'price': ('السعر', 'Price'),
  'final_price': ('السعر بعد الخصم', 'Price after discount'),
  'status': ('الحالة', 'Status'),
  'name': ('الاسم', 'Name'),
  'name_ar': ('الاسم بالعربية', 'Arabic name'),
  'name_en': ('الاسم بالإنجليزية', 'English name'),
  'description': ('الوصف', 'Description'),
  'is_active': ('الحساب مفعّل', 'Active'),
  'is_published': ('منشور', 'Published'),
  'is_verified': ('موثّق', 'Verified'),
  'reason': ('السبب', 'Reason'),
  'role': ('الدور', 'Role'),
  'amount': ('المبلغ', 'Amount'),
  'title': ('العنوان', 'Title'),
  'message': ('الرسالة', 'Message'),
  'note': ('الملاحظة', 'Note'),
  'category_id': ('القسم', 'Category'),
  'teacher_id': ('المعلّم', 'Teacher'),
  'force': ('رغم التحذير', 'Despite the warning'),
};

/// `{price: 690}` as lines ("Price: 690").
String auditChanges(Map<String, dynamic> changes) => [
      for (final e in changes.entries)
        '${_fields[e.key] == null ? e.key : t(_fields[e.key]!.$1, _fields[e.key]!.$2)}: ${switch (e.value) {
          true => t('نعم', 'yes'),
          false => t('لا', 'no'),
          null => '—',
          final v => '$v',
        }}',
    ].join('\n');
