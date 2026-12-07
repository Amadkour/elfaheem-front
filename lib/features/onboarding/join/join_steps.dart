// lib/features/onboarding/join/join_steps.dart — the join flow's look (Learning Hub F5, D-1323): ONE calm page per
// question, the step's headline in the editorial role, a thin progress rule, Back and Next at the bottom.
//
//   JoinStep       role → country → levels → delivery → area → contact → confirm
//   JoinFlowView   plain values in (the draft, the countries, the catalog, an area loader), callbacks out; no
//                  provider and no request, so the layout harness pumps every step with fake data
//   JoinOptionCard a large selectable card (role, delivery)
//
// The levels reuse `EduStageGradePicker` (a student, a parent's child) and `TeachingLevelsStep` (a teacher); the area
// reuses `EduAreaPicker` with its optional street address.
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/auth/world_phone_field.dart';
import 'package:flutter_education_app/features/auth/auth_gate.dart';
import 'package:flutter_education_app/features/auth/auth_shell.dart' show AuthHelpButton, AuthLangButton, AuthLayout, authGap, authSubtitle, authTitle, kAuthCardWide;
import 'package:flutter_education_app/features/auth/auth_widgets.dart' show AuthDashedBox, AuthGhostButton, AuthLink, IconTextField, LinkRow;
import 'package:flutter_education_app/features/auth/auth_step_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/core/edu/edu_countries.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly, AppWipeSwitcher;
import 'package:flutter_education_app/design/edu_pickers.dart';
import 'package:flutter_education_app/features/auth/register_levels_step.dart' show ContactOnlyNote, TeachingLevelsStep;
import 'package:flutter_education_app/features/profile/study_profile/study_profile_form.dart' show StudyInterestsPicker;

import 'join_draft.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The design's pages: who you are · country, stage and grade (with how you study and, in person, where) · your
/// details. A parent's design (Pa2Gate) gives "how you study" its own page. `confirm` is the "all set" page after them.
enum JoinStep { role, levels, delivery, contact, confirm }

/// The steps a draft walks through; the segments of the step bar are the ones before `confirm`.
List<JoinStep> joinStepsFor(JoinDraft d) => [
      for (final s in JoinStep.values)
        if (s != JoinStep.delivery || d.isParent) s,
    ];

/// How many segments the step bar has: three (a parent four).
int joinSegments(JoinDraft d) => joinStepsFor(d).length - 1;

String joinRoleName(String role) => switch (role) {
      'teacher' => _t('معلم', 'Teacher'),
      'parent' => _t('ولي أمر', 'Parent'),
      _ => _t('طالب', 'Student'),
    };

String joinDeliveryName(String? d) => switch (d) {
      'online' => _t('عن بعد', 'Remote'),
      'in_person' => _t('حضوري في مركز', 'In person, at a centre'),
      _ => _t('أيهما', 'Either'),
    };

/// A large selectable card: an icon well, a title and one line, a check when chosen. 48 px+ target.
class JoinOptionCard extends StatelessWidget {
  const JoinOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.tone,
  });

  final IconData icon;

  /// The glyph box's tone (default: the area's).
  final KitTone? tone;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.card);
    return Semantics(
      button: true,
      selected: selected,
      label: [title, ?subtitle].join('. '),
      child: ExcludeSemantics(
        child: AppJelly(
          wide: true,
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.focus),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Ink(
                decoration: selected ? BoxDecoration(gradient: LinearGradient(colors: [c.cardBg, set.tint])) : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.primary),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md - AppSpace.hair),
                    child: Row(
                      children: [
                        AppIconBox(icon: icon, tone: tone ?? set.tone, size: AppTouch.min + AppSpace.hair),
                        const SizedBox(width: AppSpace.md - AppSpace.hair),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(title, style: AppType.tileTitle(context).copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                              if (subtitle != null) ...[
                                const SizedBox(height: AppSpace.hair),
                                Text(subtitle!, style: AppType.meta(context).copyWith(fontSize: 13.5)),
                              ],
                            ],
                          ),
                        ),
                        AppSpace.gapSm,
                        Container(
                          width: AppIconSize.lg + AppSpace.hair,
                          height: AppIconSize.lg + AppSpace.hair,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? set.a : null,
                            border: selected ? null : Border.all(color: c.kit.fieldEdge, width: AppBorder.strong),
                          ),
                          child: selected ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: set.btnFg) : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One step on screen. Every value comes in; [onEdit] runs a change on the draft and repaints.
class JoinFlowView extends StatelessWidget {
  const JoinFlowView({
    super.key,
    required this.step,
    required this.draft,
    required this.onEdit,
    required this.onBack,
    required this.onNext,
    required this.loadAreas,
    required this.address,
    required this.name,
    required this.phone,
    required this.childCode,
    this.countries = const [],
    this.catalog,
    this.catalogLoading = false,
    this.busy = false,
    this.onSkip,
    this.onGoTo,
    this.onSecondary,
    this.onLinkChild,
    this.parentExtra,
    this.interestChoices = const [],
    this.onPlace,
    this.onLogin,
    this.onLanguage,
    this.gate = false,
    this.linked,
    this.onToday,
  });

