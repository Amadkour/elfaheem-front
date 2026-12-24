// Visual review renders of the gov-org screens for the org QA job (docs/org-qa/PLAN.md §7); NOT a CI suite:
//
//   flutter test test/visual/org_qa_golden_test.dart --update-goldens
//
// -> test/visual/goldens/org_qa_<scene>_<width>_<light|dark>.png, Arabic, at 390x844 and 1440x900.
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/org/govorg/go_acad_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_acad_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_ctl_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_ctl_pages.dart';
import 'package:flutter_education_app/core/display/display_settings.dart';
import 'package:flutter_education_app/design/app_display.dart';
import 'package:flutter_education_app/features/org/govorg/go_sa_models.dart';
import 'package:flutter_education_app/features/org/govorg/go_sa_pages.dart';
import 'package:flutter_education_app/features/org/govorg/go_space_models.dart' hide GoTtGrid;
import 'package:flutter_education_app/features/org/govorg/go_space_pages.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_api.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_build.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_controller.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_grid.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_models.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_my_week.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_publish.dart';
import 'package:flutter_education_app/features/org/govorg/timetable/go_tt_wizard.dart';
import 'package:flutter_test/flutter_test.dart';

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
  final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  for (final p in (cfg['packages'] as List).cast<Map<String, dynamic>>()) {
    if (p['name'] != 'cupertino_icons') continue;
    final root = Uri.parse('${p['rootUri']}');
    final dir = root.isAbsolute ? root.toFilePath() : File('.dart_tool/${p['rootUri']}').absolute.path;
    final font = File('$dir/assets/CupertinoIcons.ttf');
    if (font.existsSync()) await load('packages/cupertino_icons/CupertinoIcons', [font.path]);
  }
}

final _shot = GlobalKey();


Widget _host(Widget Function() child, {required bool dark}) {
  final theme = ThemeConfigProvider(api: ApiClient());
  final rtl = AppConfig.lang == 'ar';
  return ThemeConfigScope(
    provider: theme,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      // the app's font fallback (Latin face for Arabic text), so glyphs like arrows draw as they do in the app
      theme: displayTheme(theme.materialTheme(dark: false), const DisplayPrefs()),
      darkTheme: displayTheme(theme.materialTheme(dark: true), const DisplayPrefs()),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
      home: RepaintBoundary(key: _shot, child: Builder(builder: (_) => child())),
    ),
  );
}

double _hiddenExtent(WidgetTester tester) {
  var extra = 0.0;
  for (final e in find.byType(Scrollable).evaluate()) {
    final s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis != Axis.vertical || !s.position.hasContentDimensions) continue;
    extra = math.max(extra, s.position.maxScrollExtent);
  }
  return extra;
}


const p4long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';

Map<String, dynamic> p4item(int id, String review, {String original = 'not_required', String by = 'student'}) => {
      'id': id,
      'key': 'k$id',
      'name_ar': 'شهادة إتمام الثانوية العامة الأصلية مع بيان الدرجات رقم $id',
      'copies': 1,
      'supplied_by': by,
      'mandatory': id != 3,
      'review': review,
      'review_ar': review == 'returned' ? 'مرتجعة' : 'مقبولة',
      'reason': review == 'returned' ? 'الصورة غير واضحة' : null,
      'original': original,
      'original_ar': original == 'held' ? 'الأصل لدى الكلية' : 'الأصل مطلوب',
      'file_url': 'https://drive.example.com/file/d/$id/view',
    };

