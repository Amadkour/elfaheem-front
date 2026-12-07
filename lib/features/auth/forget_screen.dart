import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/auth/verified_screen.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../utils/helpers.dart';
import 'auth_provider.dart';
import 'auth_shell.dart';
import '../../design/app_tokens.dart';
import 'auth_widgets.dart';
import 'username.dart';

class ForgetScreen extends StatefulWidget {
  const ForgetScreen({super.key});

  @override
  State<ForgetScreen> createState() => _ForgetScreenState();
}

class _ForgetScreenState extends State<ForgetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MyAuthProvider>().loadPolicy();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final authProvider = context.read<MyAuthProvider>();
    final success = await authProvider.forgotPassword(
      _emailController.text.trim(),
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            email: _emailController.text.trim(),
            flow: OtpFlowEnum.forget,
            role: 'student',
          ),
        ),
      );
    } else {
      Helpers.showMessage(
        authProvider.errorMessage ?? 'Request failed',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      kicker: 'sa_forgot_kicker'.tr,
      heroTitle: 'sa_forgot_hero'.tr,
      squiggle: 'sa_forgot_squiggle'.tr,
      heroSubtitle: 'su_forgot_hero_sub'.tr,
      glyph: Icons.key_outlined,
      title: 'sa_forgot_title'.tr,
      subtitle: 'sa_forgot_sub'.tr,
      builder: (context, isWide) => _buildForm(),
    );
  }

  Widget _buildForm() {
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Email / phone (+ @username when the admin allows it) ───────
            Builder(
              builder: (context) {
                final a = context.watch<MyAuthProvider>();
                final spec = identifierFieldSpec(
                  email: true,
                  phone: a.loginAllowsPhone || a.verifyByPhone,
                  username: a.loginAllowsUsername,
                );
                return IconTextField(
                  controller: _emailController,
                  label: spec.labelKey.tr,
                  icon: spec.icon.data,
                  keyboard: spec.keyboard,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submit(),
                );
              },
            ),
            SizedBox(height: authGap(context)),

            // ── Send ───────────────────────────────────────────────────────
            AuthButton(
              loading: context.watch<MyAuthProvider>().isLoadingForget,
              label: 's7l_forgot_send'.tr,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpace.xxs),

            // ── Remembered it? Back to sign-in (Stu1Auth forgot); a page opened on its own replaces itself with it ─
            AuthLinks(links: [
              AuthLink(
                label: 'su_forgot_back'.tr,
                onTap: () {
                  final nav = Navigator.of(context);
                  if (nav.canPop()) {
                    nav.pop();
                  } else {
                    nav.pushReplacementNamed('/login');
                  }
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