  /// The parent's frame (Pa2Gate) instead of the auth hero and card. The screen sets it when a step opens, so picking
  /// "parent" never swaps the page under the finger.
  final bool gate;

  /// The child just linked by its code (the last page then says so): its avatar, name and grade.
  final ({Widget avatar, String name, String grade})? linked;

  /// "Go to Today" of that page.
  final VoidCallback? onToday;

  /// "Have an account? Sign in" under the buttons (the design's last line); null = not shown (signed in).
  final VoidCallback? onLogin;

  /// The hero's language switch; null = none.
  final VoidCallback? onLanguage;

  /// A student's interests chips on the delivery step (owner 2026-11-27); empty = none shown.
  final List<(int, String)> interestChoices;

  /// A point confirmed on the map for the street address (the screen keeps the pin on the draft).
  final ValueChanged<AppPlace>? onPlace;

  final JoinStep step;
  final JoinDraft draft;
  final void Function(void Function() change) onEdit;
  final VoidCallback? onBack;

  /// Next; on the confirm step, the flow's main action.
  final VoidCallback? onNext;

  /// "Skip" under an optional step (area, contact).
  final VoidCallback? onSkip;

  /// The confirm step's "Edit" on one answer.
  final ValueChanged<JoinStep>? onGoTo;

  /// The confirm step's second action (create an account / browse).
  final VoidCallback? onSecondary;

  /// A signed-in parent's "Link my child" on the confirm step.
  final VoidCallback? onLinkChild;

  /// A parent's extra block under the child-code field on the contact step (the parent group's "create your child's
  /// account" fields, lib/features/parent/signup/); null = none.
  final Widget? parentExtra;

  final List<EduCountry> countries;
  final EduCountryCatalog? catalog;
  final bool catalogLoading, busy;
  final EduAreaLoader loadAreas;
  final TextEditingController address, name, phone, childCode;

  List<JoinStep> get _steps => joinStepsFor(draft);