Map<String, dynamic> p4file({String status = 'data_completed'}) => {
      'id': 7,
      'file_no': '2026-0007',
      'status': status,
      'status_ar': 'اكتملت البيانات',
      'name_ar': p4long,
      'user_id': 40,
      'nid_masked': '**********0123',
      'frozen': false,
      'fields': [
        {'key': 'national_id', 'label_ar': 'الرقم القومي', 'source': 'imported', 'value': '**********0123', 'locked': true},
        {'key': 'mobile', 'label_ar': 'الهاتف المحمول', 'source': 'student', 'value': '01001234567', 'locked': false, 'step': 'contact', 'required': true},
        {'key': 'address', 'label_ar': 'العنوان', 'source': 'student', 'value': null, 'locked': false, 'step': 'contact', 'required': true},
        {'key': 'guardian_name', 'label_ar': 'اسم ولي الأمر', 'source': 'student', 'value': p4long, 'locked': false, 'step': 'guardian', 'required': true},
      ],
      'items': [p4item(1, 'accepted', original: 'held'), p4item(2, 'returned', original: 'awaited'), p4item(3, 'missing'), p4item(4, 'missing', by: 'staff')],
      'readiness': {
        'flags': {'medical': false, 'fees': true, 'identity_sighted': false, 'declaration_signed': false},
        'ready': false,
        'chips': ['أوراق ناقصة', 'الكشف الطبي', 'لم تُطابَق الهوية', 'الإقرار غير موقّع'],
      },
      'flags': {'assisted': true},
    };

const p5long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';

const p5course = 'مقرر تحليل وتصميم الخوارزميات المتقدمة وتطبيقاتها في نظم المعلومات';

Map<String, dynamic> p5term() => {'id': 4, 'year': '2026/2027', 'kind': 'term1', 'window': 'registration', 'channel': 'student_and_counter'};

Map<String, dynamic> p5reg({String status = 'rejected'}) => {
      'id': 9,
      'user_id': 40,
      'name': p5long,
      'status': status,
      'status_ar': 'مرفوض',
      'origin': 'counter',
      'load': 15,
      'clean': false,
      'lines': [
        {
          'course_id': 1,
          'code': 'CS301',
          'name_ar': p5course,
          'credits': 3,
          'state': 'enrolled',
          'meetings': [
            {'day': 'sunday', 'from': '08:00', 'to': '09:30', 'room': 'المدرج الكبير بالمبنى الرئيسي'},
          ],
        },
        {'course_id': 2, 'code': 'CS302', 'name_ar': p5course, 'credits': 3, 'state': 'pending', 'meetings': []},
      ],
      'validation': {
        'warnings': [
          {'code': 'below_min', 'message': 'العبء أقل من الحد الأدنى (12 ساعة)', 'rule': 'REG-R7', 'article': 'المادة 12 من اللائحة الداخلية للكلية'},
        ],
      },
      'decision': {'verdict': 'reject', 'by_name': p5long, 'reason': 'المقرر لا يناسب خطتك الدراسية في هذا الفصل، برجاء مراجعة المرشد'},
      'counter': {'officer': p5long, 'reason': 'تعذّر على الطالب الدخول إلى حسابه', 'signed_form': true},
      'advisor': {'user_id': 3, 'name': p5long},
      'escalated': true,
      'can_approve': true,
      'can_edit': true,
      'can_appeal': true,
    };

Map<String, dynamic> p5me({bool hold = false, Map<String, dynamic>? reg}) => {
      'term': p5term(),
      'holds': [
        if (hold) {'id': 1, 'kind': 'financial', 'unit': 'الشؤون المالية', 'message': 'يوجد حجب خدمة من الشؤون المالية بسبب مصروفات غير مسددة'},
      ],
      'plan': {
        'lines': [1, 2],
        'limit': {'min': 12, 'max': 15},
        'available': [
          for (var i = 1; i <= 6; i++) {'course_id': i, 'code': 'CS30$i', 'name_ar': p5course, 'credits': i == 6 ? 1 : 3, 'ok': i != 5, 'in_plan': i < 3},
        ],
      },
      'registration': reg,
      'cgpa': 1.8,
      'earned': 5,
      'advisor': {'user_id': 3, 'name': p5long},
      'name': p5long,
    };

const p6long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';

const p6room = 'معمل الحاسبات الرئيسي بالدور الثالث في مبنى الكليات الجديد';

Map<String, dynamic> p6ticket({String status = 'new', List<String> actions = const ['assign', 'reject', 'duplicate']}) => {
      'id': 7,
      'space': p6room,
      'sector': 'computers',
      'description': 'الجهاز رقم 14 لا يعمل منذ بداية الأسبوع ولا تظهر الشاشة عند التشغيل',
      'status': status,
      'priority': 'urgent',
      'blocks_use': true,
      'block_confirmed': false,
      'assignee': {'name': p6long},
      'metoo': 12,
      'respond_by': '2026-12-17T10:00:00',
      'wait_reason': 'parts',
      'request_number': 'SP-2026-00042',
      'actions': actions,
      'work_log': [
        {'text': 'تم فحص الجهاز وتبين تلف وحدة التغذية الكهربائية'},
      ],
      'downtime_hours': 26.5,
      'reporter': p6long,
    };

