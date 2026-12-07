// Group A2 split d: the new super-admin pieces (sup_parts_d, the feature side sheet, the channel check, the tax
// panel) through the layout harness: 320x640 and 1400x900, Arabic and English, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_number_field.dart';
import 'package:flutter_education_app/features/admin/admin_auth_settings_page.dart';
import 'package:flutter_education_app/features/admin/admin_features_page.dart';
import 'package:flutter_education_app/features/admin/edu/edu_admin_api.dart';
import 'package:flutter_education_app/features/admin/edu/edu_levels_page.dart';
import 'package:flutter_education_app/features/admin/sup/sup_parts_d.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

void main() {
  testWidgets('panel, switch rows, fields, banner, option card, grid', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: SupGrid(children: [
          SupPanel(title: 'عنوان طويل جدًا لبطاقة إعدادات المنصة كلها', trailing: const Text('٣'), children: [
            SupSwitchRow(
              title: 'إشعار قبل انتهاء الاشتراك بثلاثة أيام لكل الطلاب',
              subtitle: 'يوصل للطالب وولي الأمر',
              value: true,
              onChanged: (_) {},
              leading: Builder(builder: (context) => SupGlyph(Icons.notifications_rounded, supRoleTone(context))),
            ),
            const SupField(label: 'المبلغ', helper: 'من 1 إلى 10', child: TextField()),
            SupBox(text: 'البطاقات، تحويل بنكي، محفظة إلكترونية', onTap: () {}),
            const SupBanner(text: 'تغيير الطريقة يطبّق على الطلبات الجديدة فقط.', lead: 'انتبه', tone: SupBannerTone.warn),
            SupOptionCard(title: 'سهل: كود من الطالب', subtitle: 'الطالب يشارك كود', selected: true, onTap: () {}),
          ]),
          const SupPanel(children: [Text('—')]),
        ]),
      ),
    );
  });

  testWidgets('save bar in its dock', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SupSaveDock(
        bar: SupSaveBar(count: 12, onSave: () {}, onUndo: () {}, note: 'يطبّق على الحسابات الجديدة فقط'),
        child: const SizedBox.expand(),
      ),
    );
  });

  testWidgets('confirm view with a typed word', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: SupConfirmView(
          title: 'توقف الدفع في المنصة كلها؟',
          message: 'يخفي كل طرق الدفع والاشتراك',
          danger: true,
          typeWord: 'إيقاف',
          typed: 'إيقاف',
          confirmLabel: 'أوقفها الحين',
          consequences: const [SupConsequence('تختفي من كل التطبيقات فورًا', warn: true), SupConsequence('ترجّعها بضغطة')],
          onCancel: () {},
          onConfirm: () {},
        ),
      ),
    );
  });

  testWidgets('feature side sheet', (tester) async {
    final ar = TextEditingController(text: 'وصف'), en = TextEditingController(text: 'Description');
    addTearDown(ar.dispose);
    addTearDown(en.dispose);
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: FeatureDetailView(
          title: 'الحصص المباشرة مع تسجيل تلقائي',
          featureKey: 'live_sessions.recording.auto',
          platforms: const [('android', 'Android', true), ('ios', 'iOS', false), ('web', 'Web', true)],
          descAr: ar,
          descEn: en,
          onPlatform: (_, _) {},
          onAllAdmins: (_) {},
          onOrg: (_) {},
          onSave: () {},
          onCancel: () {},
          onGuide: () {},
          onDelete: () {},
          deletable: true,
        ),
      ),
    );
  });

  testWidgets('channel check', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: AuthChannelCheckView(
          name: 'رسالة نصية',
          icon: Icons.sms_rounded,
          ready: false,
          link: false,
          missing: const ['SMS_PROVIDER', 'SMS_API_KEY'],
          onClose: () {},
        ),
      ),
    );
  });

  testWidgets('tax panel', (tester) async {
    for (final (v, incl) in const [(14.0, true), (5.0, false), (0.0, false)]) {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: EduTaxPanel(
            country: EduCountryRow(code: 'EG', nameAr: 'مصر', nameEn: 'Egypt', currency: 'EGP', vatPercent: v, pricesIncludeVat: incl),
            onSave: (_) {},
          ),
        ),
      );
    }
  });

  testWidgets('segment, dark panel, consequences, tags, number with a unit', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          SupSegment<int>(options: const {12: '١٢ ساعة (٥:٣٠ م)', 24: '٢٤ ساعة (١٧:٣٠)'}, value: 12, onChanged: (_) {}),
          const SupDarkPanel(child: Text('الوقت الآن في المنصة')),
          const SupConsequenceBox([
            SupConsequence('يدفع المعلّم الجديد الرسوم ثم ينتظر موافقة الإدارة على حسابه'),
            SupConsequence('المعلمون الذين في منتصف التسجيل سيُطلب منهم الدفع', warn: true),
          ]),
          const SupTag('من إعدادات المنصة'),
          const AppNumberField.plain(label: 'الأيام بين تغيير الأجهزة', initialValue: 30, unit: 'يوم', min: 1, max: 365, helper: 'من ١ إلى ٣٦٥'),
        ]),
      ),
    );
  });

  testWidgets('sheet with two buttons', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SupSheet(
        title: 'إضافة نموذج بالاسم',
        subtitle: 'يُنزَّل في الخلفية وتستطيع متابعة عملك',
        footer: [for (final l in ['تنزيل', 'إلغاء']) FilledButton(onPressed: () {}, child: Text(l))],
        children: const [Text('—')],
      ),
    );
  });

  testWidgets('a plain number shows Arabic digits and gives its controller Latin ones', (tester) async {
    AppConfig.lang = 'ar';
    final ctrl = TextEditingController(text: '30');
    addTearDown(ctrl.dispose);
    num? got;
    await tester.pumpWidget(layoutHost(AppNumberField.plain(controller: ctrl, unit: 'يوم', onChanged: (v) => got = v)));
    expect(find.text('٣٠'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '٤٥');
    expect((got, ctrl.text), (45, '45'));
  });
}
