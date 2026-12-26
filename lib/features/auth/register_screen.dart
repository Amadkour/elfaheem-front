// ─────────────────────────────────────────────────────────────────────────────
// features/auth/register_screen.dart
// Registration screen with server-driven Terms & Conditions gate.
// User must scroll to the bottom of every section before the accept checkbox
// unlocks — and must tick the checkbox before the submit button activates.
// ─────────────────────────────────────────────────────────────────────────────
library;

import 'world_phone_field.dart';
import 'package:flutter_education_app/design/app_side_sheet.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

import 'dart:async';
import 'dart:typed_data';
import 'auth_step_progress.dart';
import 'signup_photo.dart';
import 'package:flutter/material.dart';
import 'kid_code/kid_code_api.dart' show kKidCodeFeature;
import 'kid_code/kid_code_screen.dart';
import 'package:flutter_education_app/features/auth/verified_screen.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show LegalLinksRow, openLegalPage;
import 'package:flutter_education_app/features/hubs/private_religion.dart' show religionOff, religionSignUpFields;
import 'package:flutter_education_app/features/profile/about/about_terms_model.dart';
import 'package:flutter_education_app/features/profile/about/about_terms_provider.dart';
import 'package:flutter_education_app/features/profile/private/religion_sheet.dart' show ReligionPick;
import 'auth_provider.dart';
import '../../utils/helpers.dart';
import 'auth_gate.dart';
import 'auth_shell.dart';
import '../../design/app_tokens.dart';
import 'auth_widgets.dart';
import 'google_auth_flow.dart';
import 'verify_way.dart';
import 'username.dart';
import 'username_field.dart';
import 'package:flutter_education_app/features/rewards/invited_by_field.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';
import 'package:flutter_education_app/features/onboarding/join/join_draft.dart';
import 'package:flutter_education_app/features/onboarding/join/join_steps.dart' show joinRoleName;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart' show StudyProfileStepPage;
import 'package:flutter_education_app/design/app_charts.dart' show appInk;
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/design/app_area.dart' show AppAreaScope;
import 'package:flutter_education_app/design/app_buttons.dart' show AppButton;