Map<String, dynamic> p6space({String status = 'active', bool full = true}) => {
      'id': 3,
      'room_id': 11,
      'code': 'LAB-3-01',
      'name': p6room,
      'type': 'computer_lab',
      'status': status,
      'band': status == 'active' ? 'busy' : 'out',
      'capacity_teaching': 28,
      'capacity_exam': 20,
      'stations': 30,
      'working_stations': 22,
      'building': {'name': 'مبنى الكليات الجديد'},
      'floor': '3',
      'owning_unit': {'name': 'قسم علوم الحاسب'},
      'keeper': {'name': p6long},
      'keeper_label': 'مسؤول المعمل',
      'booking_policy': 'approval',
      'features': ['projector', 'ac'],
      'open_tickets': 2,
      'completeness': {'done': full ? 9 : 6, 'of': 9, 'missing': full ? [] : ['keeper_id', 'area_m2', 'extinguisher_expiry']},
      'today': [
        {'course': 'مقرر تحليل وتصميم الخوارزميات المتقدمة', 'period': '08:00 – 09:30'},
      ],
      'qr_link': '/app/gov/space/5/abcDEF1234',
      'norm_warning': 'السعة أقل من المعيار للمساحة المسجلة',
      'items': [
        {'id': 1, 'tag': 'PC-014', 'name': 'جهاز حاسب مكتبي بشاشة 24 بوصة', 'serial': 'SN-99887766', 'custodian': p6long, 'condition': 'faulty', 'position': 'الصف الثاني', 'flag': 'missing'},
      ],
      'tickets': [p6ticket()],
      'readiness': [
        {'id': 2, 'status': 'due', 'kind': 'term', 'due_on': '2026-12-20', 'lines': [], 'signers': []},
      ],
      'can_edit': true,
      'can_manage': true,
    };

const p7long = 'عبد الرحمن محمد عبد العزيز السيد الشرقاوي';

const p7course = 'مبادئ نظم المعلومات الإدارية وتطبيقاتها في المؤسسات الحكومية';

List<Map<String, dynamic>> p7lamps(int on) => [
      for (final (i, k) in ['received', 'numbered', 'entered', 'reviewed', 'locked', 'opened'].indexed) {'key': k, 'label_ar': 'مرحلة $k', 'on': i < on},
    ];

final p7setup = {
  'session': {'id': 1, 'name': 'امتحانات الفصل الدراسي الأول 2026 / 2027', 'kind': 'final', 'status': 'setup', 'status_ar': 'التشكيل'},
  'scopes': [
    {
      'id': 4,
      'control_id': 9,
      'name': 'كنترول الفرقة الأولى',
      'levels': ['الفرقة الأولى'],
      'head': {'name': p7long},
      'mine': true,
      'grid_status': 'approved',
    },
    {'id': 5, 'control_id': 10, 'name': 'كنترول الفرقة الثانية', 'levels': <String>[], 'head': {'name': null}},
  ],
  'cohorts': ['الفرقة الأولى', 'الفرقة الثانية', 'الفرقة الثالثة'],
  'coverage': {
    'uncovered': ['الفرقة الثانية', 'الفرقة الثالثة'],
    'overlaps': <String>[],
  },
};

final p7board = {
  'scope': p7setup['scopes'] is List ? (p7setup['scopes'] as List).first : {},
  'belt': [
    {'stage': 'entered', 'label_ar': 'تم الرصد', 'count': 3},
  ],
  'rows': [
    {'sheet_id': 2, 'course': p7course, 'component': 'written', 'stage': 'entered', 'stage_ar': 'تم الرصد', 'lamps': p7lamps(3), 'open_discrepancies': 2, 'exceptions': 1},
  ],
};