  bool get canNext => switch (step) {
        JoinStep.levels => catalogLoading
            ? false
            : ((countries.isEmpty || draft.country != null) && ((catalog?.isEmpty ?? true) || draft.hasLevels)),
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final steps = _steps;
    final at = steps.indexOf(step).clamp(0, steps.length - 1);
    final (title, subtitle) = _heading();
    if (gate) return _gatePage(context, at);
    final gap = SizedBox(height: authGap(context));
    // redesign (Stu1Auth?screen=join): the auth hero ("Start right"), the card with the step rule, the question,
    // the answers and the buttons
    return Scaffold(
      backgroundColor: c.background,
      body: AuthLayout(
        kicker: _t('بداية موفّقة', 'Start right'),
        heroSubtitle: _t('ثلاثة أسئلة سريعة فقط.', 'Just three quick questions.'),
        heroTitle: _t('نرتّب لك كل شيء من أول يوم', 'We set everything up from day one'),
        squiggle: _t('أول يوم', 'day one'),
        title: title,
        subtitle: subtitle,
        // the card draws the step rule first, then the question (the design's order)
        header: false,
        maxWidth: kAuthCardWide,
        actions: onLanguage == null
            ? null
            : (onHero) => Row(mainAxisSize: MainAxisSize.min, children: [
                  AuthLangButton(arabic: AppConfig.lang == 'ar', onHero: onHero, onTap: onLanguage!),
                  AuthHelpButton(onHero: onHero),
                ]),
        body: (context, wide) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AuthStepProgress(step: (at + 1).clamp(1, joinSegments(draft)), of: joinSegments(draft)),
            gap,
            Semantics(header: true, child: Text(title, style: authTitle(context))),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              Text(subtitle, style: authSubtitle(context)),
            ],
            gap,
            AppWipeSwitcher(switchKey: step, child: _body(context)),
            gap,
            _actions(at),
            if (onLogin != null) ...[
              const SizedBox(height: AppSpace.xxs),
              LinkRow(
                key: const ValueKey('join.login'),
                message: _t('لديك حساب بالفعل؟', 'Have an account?'),
                linkText: _t('سجّل الدخول', 'Sign in'),
                onTap: onLogin!,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── The parent's frame (Pa2Gate) ──────────────────────────────────────────

  static List<String> gateSteps() => [
        _t('من أنت', 'Who you are'),
        _t('الدولة والصف', 'Country, grade'),
        _t('طريقة الدراسة', 'How'),
        _t('بياناتك', 'Your details'),
      ];

  Widget _gatePage(BuildContext context, int at) {
    final steps = gateSteps();
    final n = steps.length;
    final done = step == JoinStep.confirm;
    final first = name.text.trim().split(RegExp(r'\s+')).first;
    final kid = linked?.name.trim().split(RegExp(r'\s+')).first ?? '';
    final stepOf = _t('الخطوة ${appDigits('${at + 1}')} من ${appDigits('$n')}', 'Step ${at + 1} of $n');
    final (title, line) = switch (step) {
      JoinStep.role => (
          _t('نجهّز لك كل شيء على مقاسك', 'We set everything up for you'),
          _t('أربع خطوات قصيرة، ثم نعرض لك المواد المناسبة لصف ابنك.', "Four short steps, then the subjects of your child's grade."),
        ),
      JoinStep.levels => (
          _t('نعرض لك مواد صفه بالضبط', "Exactly your child's subjects"),
          _t('تختلف المناهج والمعلمون حسب الدولة والصف.', 'The curriculum and the teachers depend on the country and the grade.'),
        ),
      JoinStep.delivery => (
          _t('عن بعد أم حضوريًا؟', 'Remote or in person?'),
          _t('يمكنك تغيير ذلك لكل مادة عند الحجز.', 'You can change this for each subject when you book.'),
        ),
      JoinStep.contact => (
          _t('آخر خطوة: بياناتك', 'Last step: your details'),
          _t('وإن كان معك كود ابنك، نربطه بحسابك الآن.', "If you have your child's code, we link them now."),
        ),
      JoinStep.confirm => (
          first.isEmpty ? _t('أهلًا بك', 'Welcome') : _t('أهلًا بك يا $first', 'Welcome, $first'),
          linked != null
              ? _t('حسابك جاهز، وهذه المواد المناسبة لصف $kid.', "Your account is ready, and here are the subjects for $kid's grade.")
              : _t('راجع اختياراتك، ثم تصفّح المواد المناسبة.', 'Check your choices, then browse the right subjects.'),
        ),
    };
    return Scaffold(
      backgroundColor: context.colors.background,
      body: AuthGateLayout(
        barTitle: done ? _t('اكتملت الخطوات', 'All done') : joinRoleName('parent'),
        barLine: done ? null : '$stepOf${_t(': ', ': ')}${steps[at.clamp(0, n - 1)]}',
        kicker: done ? _t('تمّ', 'Done') : stepOf,
        title: title,
        subtitle: line,
        steps: done ? const [] : steps,
        at: at,
        onBack: onBack,
        actions: onLanguage == null
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                AuthLangButton(arabic: AppConfig.lang == 'ar', onHero: false, onTap: onLanguage!),
                const AuthHelpButton(onHero: false),
              ]),
        footer: onLogin == null
            ? null
            : LinkRow(
                key: const ValueKey('join.login'),
                message: _t('لديك حساب بالفعل؟', 'Have an account?'),
                linkText: _t('سجّل الدخول', 'Sign in'),
                onTap: onLogin!,
              ),
        body: (context, wide) => AppWipeSwitcher(
          switchKey: step,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            ...switch (step) {
              JoinStep.role => _gateRole(context, wide),
              JoinStep.levels => _gateLevels(context, wide),
              JoinStep.delivery => _gateDelivery(context, wide),
              JoinStep.contact => _gateContact(context, wide),
              JoinStep.confirm => _gateDone(context, wide),
            },
            if (!done) ...[
              AppSpace.gapMd,
              GateNav(
                backKey: const ValueKey('join.back'),
                nextKey: const ValueKey('join.next'),
                onBack: onBack,
                nextLabel: step == JoinStep.contact ? _t('أكمل التسجيل', 'Finish') : _t('التالي', 'Next'),
                onNext: canNext ? onNext : null,
                middle: step == JoinStep.contact && onSkip != null
                    ? AuthLink(key: const ValueKey('join.skip'), label: _t('تخطَّ', 'Skip'), onTap: onSkip!)
                    : null,
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _gateTitle(BuildContext context, String text) => Semantics(header: true, child: Text(text, style: gateSection(context)));

  List<Widget> _gateRole(BuildContext context, bool wide) => [
        _gateTitle(context, _t('من أنت؟', 'Who are you?')),
        AppSpace.gapMd,
        GateTiles(columns: wide ? 2 : 1, children: [
          for (final r in _roles(context))
            GateTile(key: ValueKey('join.role.${r.$1}'), icon: r.$2, title: r.$3, subtitle: r.$4, tone: r.$5, selected: _roleOn(r.$1), onTap: () => _pickRole(r.$1)),
        ]),
      ];

  List<Widget> _gateLevels(BuildContext context, bool wide) => [
        if (countries.length > 1) ...[
          _gateTitle(context, _t('من أي دولة؟', 'Which country?')),
          AppSpace.gapSm,
          _countryBody(context),
          AppSpace.gapMd,
        ],
        _gateTitle(context, _t('في أي صف ابنك أو ابنتك؟', "Your child's stage and grade")),
        AppSpace.gapMd,
        _levelsBody(context),
        AppSpace.gapMd,
        Text(_t('لديك أكثر من ابن؟ يمكنك إضافة الباقين بعد التسجيل من «ربط ابن».', 'More than one child? Add the others after you sign up, from "Link a child".'),
            style: AppType.meta(context).copyWith(height: 1.7)),
      ];

  List<Widget> _gateDelivery(BuildContext context, bool wide) => [
        _gateTitle(context, _t('كيف يفضّل ابنك الدراسة؟', 'How does your child want to learn?')),
        AppSpace.gapMd,
        GateTiles(columns: wide ? 3 : 1, children: [
          for (final (d, icon, sub, tone) in _ways(context))
            GateTile(
                key: ValueKey('join.delivery.${d ?? 'any'}'),
                icon: icon,
                title: joinDeliveryName(d),
                subtitle: sub,
                tone: tone,
                selected: draft.delivery == d,
                onTap: () => _pickWay(d)),
        ]),
        if (draft.delivery != 'online') ...[
          AppSpace.gapMd,
          _gateTitle(context, _t('أين تسكنون؟', 'Where do you live?')),
          AppSpace.gapSm,
          _areaBody(),
        ],
      ];

  List<Widget> _gateContact(BuildContext context, bool wide) {
    final set = AppAreaScope.of(context);
    final c = context.colors;
    final (nameField, phoneField) = _contactFields();
    return [
      _gateTitle(context, _t('بياناتك', 'Your details')),
      AppSpace.gapMd,
      GatePair(first: nameField, second: phoneField),
      AppSpace.gapMd,
      AuthDashedBox(
        radius: AppRadius.card,
        stroke: AppBorder.hairline,
        fill: set.tint.withValues(alpha: .35),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              AppIconBox(icon: Icons.link_rounded, size: AppIconButton.heroSize, tone: set.tone),
              AppSpace.gapSm,
              Flexible(
                child: Text(_t('كود ابنك أو ابنتك', "Your child's code"),
                    style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
              ),
              AppSpace.gapXs,
              AppStatusBadge(label: _t('اختياري', 'Optional')),
            ]),
            AppSpace.gapSm,
            // large, spaced letters in the middle (the code is read out or copied from the child's phone)
            TextField(
              key: const ValueKey('join.child_code'),
              controller: childCode,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              style: AppType.heading(context, optical: wide ? 30 : 24, sans: wide ? 28 : 23).copyWith(letterSpacing: AppSpace.xs, height: 1.2),
              decoration: InputDecoration(
                semanticCounterText: '',
                filled: true,
                fillColor: c.cardBg,
                hintText: '— — — —',
                hintStyle: AppType.heading(context, optical: wide ? 30 : 24, sans: wide ? 28 : 23).copyWith(color: c.textLight, height: 1.2),
                contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: wide ? AppSpace.md : AppSpace.sm + AppSpace.hair),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.nav),
                    borderSide: BorderSide(color: Color.lerp(set.tint, set.a, .3)!, width: AppBorder.focus)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.nav), borderSide: BorderSide(color: set.a, width: AppBorder.focus)),
              ),
            ),
            AppSpace.gapXs,
            Text(
                _t('تجده في تطبيق الطالب: الملف الشخصي ‹ ولي الأمر. إذا كتبته ربطناه بحسابك مباشرة.',
                    "In the student's app: Profile › Parent. Enter it and we link them right away."),
                style: AppType.meta(context).copyWith(height: 1.7)),
          ]),
        ),
      ),
      if (parentExtra != null) ...[AppSpace.gapMd, parentExtra!],
    ];
  }