// ══════════════════════════════════════════════════════════════════════════════
//  Register Screen
// ══════════════════════════════════════════════════════════════════════════════

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.initialRole});

  /// 'teacher' / 'student' / 'parent': preselects that role (the landing's "teach on Alfaheem" link).
  final String? initialRole;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();

  /// The country picked on the phone field (sent as `phone_country`; never the residence).
  String? _phoneCountry;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmedPasswordController = TextEditingController();
  final _dobController = TextEditingController();
  final _usernameController = TextEditingController();

  /// Games v3 (CONTRACT §8): the optional "Invited by @username", folded (kill switch rewards.referral).
  final _invitedByController = TextEditingController();
  final _rolController = ExpansibleController();

  /// The optional @username: where its check stands, and the submit's USERNAME_* error (shown on the field).
  UsernameStatus _usernameStatus = UsernameStatus.empty;
  UsernameError? _usernameError;

  /// The username field is shown (kill switch `auth.username` off).
  bool get _usernameOn => !AppConfig.disableList.contains(kUsernameFeatureKey);

  /// A typed username that is still being checked, or is taken / reserved / invalid.
  bool get _usernameBlocks => _usernameOn && _usernameStatus.blocksSubmit;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  /// Whether the user has ticked the "I accept" checkbox after reading terms.
  bool _termsAccepted = false;

  /// The verification way the student picked (null = the first one the admin allows).
  VerifyWay? _pickedWay;

  /// The study step's values (D-790), kept when the student goes back to the form; and the submit's busy state the
  /// step page shows.
  StudyProfile _study = StudyProfile.empty;

  /// The optional, private choice of the study step (hubs U4): in this page's memory until the account is made.
  ReligionPick? _religion;
  final _busy = ValueNotifier<bool>(false);

  /// The optional photo (D-2231): kept on the device until the first sign-in uploads it.
  Uint8List? _photo;

  /// The optional details (photo, date of birth, a phone nothing needs, username, who invited me) are folded under one
  /// button: the first screen asks only what the server requires.
  bool _moreOpen = false;

  /// The date of birth is asked up front only when the study step's settings require it (the server refuses the study
  /// step without it); hidden by its kill switch, the server decides.
  bool _dobRequired(MyAuthProvider p) =>
      _hasStudyStep(p) && p.studySettings.required.contains('dob') && !AppConfig.disableList.contains('register.dob');

  /// The phone sits on the first screen while it is needed (or not known yet), and when one is already filled in;
  /// otherwise with the optional details, under the way to verify that may ask for it.
  bool _phoneFirst(MyAuthProvider p, List<VerifyWay> ways) =>
      !p.policyLoaded || p.verifyByPhone || ways.isEmpty || ways.first.isPhone ||
      (!_moreOpen && (_phoneController.text.trim().isNotEmpty || (_pickedWay?.isPhone ?? false)));

  DateTime selectedDate = DateTime.now().subtract(
    const Duration(days: 360 * 20),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pre = widget.initialRole;
      if (pre != null) {
        final a = context.read<MyAuthProvider>();
        final i = a.roles.indexWhere((r) => r['text'] == pre);
        if (i >= 0) setState(() => a.selectedRole = a.roles[i]);
      }
      context.read<MyAuthProvider>().loadSpecialization(context);
      context.read<MyAuthProvider>().loadPolicy();
      context.read<AboutTermsProvider>().loadTerms(context);
      _prefillFromJoin();
    });
  }

  /// The join flow's answers (D-1323): the role, the name and phone, and a student's study step. Only into empty
  /// fields, and only when the draft is for the role this page opened with.
  Future<void> _prefillFromJoin() async {
    final d = await JoinDraft.load();
    if (d == null || !mounted) return;
    final pre = widget.initialRole;
    if (pre != null && pre != d.role) return;
    final a = context.read<MyAuthProvider>();
    setState(() {
      if (pre == null) {
        final i = a.roles.indexWhere((r) => r['text'] == d.role);
        if (i >= 0) a.selectedRole = a.roles[i];
      }
      if (_fullNameController.text.isEmpty) _fullNameController.text = d.name;
      if (_phoneController.text.isEmpty) _phoneController.text = d.phone;
      if (d.role == 'student' && d.stageId != null) _study = d.studyProfile;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    _fullNameController.dispose();
    _passwordController.dispose();
    _confirmedPasswordController.dispose();
    _dobController.dispose();
    _usernameController.dispose();
    _invitedByController.dispose();
    _busy.dispose();
    super.dispose();
  }

  // ── Open terms bottom-sheet ───────────────────────────────────────────────
  Future<void> _openTerms() async {
    context.read<AboutTermsProvider>().clearSelection();
    final accepted = await showAppSideSheet<bool>(
      context,
      withCloseBar: false, // the sheet's own header carries the close button
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<AboutTermsProvider>(),
        child: const _TermsBottomSheet(),
      ),
    );
    if (mounted && accepted == true) setState(() => _termsAccepted = true);
  }

  // ── Submit ────────────────────────────────────────────────────────────────
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmedPasswordController.text) {
      Fluttertoast.showToast(
        msg: 'password must be identical',
        timeInSecForIosWeb: 3,
        backgroundColor: context.colors.dangerBase,
      );
      return;
    }
    if (_dobController.text.isEmpty && _dobRequired(context.read<MyAuthProvider>())) {
      showAppNotice('su_dob_required'.tr, error: true);
      return;
    }
    if (_usernameBlocks) {
      showAppNotice(
        _usernameStatus == UsernameStatus.checking
            ? 'username_wait_check'.tr
            : 'username_fix_first'.tr,
        error: _usernameStatus != UsernameStatus.checking,
      );
      return;
    }
    final authProvider = context.read<MyAuthProvider>();
    if (authProvider.selectedRole == null) {
      Fluttertoast.showToast(
        msg: 'please select your role',
        timeInSecForIosWeb: 3,
        backgroundColor: context.colors.dangerBase,
      );
      return;
    }
    if (!_termsAccepted) {
      Fluttertoast.showToast(
        msg: 'يجب قراءة والموافقة على الشروط والأحكام',
        timeInSecForIosWeb: 3,
        backgroundColor: context.colors.dangerBase,
      );
      return;
    }
    // The way the student picked (or the first one of the priority list).
    final allWays = verifyWaysForChannels(
      authProvider,
      policyChannels(authProvider),
    );
    final pickedWay = allWays.contains(_pickedWay)
        ? _pickedWay
        : (allWays.isEmpty ? null : allWays.first);
    // A phone is needed when the picked way uses it, or when the admin requires it anyway.
    final mustPhone =
        authProvider.verifyByPhone || (pickedWay?.isPhone ?? false);
    if (mustPhone && _phoneController.text.trim().isEmpty) {
      Fluttertoast.showToast(
        msg: 'phone_required'.tr,
        timeInSecForIosWeb: 3,
        backgroundColor: context.colors.dangerBase,
      );
      return;
    }
    // A new student answers ONE short study step first (stage + grade, D-790), unless the super admin switched it off
    // or the kill switch hides it; its button creates the account.
    final studyStep = authProvider.selectedRole!['text'] == 'student' &&
        authProvider.studySettings.signupStep &&
        !AppConfig.disableList.contains(kStudyProfileFeatureKey);
    if (studyStep) {
      await Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: '/register/study'),
        builder: (_) => StudyProfileStepPage(
          initial: _study,
          settings: authProvider.studySettings,
          busy: _busy,
          onChanged: (v) => _study = v,
          religion: _religion,
          onReligion: (v) => _religion = v,
          onSubmit: (v) => _submit(authProvider, pickedWay, study: v),
        ),
      ));
      return;
    }
    await _submit(authProvider, pickedWay);
  }

  Future<void> _submit(MyAuthProvider authProvider, VerifyWay? pickedWay, {StudyProfile? study}) async {
    _busy.value = true;
    final success = await authProvider.register(
      gmail: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      phoneCountry: _phoneCountry,
      dob: _dobController.text.trim().isEmpty ? null : _dobController.text.trim(), // optional: "" is no date (422)
      password: _passwordController.text,
      name: _fullNameController.text.trim(),
      way: pickedWay?.name,
      username: _usernameOn ? _usernameController.text : null,
      studyProfile: study?.toJson(withDob: false),
      invitedBy: _invitedByController.text,
      privateFields: study == null || religionOff() ? const {} : religionSignUpFields(_religion?.value, _religion?.consent),
    );
    if (success) _religion = null;
    _busy.value = false;
    if (success && _photo != null) await PendingSignupPhoto.save(_emailController.text.trim(), _photo!);
    if (!mounted) return;
    // D-800: a refusal sent from the study step is about the form underneath (a taken username or e-mail, a weak
    // password): back to the form, where its inline error shows; the step's values are kept (onChanged)
    if (!success && study != null) {
      Navigator.of(context).popUntil((r) => r.settings.name != '/register/study');
    }
    // taken / reserved / invalid at submit: the field shows why, with the server's suggestions
    if (!success && authProvider.usernameError != null) {
      setState(() => _usernameError = authProvider.usernameError);
    }
    if (success) {
      // the join flow's answers are in the account now; a teacher's levels still go with the profile step (D-1323)
      if (authProvider.selectedRole?['text'] != 'teacher') JoinDraft.clear();
      // Open the verification page on the way the student chose (they can still switch there).
      final pendingWays = verifyWaysForChannels(
        authProvider,
        authProvider.pendingChannels,
      );
      final chosen = pendingWays.contains(_pickedWay) ? _pickedWay : null;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            initialWay: chosen,
            channels: authProvider.pendingChannels,
            phoneNumber: _phoneController.text.trim(),
            email: _emailController.text.trim(),
            role: authProvider.selectedRole!['text'],
          ),
        ),
        (route) => false,
      );
    } else {
      Helpers.showMessage(
        authProvider.errorMessage ?? 'Registration failed',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MyAuthProvider>(
      builder: (context, provider, _) {
        if (widget.initialRole == 'parent') return _gatePage(provider);
        return AuthScaffold(
          kicker: 'sa_register_kicker'.tr,
          heroTitle: 'sa_register_hero'.tr,
          squiggle: 'sa_register_squiggle'.tr,
          heroSubtitle: 'su_register_hero_sub'.tr,
          title: 'sa_register_title'.tr,
          subtitle: 'sa_register_sub'.tr,
          pageKey: const ValueKey('register'),
          header: false, // the step bar sits above the heading (Stu1Auth register)
          maxWidth: kAuthCardWide,
          // A child whose parent made the account signs in the first time with the parent's code (WP7, D-1922)
          extras: ParentComponent(
            featureKey: kKidCodeFeature,
            child: KidCodeEntryTile(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KidCodeScreen())),
            ),
          ),
          builder: (context, isWide) => _buildForm(provider),
        );
      },
    );
  }

  Widget _buildForm(MyAuthProvider provider) {
    final c = context.colors;
    // Every verification way the admin allows, and the one currently selected.
    final ways = provider.policyLoaded
        ? verifyWaysForChannels(provider, policyChannels(provider))
        : const <VerifyWay>[];
    final selectedWay = ways.contains(_pickedWay)
        ? _pickedWay
        : (ways.isEmpty ? null : ways.first);
    final gap = SizedBox(height: authGap(context));
    final gate = widget.initialRole == 'parent'; // the parent's pair of columns (Pa2Gate)
    final nameField = IconTextField(
          controller: _fullNameController,
          label: 'full_name'.tr,
          icon: Icons.person_outline_rounded,
          autofillHints: const [AutofillHints.name],
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
        );
    final phoneField = Builder(
          builder: (context) {
            final needsPhone =
                provider.verifyByPhone || (selectedWay?.isPhone ?? false);
            final phoneField = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                WorldPhoneField(
                  controller: _phoneController,
                  onCountry: (k) => _phoneCountry = k.code,
                  label: needsPhone
                      ? 'phone_with_country_code'.tr
                      : 'phone'.tr,
                  required: needsPhone,
                ),
              ],
            );
            // shown whenever a phone way is allowed (required only when the picked way needs it)
            return provider.hasPhoneWays
                ? phoneField
                : ParentComponent(
                    featureKey: 'register.phone',
                    child: phoneField,
                  );
          },
        );
    final passwordField = IconPasswordField(
          controller: _passwordController,
          label: 'password'.tr,
          obscure: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
          onChange: (v) {
            setState(() {});
          },
          onToggle: () =>
              setState(() => _obscurePassword = !_obscurePassword),
        );
    final emailField = AuthEmailField(controller: _emailController, label: 'email'.tr);
    final photo = [
            if (provider.selectedRole?['text'] != 'teacher') ...[
              SignupPhotoField(
                value: _photo,
                initial: _fullNameController.text.trim().isEmpty ? '' : _fullNameController.text.trim().characters.first,
                onPick: () async {
                  final b = await pickSignupPhoto(context);
                  if (b != null && mounted) setState(() => _photo = b);
                },
                onClear: () => setState(() => _photo = null),
              ),
              gap,
            ],
    ];
    final passwordMore = AuthAnimatedSize(
          duration: AppMotion.of(context).base,
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          child: _passwordController.text.isEmpty
              ? const SizedBox(width: double.infinity)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xs),
                    child: ParentComponent(
                      featureKey: 'register.password_strength',
                      child: AuthPasswordStrength(
                        strength: _strength,
                        color: _strengthColor(c),
                        label: _strengthLabel(),
                        title: 'pw_strength_title'.tr,
                      ),
                    ),
                  ),
                  gap,
                  IconPasswordField(
                    controller: _confirmedPasswordController,
                    label: 'auth_confirm_password'.tr,
                    obscure: _obscureConfirm,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    onChange: (v) => setState(() {}),
                    onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  ParentComponent(
                    featureKey: 'register.password_requirements',
                    child: Wrap(
                      spacing: AppSpace.md,
                      children: [
                        AuthRequirement(met: _reqMinLength, label: 'pw_req_min8'.tr),
                        AuthRequirement(met: _reqUppercase, label: 'pw_req_upper'.tr),
                        AuthRequirement(met: _reqDigit, label: 'pw_req_digit'.tr),
                        AuthRequirement(met: _reqMatch, label: 'pw_req_match'.tr),
                      ],
                    ),
                  ),
                ]),
        );
    final dobField = ParentComponent(
              featureKey: 'register.dob',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SectionLabel(label: 'dob'.tr),
                  const SizedBox(height: AppSpace.xxs + AppSpace.hair),
                  AuthDateField(
                    onChange: (picked) => setState(() {
                      selectedDate = picked;
                      _dobController.text = "${selectedDate.toLocal()}".split(
                        ' ',
                      )[0];
                    }),
                    selectedDate: selectedDate,
                    controller: _dobController,
                    label: 'dob'.tr,
                  ),
                ],
              ),
            );
    final dobFirst = _dobRequired(provider), phoneFirst = _phoneFirst(provider, ways);
    final submit = AuthButton(
          loading: provider.isLoadingRegistration,
          label: 'auth_create_my_account'.tr,
          onPressed: _register,
          enabled: _canSubmit,
        );
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (gate) ...[
              Semantics(header: true, child: Text('su_reg_role'.tr, style: gateSection(context))),
              gap,
              _gateRoles(provider),
              gap,
              if (phoneFirst) ...[
                GatePair(first: nameField, second: phoneField),
                gap,
                GatePair(first: emailField, second: passwordField),
              ] else ...[
                GatePair(first: nameField, second: emailField),
                gap,
                passwordField,
              ],
              passwordMore,
              gap,
              // the gate's tiles can switch to a student, whose study step may require the date
              if (dobFirst) ...[dobField, gap],
            ] else ...[
              AuthStepProgress(step: 1, of: _stepsTotal(provider)),
              gap,
              Semantics(header: true, child: Text('sa_register_title'.tr, style: authTitle(context))),
              const SizedBox(height: AppSpace.xxs),
              Text('sa_register_sub'.tr, style: authSubtitle(context)),
              gap,
              // Join with Google: role sheet -> account created -> signed in
              const GoogleAuthSection(joining: true),
              nameField,
              gap,
              emailField,
              gap,
              if (phoneFirst) ...[phoneField, gap],
              if (dobFirst) ...[dobField, gap],
            // Role: only when the page was not opened for one (the join flow asked it first)
            if (widget.initialRole == null) ParentComponent(
              featureKey: 'register.role',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SectionLabel(label: 'auth_i_am'.tr),
                  const SizedBox(height: AppSpace.xs),
                  RolePicker(provider: provider, rolController: _rolController),
                  gap,
                ],
              ),
            ),

              passwordField,
              // the strength, the confirmation and the rules open once a password is being typed
              passwordMore,
            ],
            const SizedBox(height: AppSpace.xxs),

            // the optional details, folded: the way to verify (the next page can still switch it), the phone, the photo
            // (students and parents; a teacher's photo goes with the documents), the date of birth, @username, who invited me
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AuthLink(
                key: const ValueKey('register.more'),
                label: _moreOpen ? 'sa_register_less'.tr : 'sa_register_more'.tr,
                onTap: () => setState(() => _moreOpen = !_moreOpen),
              ),
            ),
            AuthAnimatedSize(
              duration: AppMotion.of(context).base,
              curve: AppMotion.curve,
              alignment: Alignment.topCenter,
              child: !_moreOpen
                  ? const SizedBox(width: double.infinity)
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (ways.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.md),
                          child: VerifyWayPicker(
                            ways: ways,
                            selected: selectedWay,
                            provider: provider,
                            requireAll: provider.requireAll,
                            onChanged: (w) => setState(() => _pickedWay = w),
                          ),
                        ),
                      if (!phoneFirst) ...[phoneField, gap],
                      ...photo,
                      if (!dobFirst) ...[dobField, gap],
                      // @username — optional, checked while typing (kill switch auth.username)
                      ParentComponent(
                        featureKey: kUsernameFeatureKey,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.md),
                          child: UsernameField(
                            controller: _usernameController,
                            error: _usernameError,
                            onStatusChanged: (s) => setState(() => _usernameStatus = s),
                          ),
                        ),
                      ),

                      InvitedByField(controller: _invitedByController),
                    ]),
            ),

            // ── Terms acceptance row ─────────────────────────────────────
            AuthTermsRow(
              accepted: _termsAccepted,
              onReadTap: _openTerms,
              onPrivacyTap: () => openLegalPage(context, privacy: true),
              onCheckChanged: (v) {
                // ticking opens the terms: the tick comes from reading them
                if (v) {
                  _openTerms();
                } else {
                  setState(() => _termsAccepted = false);
                }
              },
            ),
            const SizedBox(height: AppSpace.xs),

            if (gate) ...[
              GateHint(icon: Icons.shield_outlined, text: 'su_reg_approval_hint'.tr),
              gap,
              GateActions(children: [
                submit,
                if (!AppConfig.disableList.contains('google_auth')) const GoogleAuthSection(joining: true, bare: true),
              ]),
            ] else
              submit,
            const SizedBox(height: AppSpace.xxs),

            ParentComponent(
              featureKey: 'register.login_link',
              child: LinkRow(
                message: 'have_account'.tr,
                linkText: 'auth_sign_in'.tr,
                // the register page can be the first route (a reload): popping it left a white page (D-1326)
                onTap: () {
                  final nav = Navigator.of(context);
                  if (nav.canPop()) {
                    nav.pop();
                  } else {
                    nav.pushReplacementNamed('/login');
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The parent's register (Pa2Gate `screen=register`): the gate's bar and hero, the roles as tiles, fields in pairs.
  Widget _gatePage(MyAuthProvider provider) => BasePage(
        key: const ValueKey('register'),
        child: AuthGateLayout(
          barTitle: 'su_reg_bar'.tr,
          kicker: 'su_reg_kicker'.tr,
          title: 'su_reg_hero'.tr,
          subtitle: 'su_reg_hero_sub'.tr,
          actions: const AuthSwitches(onHero: false),
          footer: const LegalLinksRow(),
          body: (context, wide) => _buildForm(provider),
        ),
      );

  Widget _gateRoles(MyAuthProvider provider) {
    final kit = context.colors.kit;
    return GateTiles(columns: 3, children: [
      for (final (i, r) in provider.roles.indexed)
        () {
          final role = '${r['text']}';
          return GateTile(
            key: ValueKey('register.role.$role'),
            compact: true,
            icon: switch (role) {
              'teacher' => Icons.edit_outlined,
              'parent' => Icons.people_outline_rounded,
              _ => Icons.school_outlined,
            },
            tone: switch (role) { 'teacher' => kit.partnerTone, 'parent' => kit.ok, _ => kit.primaryTone },
            title: joinRoleName(role),
            subtitle: 'su_reg_role_$role'.tr,
            selected: provider.selectedRole == r,
            onTap: () => setState(() => provider.selectedRole = provider.roles[i]),
          );
        }(),
    ]);
  }

  /// The steps of this sign-up: the form, the student's study step when it is on, the verification.
  int _stepsTotal(MyAuthProvider p) => _hasStudyStep(p) ? 3 : 2;

  bool _hasStudyStep(MyAuthProvider p) =>
      p.selectedRole?['text'] == 'student' &&
      p.studySettings.signupStep &&
      !AppConfig.disableList.contains(kStudyProfileFeatureKey);

  // ── Password helpers ──────────────────────────────────────────────────────
  bool get _reqMinLength => _passwordController.text.length >= 8;

  bool get _reqUppercase => _passwordController.text.contains(RegExp(r'[A-Z]'));

  bool get _reqDigit => _passwordController.text.contains(RegExp(r'[0-9]'));

  bool get _reqMatch =>
      _passwordController.text.isNotEmpty &&
      _passwordController.text == _confirmedPasswordController.text;

  bool get _canSubmit =>
      _reqMinLength && _reqMatch && _termsAccepted && !_usernameBlocks;

  int get _strength {
    if (_passwordController.text.isEmpty) return 0;
    int s = 0;
    if (_reqMinLength) s++;
    if (_reqUppercase) s++;
    if (_reqDigit) s++;
    if (_passwordController.text.length >= 10) s++;
    return s;
  }

  Color _strengthColor(ThemeConfigProvider c) => switch (_strength) {
    1 => c.danger,
    2 => c.warning,
    3 => c.success,
    4 => c.success,
    _ => c.divider,
  };

  String _strengthLabel() => switch (_strength) {
    1 => 'pw_strength_weak'.tr,
    2 => 'pw_strength_fair'.tr,
    3 => 'pw_strength_strong'.tr,
    4 => 'pw_strength_very_strong'.tr,
    _ => '',
  };
}

// ══════════════════════════════════════════════════════════════════════════════
//  Terms Accept Row  (inside the form) — plain values, pumped by the layout tests
// ══════════════════════════════════════════════════════════════════════════════

class AuthTermsRow extends StatelessWidget {
  const AuthTermsRow({
    super.key,
    required this.accepted,
    required this.onReadTap,
    required this.onCheckChanged,
    this.onPrivacyTap,
  });

  final bool accepted;
  final VoidCallback onReadTap;
  final ValueChanged<bool> onCheckChanged;

  /// "… and the Privacy policy" (D-308): the privacy link after the terms link.
  final VoidCallback? onPrivacyTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final link = appInk(context, AppAreaScope.of(context).ink);
    final text = AppType.label(context).copyWith(fontSize: 13.5, color: c.textDark, height: 1.5);
    final area = AppAreaScope.of(context);
    // plain, no box (`.a1-chk`): the 24 px tick and the sentence
    return Transform.translate(
      offset: Offset(Directionality.of(context) == TextDirection.rtl ? AppSpace.sm : -AppSpace.sm, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Checkbox (48 dp target), named for screen readers
          MergeSemantics(
            child: Semantics(
              label: AppConfig.lang == 'ar' ? 'أوافق على الشروط والأحكام' : 'I agree to the terms and conditions',
              child: SizedBox.square(
                dimension: AppTouch.min,
                child: Transform.scale(
                  scale: 24 / 18, // Material's box is 18: the design's is 24
                  child: Checkbox(
                    value: accepted,
                    onChanged: (v) => onCheckChanged(v ?? false),
                    activeColor: area.a,
                    checkColor: area.btnFg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpace.xxs + AppSpace.hair)),
                    side: BorderSide(color: accepted ? area.a : c.kit.fieldEdge, width: AppBorder.strong),
                  ),
                ),
              ),
            ),
          ),
          // Text + link
          Expanded(
            child: Text.rich(
              TextSpan(
                style: text,
                children: [
                  TextSpan(text: 'terms_agree_prefix'.tr),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    // a link (D-308, like the privacy link): an inline link is exempt from the 48 dp target rule
                    child: Semantics(
                      link: true,
                      child: GestureDetector(
                        onTap: onReadTap,
                        child: Text(
                          'terms_link'.tr,
                          style: text.copyWith(
                            fontWeight: FontWeight.w700,
                            color: link,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onPrivacyTap == null)
                    TextSpan(text: 'terms_agree_suffix'.tr)
                  else ...[
                    TextSpan(text: 'terms_agree_and'.tr),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: Semantics(
                        link: true,
                        child: GestureDetector(
                          onTap: onPrivacyTap,
                          child: Text(
                            'privacy_policy'.tr,
                            style: text.copyWith(
                              fontWeight: FontWeight.w700,
                              color: link,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Terms Bottom Sheet
//  • Fetches sections from AboutTermsProvider
//  • Tracks scroll progress per section
//  • "Accept" button unlocks only after user scrolls to the end
// ══════════════════════════════════════════════════════════════════════════════

class _TermsBottomSheet extends StatefulWidget {
  const _TermsBottomSheet();

  @override
  State<_TermsBottomSheet> createState() => _TermsBottomSheetState();
}

class _TermsBottomSheetState extends State<_TermsBottomSheet> {
  final _scrollCtrl = ScrollController();
  bool _hasReadAll = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFits());
  }

  void _onScroll() {
    if (_hasReadAll) return;
    final pos = _scrollCtrl.position;
    // Consider "read" when within 48 px of the bottom
    if (pos.pixels >= pos.maxScrollExtent - 48) setState(() => _hasReadAll = true);
  }

  /// Terms that fit the sheet are read without a scroll.
  void _checkFits() {
    if (!mounted || _hasReadAll || !_scrollCtrl.hasClients) return;
    if (_scrollCtrl.position.maxScrollExtent <= 48) setState(() => _hasReadAll = true);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AboutTermsProvider>();
    final c = context.colors;
    final screenH = MediaQuery.of(context).size.height;
    final updated = p.terms?.meta?.lastUpdated;
    final wide = gateWide(context);

    return Directionality(
      textDirection: pageDirection,
      // a phone's sheet is as tall as the terms need, a wide panel is full height with the button at its foot
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: wide ? double.infinity : screenH * 0.88),
        child: Column(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          children: [
            // ── Header ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.ml, AppSpace.sm, AppSpace.sm, AppSpace.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('terms_and_conditions'.tr, style: AppType.heading(context, optical: 19, sans: 18)),
                        if ((updated ?? '').isNotEmpty) Text('${'terms_last_updated'.tr}: $updated', style: AppType.meta(context)),
                      ],
                    ),
                  ),
                  AuthSheetClose(onTap: () => Navigator.pop(context, false)),
                ],
              ),
            ),
            Divider(color: c.kit.line, height: AppBorder.hairline, thickness: AppBorder.hairline),

            // ── Content ──────────────────────────────────────────────────
            Flexible(fit: wide ? FlexFit.tight : FlexFit.loose, child: _buildContent(p, c, wide)),

            // ── Bottom bar ───────────────────────────────────────────────
            _BottomBar(
              hasReadAll: _hasReadAll,
              onScrollToEnd: _scrollToEnd,
              onAccept: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(AboutTermsProvider p, ThemeConfigProvider c, bool wide) {
    const h = 1.4; // the waiting states keep a small height of their own on a phone
    // Loading
    if (p.isLoadingTerms) {
      return const Center(heightFactor: h, child: AppLoadingIndicator());
    }
    // Error
    if (p.termsError != null) {
      return Center(
        heightFactor: h,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: AppIconSize.hero, color: c.textLight),
            const SizedBox(height: AppSpace.sm),
            Text(
              p.termsError!,
              style: AppType.body(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.md),
            AppButton.secondary(
              onPressed: () => p.loadTerms(context, forceRefresh: true),
              icon: Icons.refresh_rounded,
              label: 'retry'.tr,
            ),
          ],
        ),
      );
    }
    // Empty
    if (p.terms == null || p.terms!.sections.isEmpty) {
      return Center(
        heightFactor: 3,
        child: Text(
          'terms_empty'.tr,
          style: AppType.body(context),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: !wide,
      controller: _scrollCtrl,
      padding: const EdgeInsets.all(AppSpace.ml),
      itemCount: p.terms!.sections.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.md),
      itemBuilder: (_, i) => i == p.terms!.sections.length
          ? AuthLinks(links: [AuthLink(label: 'su_terms_full'.tr, onTap: () => openLegalPage(context, privacy: false))])
          : _SectionCard(section: p.terms!.sections[i]),
    );
  }

  void _scrollToEnd() {
    _scrollCtrl.animateTo(
      _scrollCtrl.position.maxScrollExtent,
      duration: authReduceMotion(context) ? const Duration(milliseconds: 1) : const Duration(milliseconds: 600),
      curve: AppMotion.emphasized,
    );
  }
}

// ── Section card ──────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.section,
  });

  final TermsSectionModel section;

  // icon resolver
  static IconData _icon(String name) => _iconMap[name] ?? Icons.circle_outlined;
  static const _iconMap = <String, IconData>{
    'gavel': Icons.gavel_rounded,
    'person': Icons.person_outline_rounded,
    'school': Icons.school_outlined,
    'payment': Icons.payment_outlined,
    'shield': Icons.shield_outlined,
    'block': Icons.block_outlined,
    'update': Icons.update_rounded,
    'description': Icons.description_outlined,
    'lock': Icons.lock_outline_rounded,
    'verified': Icons.verified_outlined,
    'help': Icons.help_outline_rounded,
    'info': Icons.info_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final area = AppAreaScope.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppTouch.min - AppSpace.xs,
          height: AppTouch.min - AppSpace.xs,
          decoration: BoxDecoration(color: area.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
          child: Icon(_icon(section.iconName), size: AppIconSize.md, color: area.ink),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(section.title, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.hair),
            Text(section.body, style: AppType.body(context).copyWith(color: context.colors.textMedium, height: 1.7)),
          ]),
        ),
      ],
    );
  }
}

// ── Bottom bar ────────────────────────────────────────────────────────────────

/// "Accept" once the terms were read to their end; "go to the end" before that.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.hasReadAll, required this.onScrollToEnd, required this.onAccept});

  final bool hasReadAll;
  final VoidCallback onScrollToEnd;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.ml, AppSpace.sm, AppSpace.ml, AppSpace.sm + bottom),
      decoration: BoxDecoration(
        color: c.cardBg,
        border: Border(top: BorderSide(color: c.kit.line, width: AppBorder.hairline)),
      ),
      child: hasReadAll
          ? AuthButton(onPressed: onAccept, label: 'su_terms_agree'.tr)
          : AuthGhostButton(onPressed: onScrollToEnd, icon: Icons.keyboard_double_arrow_down_rounded, label: 'terms_jump_to_end'.tr),
    );
  }
}