Map<String, dynamic> p7sheet({bool blind = true, bool rows = true}) => {
      'id': 2,
      'course': p7course,
      'component': 'written',
      'max_value': 60,
      'stage': 'entered',
      'stage_ar': 'تم الرصد',
      'entry_open': true,
      'secret_status': 'sealed',
      'vault_keys': 1,
      'locked': true,
      'my_duties': ['entry'],
      'lamps': p7lamps(4),
      'blind': blind,
      if (rows)
        'rows': [
          {'row_id': 1, 'secret_number': '10234', 'name': blind ? null : p7long, 'value': 41.5, 'status': 'present'},
          {'row_id': 2, 'secret_number': '10235', 'value': null, 'status': 'cheating', 'status_ar': 'محروم — محضر غش', 'flagged': true},
          {
            'row_id': 3,
            'secret_number': '10236',
            'value': 30,
            'discrepancy': {'id': 8, 'round': 'entry', 'values': [30, 33]},
            'exception': true,
          },
        ],
    };

final p7me = {
  'sessions': [
    {
      'session': {'name': 'امتحانات الفصل الدراسي الأول'},
      'seat_no': '1042',
      'timetable_status_ar': 'إعلان نهائي',
      'exams': [
        {'course': p7course, 'date': '2027-01-10', 'start_time': '09:00', 'hall': 'المدرج الكبير بمبنى الكليات', 'committee': 'لجنة 4'},
      ],
    },
  ],
  'results': [
    {'course': p7course, 'letter': 'B+', 'percent': 78.5, 'withheld': false},
    {'course': 'الرياضيات', 'withheld': true, 'status_ar': 'نتيجة محجوبة'},
  ],
};

Map<String, dynamic> p9board({List<Map<String, dynamic>> findings = const [], int unplaced = 0, String status = 'draft', Map<String, dynamic> review = const {}}) => {
      'version': {'id': 7, 'status': status},
      'review': review,
      'revision': 3,
      'days': ['sun', 'mon'],
      'periods': [
        {'id': 1, 'label': '1', 'from': '08:00', 'to': '09:00'}
      ],
      'placements': [
        {'key': 'ga1.1', 'activity_id': 1, 'title': 'Databases', 'day': 'sun', 'period_ids': [1], 'room_id': 4, 'room': 'Hall 1', 'instructor_ids': [9]}
      ],
      'findings': findings,
      'can_edit': true,
      'health': {'hard': findings.where((f) => f['severity'] != 'soft').length, 'soft': 0, 'unplaced': unplaced, 'ready': findings.isEmpty && unplaced == 0},
    };

Map<String, dynamic> p9finding() => {
      'code': 'instructor_clash',
      'severity': 'hard',
      'text_ar': 'تعارض محاضر',
      'text_en': 'Instructor clash',
      'keys': ['ga1.1'],
      'fixes': [
        {
          'kind': 'move',
          'label_ar': 'انقل إلى الاثنين',
          'label_en': 'Move to Monday',
          'ops': [
            {'op': 'move', 'key': 'ga1.1', 'day': 'mon', 'period_id': 1}
          ]
        }
      ],
    };

Map<String, dynamic> pwpayload({bool published = true}) => {
      'on': '2026-12-16',
      'week_start': '2026-12-12',
      'version_id': published ? 7 : null,
      'roles': ['instructor', 'student'],
      'items': [
        {'date': '2026-12-13', 'day': 'sun', 'start': '08:00', 'end': '09:30', 'key': 'ga1.1', 'title': 'نظم قواعد البيانات مع عنوان طويل جدًّا ليتحقق عدم تجاوز العرض في الشاشات الضيقة', 'room': 'قاعة 101', 'role': 'instructor', 'provisional': false, 'parity': 'odd', 'exception': null},
        {'date': '2026-12-13', 'day': 'sun', 'start': '13:00', 'end': '14:30', 'key': 'ga2.1', 'title': 'Algorithms', 'room': null, 'role': 'student', 'provisional': true, 'exception': {'code': 'dated_block', 'text_ar': 'لقاء ملغى', 'text_en': 'Cancelled'}},
        {'date': '2026-12-14', 'day': 'mon', 'start': '10:00', 'end': '11:30', 'key': 'ga3.1', 'title': 'Lab', 'room': 'معمل', 'role': 'student', 'provisional': false, 'parity': 'even'},
      ],
    };