  List<Widget> _gateDone(BuildContext context, bool wide) {
    final kid = linked;
    final browse = AppButton.hot(
      key: const ValueKey('join.finish'),
      label: _browseLabel(),
      expand: true,
      busy: busy,
      onPressed: busy ? null : onNext,
    );
    if (kid != null) {
      final first = kid.name.trim().split(RegExp(r'\s+')).first;
      return [
        GateDoneHead(
          title: _t('حسابك جاهز', 'Your account is ready'),
          subtitle: _t('ربطنا $first بحسابك. يمكنك الآن المتابعة والحجز.', '$first is linked to your account. You can follow and book now.'),
        ),
        GateChildRow(avatar: kid.avatar, name: kid.name, grade: kid.grade, tag: _t('تم الربط', 'Linked')),
        AppSpace.gapMd,
        GateActions(children: [
          browse,
          if (onToday != null)
            AuthGhostButton(key: const ValueKey('join.today'), accent: true, label: _t('اذهب إلى صفحة اليوم', 'Go to Today'), onPressed: onToday),
        ]),
      ];
    }
    return [
      GateDoneHead(
        title: _t('كل شيء جاهز', 'All set'),
        subtitle: _t('يمكنك تعديل أي اختيار من القلم بجانبه.', 'Change any answer with the pencil beside it.'),
      ),
      _summary(context),
      AppSpace.gapMd,
      if (onLinkChild != null)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: AppButton.primary(
              key: const ValueKey('join.link_child'),
              label: _t('اربط ابني بحسابي', 'Link my child'),
              icon: Icons.link_rounded,
              expand: true,
              busy: busy,
              onPressed: busy ? null : onLinkChild),
        ),
      GateActions(children: [
        browse,
        if (onSecondary != null)
          AuthGhostButton(
              key: const ValueKey('join.secondary'), accent: true, label: _t('أنشئ حسابًا', 'Create an account'), onPressed: busy ? null : onSecondary),
      ]),
    ];
  }

  String _browseLabel() {
    final g = catalog?.grade(draft.gradeId)?.name;
    return g == null ? _t('اعرض الدورات المناسبة', 'Show my courses') : _t('تصفّح مواد $g', 'Browse $g subjects');
  }

  (String, String) _heading() {
    final d = draft;
    return switch (step) {
      JoinStep.role => (
          _t('أهلًا بك! من أنت؟', 'Welcome! Who are you?'),
          '',
        ),
      JoinStep.levels => d.isTeacher
          ? (
              _t('ماذا تدرّس؟', 'What do you teach?'),
              _t('اختر المراحل، أو صفوفًا بعينها منها.', 'Pick the stages, or particular grades in them.'),
            )
          : d.isParent
              ? (
                  _t('في أي صف ابنك أو ابنتك؟', "Your child's stage and grade"),
                  _t('نعرض الدورات المناسبة لهذا الصف.', 'We show the courses for that grade.'),
                )
              : (
                  _t('في أي صف أنت؟', 'Your stage and grade'),
                  _t('نعرض الدورات المناسبة لصفّك.', 'We show the courses for your grade.'),
                ),
      JoinStep.delivery => (
          d.isTeacher ? _t('كيف تدرّس؟', 'How do you teach?') : _t('كيف تفضّل الدراسة؟', 'How do you want to learn?'),
          _t('يمكنك تغيير ذلك لاحقًا من الفلاتر.', 'You can change this later in the filters.'),
        ),
      JoinStep.contact => (
          _t('كيف نناديك؟', 'What should we call you?'),
          _t('اختياري: نملأ بها حسابك عند إنشائه.', 'Optional: we fill your account with it when you create it.'),
        ),
      JoinStep.confirm => (
          _t('كل شيء جاهز', 'All set'),
          _t('راجع اختياراتك، ويمكنك تعديل أي منها.', 'Check your choices; you can change any of them.'),
        ),
    };
  }

  Widget _body(BuildContext context) => switch (step) {
        JoinStep.role => _roleBody(context),
        JoinStep.levels => _levelsPage(context),
        JoinStep.delivery => _deliveryBody(context),
        JoinStep.contact => _contactBody(),
        JoinStep.confirm => _confirmBody(context),
      };

  Widget _column(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.xs + AppSpace.hair), children[i]],
        ],
      );

  /// Who signs up: each role wears its own tile colour (the design: blue · green · purple).
  List<(String, IconData, String, String, KitTone)> _roles(BuildContext context) {
    final kit = context.colors.kit;
    return [
      ('student', Icons.school_outlined, joinRoleName('student'), _t('مع مجموعات الطلاب', 'With the boys\' groups'), kit.primaryTone),
      ('student_f', Icons.school_outlined, _t('طالبة', 'Student (female)'), _t('مع مجموعات الطالبات', 'With the girls\' groups'), kit.hotTone),
      ('parent', Icons.people_outline_rounded, joinRoleName('parent'), _t('أتابع ابني أو ابنتي', 'I follow my child'), kit.ok),
      ('teacher', Icons.edit_outlined, joinRoleName('teacher'), _t('أدرّس وأنشر دوراتي', 'I teach and publish my courses'), kit.partnerTone),
    ];
  }

  bool _roleOn(String role) => switch (role) {
        'student_f' => draft.role == 'student' && draft.gender == 'f',
        'student' => draft.role == 'student' && draft.gender != 'f',
        _ => draft.role == role,
      };

  void _pickRole(String role) => onEdit(() {
        draft.role = role == 'student_f' ? 'student' : role;
        if (role == 'student') draft.gender = 'm';
        if (role == 'student_f') draft.gender = 'f';
      });

  Widget _roleBody(BuildContext context) => _column([
        for (final r in _roles(context))
          JoinOptionCard(
            key: ValueKey('join.role.${r.$1}'),
            icon: r.$2,
            title: r.$3,
            subtitle: r.$4,
            tone: r.$5,
            selected: _roleOn(r.$1),
            onTap: () => _pickRole(r.$1),
          ),
      ]);

  Widget _countryBody(BuildContext context) {
    if (countries.isEmpty) {
      return Text(_t('سنستخدم دولتك الافتراضية.', 'We use your default country.'), style: AppType.meta(context));
    }
    return Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: [
        for (final e in countries)
          AppChoiceChip(
            key: ValueKey('join.country.${e.code}'),
            label: e.name,
            selected: draft.country == e.code,
            onTap: () => onEdit(() => draft.setCountry(e.code)),
          ),
      ],
    );
  }

  Widget _levelsBody(BuildContext context) {
    if (catalogLoading) return const AppListSkeleton(items: 3, withAvatar: false);
    final stages = catalog?.stages ?? const <EduStage>[];
    if (draft.isTeacher) {
      return TeachingLevelsStep(
        stages: stages,
        selected: draft.teachingLevels,
        onChanged: (v) => onEdit(() => draft.teachingLevels = [...v]),
      );
    }
    final stage = catalog?.stage(draft.stageId);
    // the design's grade step: the stages as one segmented strip, the grades as number tiles (a first stage without
    // grades, before any choice, keeps the chip picker so a tap can still choose it)
    final shown = stage ?? (stages.isEmpty ? null : stages.first);
    if (shown != null && (stage != null || shown.hasGrades)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JoinGradeTiles(
            gate: gate,
            stages: stages,
            stageId: shown.id,
            gradeId: draft.gradeId,
            trackKey: draft.trackKey,
            onChanged: (s, g, tr) => onEdit(() {
              draft.stageId = s;
              draft.gradeId = g;
              draft.trackKey = tr;
            }),
          ),
          if (stage != null && stage.contactOnly) ...[AppSpace.gapMd, const ContactOnlyNote()],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EduStageGradePicker(
          stages: stages,
          stageId: draft.stageId,
          gradeId: draft.gradeId,
          trackKey: draft.trackKey,
          onChanged: (s, g, tr) => onEdit(() {
            draft.stageId = s;
            draft.gradeId = g;
            draft.trackKey = tr;
          }),
        ),
        if (stage != null && stage.contactOnly) ...[AppSpace.gapMd, const ContactOnlyNote()],
      ],
    );
  }

  List<(String?, IconData, String, KitTone)> _ways(BuildContext context) {
    final kit = context.colors.kit;
    return [
      ('online', Icons.videocam_outlined, _t('مباشر أو مسجّل، من أي مكان', 'Live or recorded, from anywhere'), kit.primaryTone),
      ('in_person', Icons.location_on_outlined, _t('في مركز قريب منك', 'At a centre near you'), kit.hotTone),
      (null, Icons.all_inclusive_rounded, _t('أرني كل شيء', 'Show me everything'), kit.ok),
    ];
  }

  void _pickWay(String? d) => onEdit(() {
        draft.delivery = d;
        if (d == 'online') draft.area1 = draft.area2 = null;
      });

  Widget _deliveryBody(BuildContext context) => _column([
        for (final (d, icon, sub, tone) in _ways(context))
          JoinOptionCard(
            key: ValueKey('join.delivery.${d ?? 'any'}'),
            icon: icon,
            tone: tone,
            title: joinDeliveryName(d),
            subtitle: sub,
            selected: draft.delivery == d,
            onTap: () => _pickWay(d),
          ),
        // where you are, only for a learner who studies in person or either way (the street address stays optional)
        if (draft.delivery != 'online') ...[
          AppSpace.gapSm,
          _areaBody(),
        ],
      ]);

  /// The design's second page: country (when there are several), stage and grade, and how you study with it, so
  /// "country and grade" is one question page. A parent's "how" is its own page.
  Widget _levelsPage(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (countries.length > 1) ...[_countryBody(context), AppSpace.gapLg],
          _levelsBody(context),
          if (!draft.isParent) ...[
            AppSpace.gapLg,
            Semantics(
              header: true,
              child: Text(draft.isTeacher ? _t('كيف تدرّس؟', 'How do you teach?') : _t('كيف تفضّل الدراسة؟', 'How do you want to learn?'),
                  style: AppType.section(context)),
            ),
            AppSpace.gapSm,
            _deliveryBody(context),
          ],
        ],
      );

  Widget _areaBody() => EduAreaPicker(
        loadAreas: loadAreas,
        level1: draft.area1,
        level2: draft.area2,
        labels: catalog?.geoLabels ?? const EduGeoLabels(),
        address: address,
        country: draft.country,
        place: draft.lat != null && draft.lng != null ? AppPlace(lat: draft.lat!, lng: draft.lng!, address: address.text.trim()) : null,
        onPlace: (p) => onPlace?.call(p),
        onChanged: (a1, a2) => onEdit(() {
          draft.area1 = a1;
          draft.area2 = a2;
        }),
      );

  (Widget, Widget) _contactFields() => (
        IconTextField(
          key: const ValueKey('join.name'),
          controller: name,
          label: _t('الاسم', 'Name'),
          icon: Icons.person_outline_rounded,
          textInputAction: TextInputAction.next,
        ),
        // any country (RULES §3): the picker builds the E.164 number
        WorldPhoneField(
          fieldKey: const ValueKey('join.phone'),
          controller: phone,
          label: _t('رقم الهاتف', 'Phone number'),
        ),
      );

  Widget _contactBody() => _column([
        _contactFields().$1,
        const SizedBox(height: AppSpace.xxs),
        _contactFields().$2,
        if (draft.isParent)
          AppField(
            key: const ValueKey('join.child_code'),
            controller: childCode,
            label: _t('كود ابنك أو ابنتك (اختياري)', "Your child's code (optional)"),
            helper: _t('تجده في تطبيق الطالب: الملف الشخصي ‹ ولي الأمر.', "In the student's app: Profile › Parent."),
            icon: Icons.link_rounded,
            ltr: true,
          ),
        if (draft.isParent && parentExtra != null) parentExtra!,
      ]);

  String _levelsText() {
    final cat = catalog;
    if (draft.isTeacher) {
      if (draft.teachingLevels.isEmpty) return '—';
      return [
        for (final l in draft.teachingLevels)
          l.gradeId == null
              ? (cat?.stage(l.stageId)?.name ?? '')
              : (cat?.grade(l.gradeId)?.name ?? ''),
      ].where((s) => s.isNotEmpty).join(_t('، ', ', '));
    }
    final parts = [cat?.stage(draft.stageId)?.name, cat?.grade(draft.gradeId)?.name].whereType<String>();
    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  String _countryText() {
    for (final e in countries) {
      if (e.code == draft.country) return e.name;
    }
    return draft.country ?? '—';
  }

  String _areaText() {
    final a = [draft.area2?.name, draft.area1?.name].whereType<String>().join(_t('، ', ', '));
    final addr = address.text.trim();
    final text = [if (a.isNotEmpty) a, if (addr.isNotEmpty) addr].join(' — ');
    return text.isEmpty ? '—' : text;
  }

  Widget _confirmBody(BuildContext context) => _summary(context);

  Widget _summary(BuildContext context) {
    final contact = [name.text.trim(), phone.text.trim()].where((s) => s.isNotEmpty).join(' · ');
    final rows = <(JoinStep, IconData, String, String)>[
      (JoinStep.role, Icons.badge_outlined, _t('أنا', 'I am'), joinRoleName(draft.role)),
      (JoinStep.levels, Icons.public_rounded, _t('الدولة', 'Country'), _countryText()),
      (
        JoinStep.levels,
        Icons.stairs_outlined,
        draft.isTeacher ? _t('أدرّس', 'I teach') : _t('الصف', 'Grade'),
        _levelsText()
      ),
      (draft.isParent ? JoinStep.delivery : JoinStep.levels, Icons.laptop_chromebook_rounded, _t('طريقة الدراسة', 'How'), joinDeliveryName(draft.delivery)),
      if (draft.delivery != 'online') (draft.isParent ? JoinStep.delivery : JoinStep.levels, Icons.location_on_outlined, _t('المنطقة', 'Area'), _areaText()),
      (JoinStep.contact, Icons.person_outline_rounded, _t('الاسم والهاتف', 'Name and phone'), contact.isEmpty ? '—' : contact),
    ];
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
            _SummaryRow(
              icon: rows[i].$2,
              label: rows[i].$3,
              value: rows[i].$4,
              onEdit: onGoTo == null ? null : () => onGoTo!(rows[i].$1),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actions(int at) {
    if (step == JoinStep.confirm) {
      final primaryLabel = draft.isTeacher
          ? _t('أنشئ حساب المعلم', 'Create my teacher account')
          : _t('اعرض الدورات المناسبة', 'Show my courses');
      final secondaryLabel = draft.isTeacher
          ? _t('تصفّح الدورات', 'Browse courses')
          : _t('أنشئ حسابًا', 'Create an account');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _primaryRow(
          at,
          AppButton.hot(
            key: const ValueKey('join.finish'),
            label: primaryLabel,
            icon: draft.isTeacher ? Icons.person_add_alt_1_rounded : Icons.search_rounded,
            expand: true,
            size: AppButtonSize.lg,
            busy: busy,
            onPressed: busy ? null : onNext,
          ),
        ),
        if (onLinkChild != null || onSecondary != null) ...[
          AppSpace.gapXs,
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
            if (onLinkChild != null)
              AppButton.tonal(
                  key: const ValueKey('join.link_child'),
                  label: _t('اربط ابني', 'Link my child'),
                  icon: Icons.link_rounded,
                  onPressed: busy ? null : onLinkChild),
            if (onSecondary != null)
              AppButton.ghost(key: const ValueKey('join.secondary'), label: secondaryLabel, onPressed: busy ? null : onSecondary),
          ]),
        ],
      ]);
    }
    final optional = step == JoinStep.contact;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _primaryRow(
        at,
        AppButton.primary(
          key: const ValueKey('join.next'),
          label: _t('التالي', 'Next'),
          expand: true,
          size: AppButtonSize.lg,
          onPressed: canNext ? onNext : null,
        ),
      ),
      if (optional && onSkip != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Center(child: AuthLink(key: const ValueKey('join.skip'), label: _t('تخطَّ', 'Skip'), onTap: onSkip!)),
      ],
    ]);
  }

  /// The wide forward button with "Back" before it at the start (every step after the first; the design's pair).
  Widget _primaryRow(int at, Widget primary) {
    if (at == 0 || onBack == null) return primary;
    return Row(children: [
      AppButton.secondary(key: const ValueKey('join.back'), label: _t('رجوع', 'Back'), size: AppButtonSize.lg, onPressed: onBack),
      AppSpace.gapSm,
      Expanded(child: primary),
    ]);
  }
}

