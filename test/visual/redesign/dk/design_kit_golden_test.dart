// Review renders of the shared design fixes (w29): the subject page's pinned bar bleeding like its hero, the
// selected chip in light and dark, one selected style in the booking flow, the More page's switch box, the guest
// course row's place line, the guest subject page with an empty section, the wizard's "get ready" card.
// Compared by eye, not a CI suite:
//
//   flutter test test/visual/redesign/dk --update-goldens [--plain-name chips]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/booking/booking_flow_page.dart';
import 'package:flutter_education_app/features/courses/student/details/subject_guest_space.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_frame.dart' show WzReadyCard;
import 'package:flutter_education_app/features/guest/guest_home_parts.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/bk_fakes.dart';
import '../../../support/redesign/sb_subject_fakes.dart';
import '../kit_golden_harness.dart';

const _sizes = [Size(320, 640), Size(390, 844), Size(1400, 900)];

Widget _chips() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (area, role) in const [
        (null, null),
        (AppArea.learn, null),
        (AppArea.games, null),
        (AppArea.quran, null),
        (null, AppRoleAccent.teacher),
        (null, AppRoleAccent.parent),
      ])
        Builder(builder: (context) {
          final row = Wrap(spacing: AppSpace.xs, children: [
            AppChip(label: 'الكل', selected: true, onTap: () {}),
            AppChip(label: 'أونلاين', onTap: () {}),
            AppChip(label: 'حضوري', count: 4, selected: true, icon: Icons.place_outlined, onTap: () {}),
          ]);
          return area != null
              ? AppAreaScope(area: area, child: row)
              : (role != null ? AppAreaScope.role(role: role, child: row) : row);
        }),
    ]);

List<CourseModel> _courses() {
  final all = (jsonDecode(File('test/fixtures/payloads/guest_home.json').readAsStringSync()) as Map)['other_courses'] as List;
  // the payload is a real one from another market: these rows are a Saudi teacher's, priced in riyals
  final first = Map<String, dynamic>.from(all.first as Map);
  final base = <String, dynamic>{...first, 'currency': 'SAR', 'teacher': <String, dynamic>{...first['teacher'] as Map<String, dynamic>, 'name': 'فهد القحطاني', 'country': 'SA'}};
  return [
    CourseModel.fromJson({...base, 'id': 1, 'name_ar': 'رياضيات ثالث متوسط', 'delivery_mode': 'in_person', 'in_person_place': 'center'}),
    CourseModel.fromJson({...base, 'id': 2, 'name_ar': 'الفيزياء للصف الثاني الثانوي', 'delivery_mode': 'both', 'in_person_place': 'both'}),
    CourseModel.fromJson({...base, 'id': 3, 'name_ar': 'القدرات الكمي', 'delivery_mode': 'online'}),
  ];
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());
  setUp(bkUseRiyadh);

  Future<void> render(WidgetTester t, String name, Widget Function() build,
          {bool grow = false, bool scaffold = true, Future<void> Function(WidgetTester)? act}) =>
      kitRender(t, name, build, storage: storage, sizes: _sizes, langs: const ['ar'], grow: grow, scaffold: scaffold, act: act);

  Widget page(Widget child) => BasePage(useWebCard: true, enableFooterWidget: false, width: AppWidth.wide, child: child);

  testWidgets('subject bar', (t) => render(t, 'dk_bar', () => page(demoGuestSpace()), scaffold: false));
  testWidgets('subject bar, scrolled', (t) => render(t, 'dk_bar_scrolled', () => page(demoGuestSpace()), scaffold: false,
      act: (t) => t.drag(find.byType(CustomScrollView).first, const Offset(0, -260))));
  testWidgets('chips', (t) => render(t, 'dk_chips', () => Padding(padding: const EdgeInsets.all(AppSpace.md), child: _chips())));
  testWidgets('booking place', (t) => render(t, 'dk_bk_place', () => BookFlowPage(controller: demoBkController(inPerson: true), autoload: false), grow: true));
  testWidgets('booking times', (t) =>
      render(t, 'dk_bk_times', () => BookFlowPage(controller: demoBkController(step: 3, kind: 'individual'), autoload: false), grow: true));
  testWidgets('booking propose', (t) => render(
      t, 'dk_bk_propose', () => BookFlowPage(controller: demoBkController(step: 3, kind: 'individual', proposing: true), autoload: false), grow: true));
  testWidgets('more switches', (t) => render(
      t,
      'dk_more',
      () => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: AppMoreGrid(sections: [
              AppMoreSection.tiles(title: 'الإعدادات', tone: 1, children: [
                AppSettingsTile(
                    icon: Icons.notifications_active_rounded,
                    label: 'الإشعارات',
                    trailing: AppSwitch(value: true, onChanged: (_) {}, semanticLabel: 'n')),
                AppSettingsTile(icon: Icons.tune_rounded, label: 'المظهر واللغة', subtitle: 'اللغة والوضع الداكن', onTap: () {}),
              ]),
              AppMoreSection.tiles(title: 'الحساب والأمان', tone: 2, children: [
                AppSettingsTile(icon: Icons.lock_reset_rounded, label: 'الأمان', onTap: () {}),
                AppSwitchTile(icon: Icons.person_rounded, title: 'الحساب الشخصي', value: false, onChanged: (_) {}),
              ]),
            ]),
          )));
  testWidgets('guest courses', (t) => render(
      t, 'dk_guest_courses', () => SingleChildScrollView(padding: const EdgeInsets.all(AppSpace.md), child: GuestCoursesCard(courses: _courses(), onOpen: (_) {}))));
  testWidgets('guest page, an empty section', (t) => render(
      t,
      'dk_guest_empty',
      () => SubjectGuestSpace(
            title: 'رياضيات ثالث متوسط',
            teacher: 'فهد القحطاني',
            price: 'من ٣٠٠ ر.س',
            extras: const [SizedBox.shrink()],
            includes: const ['مسار كامل يمشي مع المنهج', 'دفتر وتمارين لكل درس'],
            steps: demoSubjectSteps(live: false),
          ),
      grow: true));
  testWidgets('wizard ready', (t) => render(
      t,
      'dk_ready',
      () => const SingleChildScrollView(
            padding: EdgeInsets.all(AppSpace.md),
            child: WzReadyCard(items: [
              ('اسم الدورة ووصفها', true),
              ('صورة الغلاف', true),
              ('المواعيد', false),
              ('السعر', false),
              ('أول درس', false),
            ]),
          )));
}
