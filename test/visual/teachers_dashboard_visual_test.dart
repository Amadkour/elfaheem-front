// VISUAL review renders (V5 T4): the teacher's packages dashboard and the package wizard's cover, outline and price
// steps in their review states, on a phone in Arabic and a desktop in English, written as PNG files to
// $T4_SHOTS (default build/visual/teachers). Not a CI suite; looked at by eye.
//
//   T4_SHOTS=<dir> flutter test test/visual/teachers_dashboard_visual_test.dart
@Tags(['visual'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_dashboard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/teachers_models_test.dart' show packageJson;
import 'home_screens_golden_test.dart' show pubspecFonts;

String _sdkFonts() {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) return '$root/bin/cache/artifacts/material_fonts';
  final exe = File(Platform.resolvedExecutable).absolute.path.replaceAll('\\', '/');
  return '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }

  for (final (family, assets) in pubspecFonts(File('pubspec.yaml').readAsStringSync())) {
    await load(family, assets);
  }
  final sdk = _sdkFonts();
  await load('Roboto', [for (final w in ['regular', 'medium', 'bold']) '$sdk/roboto-$w.ttf']);
  await load('MaterialIcons', ['$sdk/materialicons-regular.otf']);
}

final _shot = GlobalKey();
final _out = Platform.environment['T4_SHOTS'] ?? 'build/visual/teachers';

Widget _host(Widget child) {
  final theme = ThemeConfigProvider(api: ApiClient());
  final rtl = AppConfig.lang == 'ar';
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.materialTheme(dark: false),
      builder: (context, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
      home: RepaintBoundary(
        key: _shot,
        child: Builder(builder: (context) => Scaffold(backgroundColor: context.colors.background, body: T2Scope(child: child))),
      ),
    ),
  );
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build) async {
  final prevLang = AppConfig.lang;
  debugDisableShadows = false;
  try {
    for (final (size, lang) in const [(Size(390, 1500), 'ar'), (Size(1440, 1100), 'en')]) {
      AppConfig.lang = lang;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host(build()));
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final ro = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shot));
        final img = await ro.toImage();
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(_out).createSync(recursive: true);
        File('$_out/${name}_${lang}_${size.width.toInt()}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  } finally {
    AppConfig.lang = prevLang;
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

const _reason = 'الوصف لا يذكر عدد الحصص الأسبوعية ولا المستوى المطلوب للطالب، أضفهما ثم أعد الإرسال';

TeacherPackage _pkg({String status = 'draft', String? review, String? reason, Map<String, dynamic>? pending}) => TeacherPackage.fromJson({
      ...packageJson(owner: true, status: status, price: 450),
      'review_status': review,
      'review_reason': reason,
      'review_submitted_at': review == 'pending' ? '2026-11-30T10:00:00' : null,
      'pending_changes': pending,
      'duration_weeks': 8,
      'outline': [
        {'title': 'المقدمة وأحكام الاستعاذة', 'points': ['تعريف التجويد وحكمه', 'الاستعاذة والبسملة']},
        {'title': 'أحكام النون الساكنة والتنوين', 'points': ['الإظهار', 'الإدغام', 'الإقلاب', 'الإخفاء']},
      ],
    });

Map<String, dynamic> _row(int id, String title, {String review = 'approved', String? reason, bool changes = false, double total = 0, double pending = 0, int paid = 0}) => {
      'id': id,
      'title': title,
      'subject': id.isEven ? 'quran' : 'tajweed',
      'status': review == 'approved' ? 'published' : 'draft',
      'review_status': review,
      'review_reason': reason,
      'approved': review == 'approved',
      'has_pending_changes': changes,
      'price': 450,
      'final_price': 405,
      'currency': 'EGP',
      'start_date': '2026-12-07',
      'max_students': 12,
      'seats_taken': 9,
      'students': 8,
      'waitlist_count': id == 1 ? 3 : 0,
      'earnings': {'total': total, 'pending': pending, 'paid_seats': paid},
    };

TeacherDashboard _dash() => TeacherDashboard.fromJson({
      'packages': [
        _row(1, 'أحكام النون الساكنة والتنوين للمبتدئين', changes: true, total: 2835, pending: 405, paid: 7),
        _row(2, 'حفظ جزء عمّ في ثمانية أسابيع', total: 1620, paid: 4),
        _row(3, 'مخارج الحروف وصفاتها', review: 'rejected', reason: _reason),
        _row(4, 'تلاوة سورة البقرة مع التدبر', review: 'pending'),
      ],
      'students': 21,
      'earnings': {
        'total': 6255,
        'pending': 405,
        'packages_total': 4455,
        'by_package': [
          {'package_id': 1, 'title': 'أحكام النون الساكنة والتنوين للمبتدئين', 'currency': 'EGP', 'total': 2835, 'pending': 405, 'paid_seats': 7},
          {'package_id': 2, 'title': 'حفظ جزء عمّ في ثمانية أسابيع', 'currency': 'EGP', 'total': 1620, 'pending': 0, 'paid_seats': 4},
        ],
      },
    });

Widget _dashboard(TeacherDashboardBody body) => T2HeroScroll(
      width: AppWidth.content,
      hero: AppHero(
        title: t('باقاتك وطلابك وأرباحك', 'Your packages, students and earnings'),
        subtitle: t('حالة مراجعة كل باقة ومقاعدها وما ربحته منها في مكان واحد.', "Each package's review, seats and what it earned, in one place."),
      ),
      children: [body],
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('dashboard', (tester) async {
    await _render(tester, 'dashboard', () => _dashboard(TeacherDashboardBody(data: _dash(), onNew: () {}, onOpen: (_) {}, onRoster: (_) {})));
    await _render(tester, 'dashboard_empty', () => _dashboard(TeacherDashboardBody(data: const TeacherDashboard(), onNew: () {})));
  });

  testWidgets('wizard form', (tester) async {
    const course = CourseBrief(id: 1, nameAr: 'دورة', nameEn: 'Course', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);
    await _render(tester, 'wizard_new', () => PackageWizardForm(draft: PackageDraft(), course: course, onSave: () {}));
    await _render(tester, 'wizard_more', () => PackageWizardForm(draft: PackageDraft.of(_pkg()), package: _pkg(), course: course, moreOpen: true, onSave: () {}));
    final rejected = _pkg(review: 'rejected', reason: _reason);
    await _render(tester, 'wizard_rejected', () => PackageWizardForm(draft: PackageDraft.of(rejected), package: rejected, course: course, onSave: () {}));
    final waiting = _pkg(status: 'published', review: 'approved', pending: {'price': 500.0});
    await _render(tester, 'wizard_changes_waiting', () => PackageWizardForm(draft: PackageDraft.of(waiting), package: waiting, course: course, onSave: () {}));
  });
}