/// A learner's stage and grade as the design draws them: the stages in a segmented strip (it scrolls when they do
/// not fit), the open stage's grades as tiles with the year's number large and its name under it, the chosen tile on
/// the area's tint with a check; a grade with tracks shows them as chips under the tiles.
class JoinGradeTiles extends StatelessWidget {
  const JoinGradeTiles({
    super.key,
    required this.stages,
    required this.stageId,
    required this.onChanged,
    this.gradeId,
    this.trackKey,
    this.gate = false,
  });

  /// The parent pages' smaller tiles and narrower strip.
  final bool gate;
  final List<EduStage> stages;

  /// The stage whose grades show (the chosen one, else the first).
  final int stageId;
  final int? gradeId;
  final String? trackKey;
  final void Function(int? stageId, int? gradeId, String? trackKey) onChanged;

  @override
  Widget build(BuildContext context) {
    final at = stages.indexWhere((s) => s.id == stageId).clamp(0, stages.length - 1);
    final stage = stages[at];
    EduGrade? grade;
    for (final g in stage.grades) {
      if (g.id == gradeId) grade = g;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (stages.length > 1)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: gate ? AppWidth.strip : double.infinity),
            child: AppTabs(
              key: const ValueKey('join.stages'),
              expand: true,
              items: [for (final s in stages) AppTabItem(s.name)],
              index: at,
              onChanged: (i) => onChanged(stages[i].id, null, null),
            ),
          ),
        ),
      if (stage.hasGrades && stage.grades.isNotEmpty) ...[
        AppSpace.gapMd,
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 280 ? 3 : 2;
          const gap = AppSpace.xs + AppSpace.hair;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (var i = 0; i < stage.grades.length; i++)
              SizedBox(
                width: w,
                child: _GradeTile(
                  small: gate,
                  key: ValueKey('join.grade.${stage.grades[i].id}'),
                  number: stage.grades[i].number > 0 ? stage.grades[i].number : i + 1,
                  name: stage.grades[i].name,
                  selected: stage.grades[i].id == gradeId,
                  onTap: () => onChanged(stage.id, stage.grades[i].id, null),
                ),
              ),
          ]);
        }),
      ],
      if (grade != null && grade.tracks.isNotEmpty) ...[
        AppSpace.gapMd,
        Text(_t('الشعبة', 'Track'), style: AppType.label(context).copyWith(color: context.colors.textMedium)),
        AppSpace.gapXs,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final t in grade.tracks)
            EduChoiceChip(label: t.name, selected: t.key == trackKey, onTap: () => onChanged(stage.id, grade!.id, t.key)),
        ]),
      ],
    ]);
  }
}

