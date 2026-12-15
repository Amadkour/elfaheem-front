// The R2 seat side: the home-visit contact form, the teacher's contact card and the student's mode cards with their
// price and availability chips (open / few / full). Each at 320 and 1400 px, Arabic and English, text scale 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_card.dart';
import 'package:flutter_education_app/features/courses/seats/seat_contact_form.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart';
import 'package:flutter_education_app/features/courses/seats/seat_request_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _contact = SeatContact(
  name: 'عبد الرحمن محمد عبد العزيز الشريف الحسيني',
  phone: '+201012345678',
  address: '12 شارع عباس العقاد، الدور الثالث، شقة 5، بجوار مسجد الرحمن، مدينة نصر',
  landmark: 'أمام محطة المترو الرئيسية وبجوار الصيدلية الكبيرة',
  notes: 'أفضّل الزيارة بعد صلاة العصر يومي السبت والثلاثاء إن أمكن ذلك',
  areaName: 'مدينة نصر، القاهرة',
);

SeatPlan _plan() => SeatPlan(
      enabled: true,
      place: 'مدينة نصر، القاهرة',
      modes: const [
        SeatMode(mode: 'online', availability: 'open', price: 300),
        SeatMode(mode: 'in_person', capacity: 12, availability: 'few', left: 3, price: 450.5),
        SeatMode(mode: 'home', needsContact: true, availability: 'full', full: true, price: 800),
      ],
    );

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('contact form fields', (t) => expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SeatContactFields(
              name: TextEditingController(text: _contact.name),
              phone: TextEditingController(),
              address: TextEditingController(),
              landmark: TextEditingController(text: _contact.landmark),
              notes: TextEditingController(text: _contact.notes),
              loadAreas: (_) async => const <EduArea>[],
              onArea: (_, _) {},
              showErrors: true,
            ),
          )));

  testWidgets('contact card', (t) => expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SeatContactCard(contact: _contact, onCall: () {}, onMaps: () {}),
              const SizedBox(height: 8),
              const SeatContactCard(contact: SeatContact(name: 'منى', phone: '+201000000000', address: 'شارع النيل')),
            ]),
          )));

  testWidgets('mode cards: open, few, full', (t) => expectNoLayoutErrors(
      t,
      () => SingleChildScrollView(
            child: SeatRequestBody(
              courseTitle: 'رياضيات الصف الثالث الثانوي',
              plan: _plan(),
              mode: 'in_person',
              note: TextEditingController(),
              onMode: (_) {},
              onSend: () {},
              onCancel: () {},
              onContinue: () {},
              onEditContact: () {},
            ),
          )));

  test('the learner chip follows availability and full', () {
    expect(const SeatMode(mode: 'online').chip, 'open');
    expect(const SeatMode(mode: 'home', availability: 'few', left: 2).chip, 'few');
    expect(const SeatMode(mode: 'home', availability: 'full').soldOut, isTrue);
    expect(SeatMode.fromJson({'mode': 'home'}).needsContact, isTrue);
  });
}