Map<String, dynamic> _fx(String n) => jsonDecode(File('test/fixtures/payloads/$n.json').readAsStringSync()) as Map<String, dynamic>;

class _FakeApi extends GoTtApi {
  _FakeApi() : super(1);
  @override
  Future<GoTtBoard> board(int vid) async => GoTtBoard.fromJson(_fx('govorg_tt_board'));
}

Future<void> _render(WidgetTester tester, String name, Widget Function() build, {bool dark = false}) async {
  final prevLang = AppConfig.lang;
  debugDisableShadows = false;
  try {
    for (final size in const [Size(390, 844), Size(1366, 768), Size(1440, 900)]) {
      for (final isDark in [false, if (dark) true]) {
        AppConfig.lang = 'ar';
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_host(build, dark: isDark));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        for (var i = 0; i < 3; i++) {
          final extra = _hiddenExtent(tester);
          if (extra < 1) break;
          tester.view.physicalSize = Size(size.width, math.min(2600, tester.view.physicalSize.height + extra));
          for (var j = 0; j < 4; j++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        final e = tester.takeException();
        expect(e, isNull, reason: '$name ${size.width.toInt()}: $e');
        if (size.width != 1366) await expectLater(find.byKey(_shot), matchesGoldenFile('goldens/org_qa_${name}_${size.width.toInt()}_${isDark ? 'dark' : 'light'}.png'));
      }
    }
  } finally {
    AppConfig.lang = prevLang;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    debugDisableShadows = true;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

Widget _page(Widget child) => Scaffold(body: child);
Widget _scroll(Widget child) => Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child));

void main() {
  setUpAll(() async {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    await _loadFonts();
  });
  setUp(() {
    AppConfig.disableList = [];
    AppConfig.lang = 'ar';
  });

  testWidgets('admission_board', (t) => _render(t, 'admission_board', () {
        final b = GoSaBoard.fromJson({
          'cycle': {'id': 1, 'year': '2026/2027', 'starts_on': '2026-08-01', 'status': 'open', 'files': 320, 'desk_capacity': 150},
          'stations': [
            for (final (k, l, n) in const [
              ('nominated', 'مرشح', 90),
              ('account_activated', 'تفعيل الحساب', 70),
              ('data_completed', 'استكمال البيانات', 55),
              ('ready_for_desk', 'جاهز للشباك', 30),
              ('enrolled', 'مقيد', 70),
              ('no_show', 'لم يحضر', 5),
            ])
              {'key': k, 'label_ar': l, 'count': n},
          ],
          'queue': 12,
          'imported': true,
        });
        return _page(GoSaBoardBody(board: b, onNewCycle: () {}, onOpen: (_) {}, onClose: (_) {}, onEnrol: (_) {}, onImport: () {}, onStation: (_) {}, onQueue: () {}));
      }, dark: true));

  testWidgets('admission_file',
      (t) => _render(t, 'admission_file', () => _page(GoSaFileBody(file: GoSaFile.fromJson(p4file()), onFlag: (_) {}, onWaive: (_) {}, onRelease: () {}))));

  testWidgets('registration', (t) => _render(t, 'registration', () {
        final v = GoValidation.fromJson({
          'blocks': [
            {'code': 'max_load', 'message': 'العبء الدراسي 16 ساعة يتجاوز الحد الأقصى المسموح (15 ساعة) لمعدلك التراكمي', 'rule': 'REG-R7', 'article': 'المادة 12 من اللائحة'},
          ],
          'load': 16,
          'limit': {'min': 12, 'max': 15},
        });
        return _page(GoRegBody(me: GoRegMe.fromJson(p5me()), selected: const {1, 2, 3, 4, 6}, validation: v, onToggle: (_, _) {}, onSubmit: () {}));
      }, dark: true));

  testWidgets('advisor_queue', (t) => _render(t, 'advisor_queue', () {
        final q = GoAdvisorQueue.fromJson({
          'tiles': {'clean': 31, 'review': 9, 'unregistered': 14},
          'rows': [p5reg(status: 'submitted'), p5reg(status: 'confirmed')],
          'unregistered': [
            for (var i = 0; i < 3; i++) {'user_id': i, 'name': p5long},
          ],
        });
        return _page(GoAdvisorBody(queue: q, onApproveClean: () {}, onOpen: (_) {}, onMessage: (_) {}));
      }));

  testWidgets('control_scope', (t) => _render(t, 'control_scope', () {
        final book = GoCtlBook.fromJson({'id': 1, 'version': 2, 'status': 'council_approved', 'stats': {'counted': 400, 'passed': 300, 'pass_rate': 75.0}});
        return _page(GoCtlScopeBody(
            board: GoCtlBoard.fromJson(p7board), book: book, onSheet: (_) {}, onCheckin: () {}, onGrid: () {}, onMercy: () {}, onBuildBook: () {}, onBookStep: (_) {}, onHandoff: () {}));
      }, dark: true));

  testWidgets('control_setup', (t) => _render(t, 'control_setup',
      () => _page(GoCtlSetupBody(setup: GoCtlSetup.fromJson(p7setup), onScope: (_) {}, onDeclare: () {}, onTimetable: () {}, onRota: () {}, onCover: () {}))));

  testWidgets('tt_grid', (t) async {
    final c = GoTtController(_FakeApi(), 7);
    await c.load();
    await _render(t, 'tt_grid', () => _scroll(GoTtGrid(controller: c)));
  });

  testWidgets('tt_publish', (t) => _render(t, 'tt_publish', () => _page(GoTtPublishBody(
      board: GoTtBoard.fromJson(p9board(findings: [p9finding()], unplaced: 2, status: 'approved')),
      refCtrl: TextEditingController(),
      dateCtrl: TextEditingController(),
      deanCtrl: TextEditingController(),
      onCompare: () {},
      onExport: () {},
      onPublish: () {}))));

  testWidgets('ex_rota_short', (t) => _render(t, 'ex_rota_short', () => _page(GoExRotaBody(
      rota: GoExRota.fromJson({
        'duties': [
          {'id': 1, 'name': 'د. هدى سالم', 'role': 'observer', 'points': 1, 'status': 'proposed'},
        ],
        'fairness': {'average': 1, 'max': 1, 'spread': 0, 'within': true, 'tolerance': 1},
        'shortages': [
          {'committee_id': 4, 'slot_id': 1, 'needed': 2, 'assigned': 1},
          {'committee_id': 5, 'slot_id': 1, 'needed': 2, 'assigned': 0},
        ],
      }),
      committeeNames: const {4: 'لجنة 1 · هياكل البيانات · 2027-01-10', 5: 'لجنة 2 · هياكل البيانات · 2027-01-10'},
      onPublish: () {}))));

  testWidgets('tt_wizard', (t) => _render(t, 'tt_wizard', () => _scroll(GoTtWizard(
      step: 1,
      onStep: (_) {},
      termName: 'الفصل الدراسي الأول 2026',
      parity: false,
      onParity: (_) {},
      preflight: const GoTtPreflight(lines: [
        GoTtPreflightLine(code: 'cannot_fit', blocker: true, text: 'لا توجد معامل كافية: 14 فترة مطلوبة و8 متاحة فقط.', fixKind: 'add_room'),
        GoTtPreflightLine(code: 'split_mismatch', text: 'المجموعة ب في «برمجة» بلا لقاء عملي.', fixKind: 'open_course'),
      ], ready: false),
      onOpenFix: (_) {},
      buildStep: const GoTtBuildProgress(progress: 40, onStop: null)))));

  testWidgets('space', (t) => _render(t, 'space', () => _page(GoSpaceBody(
      space: GoSpace.fromJson(p6space(status: 'out_of_service', full: false)),
      onStatus: (_) {},
      onCapacity: () {},
      onReport: () {},
      onBook: () {},
      onItem: (_) {},
      onSignReadiness: (_) {},
      onTicket: (_) {}))));

  testWidgets('maintenance_board', (t) => _render(t, 'maintenance_board', () {
        final b = GoBoard.fromJson({
          'columns': {
            for (final k in const ['new', 'assigned', 'waiting']) k: [p6ticket(status: k)],
          },
          'can_assign': true,
        });
        return _page(GoBoardBody(board: b, onOpen: (_) {}));
      }));

  testWidgets('my_week', (t) => _render(t, 'my_week', () => _page(GoTtMyWeekView(week: GoTtMyWeek.fromJson(pwpayload())))));
}