/// One grade: the year's number large in the area's ink, its name under it; chosen = the area's edge, its tint and a
/// check at the top corner.
class _GradeTile extends StatelessWidget {
  const _GradeTile({super.key, required this.number, required this.name, required this.selected, required this.onTap, this.small = false});

  final bool small;

  final int number;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: AppJelly(
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.focus),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: selected ? BoxDecoration(gradient: LinearGradient(colors: [c.cardBg, set.tint])) : null,
              child: Stack(fit: StackFit.passthrough, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(appDigits('$number'),
                        style: AppType.heading(context, optical: small ? 20 : 30, sans: small ? 20 : 28)
                            .copyWith(color: small ? c.textDark : set.ink, height: 1.2)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: small
                            ? AppType.meta(context)
                            : AppType.label(context).copyWith(fontSize: 13.5, color: c.textDark, fontWeight: FontWeight.w700)),
                  ]),
                ),
                if (selected && !small)
                  PositionedDirectional(
                    top: AppSpace.xs,
                    end: AppSpace.xs,
                    child: Container(
                      decoration: BoxDecoration(color: set.a, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(AppSpace.xxs),
                      child: Icon(Icons.check_rounded, size: AppIconSize.xs, color: set.btnFg),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.icon, required this.label, required this.value, this.onEdit});

  final IconData icon;
  final String label, value;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Row(
          children: [
            Icon(icon, size: AppIconSize.md, color: c.textMedium),
            AppSpace.gapSm,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: AppType.meta(context)),
                    Text(value, style: AppType.row(context), maxLines: 3, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: _t('تعديل: $label', 'Edit: $label'),
                icon: Icon(Icons.edit_outlined, size: AppIconSize.md, color: c.primary),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}
