import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lokal_kita_banner.dart';
import '../../../core/widgets/lokal_kita_text_field.dart';
import '../state/demo_session.dart';
import '../validators/login_form_validator.dart';

/// Layar Masuk Konsumen (Customer Mobile / 02 · Masuk).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _hasSubmitted = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  void _handleSubmit() {
    if (!_hasSubmitted) {
      setState(() {
        _hasSubmitted = true;
      });
    }

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    FocusScope.of(context).unfocus();
    DemoSession.start(email: _emailController.text.trim());
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.home,
      (_) => false,
    );
  }

  void _handleRegisterTap() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final navigator = Navigator.of(context);
    final openedFrom = ModalRoute.of(context)?.settings.arguments;

    if (openedFrom == AppRoutes.register && navigator.canPop()) {
      navigator.pop();
      return;
    }

    navigator.pushNamed(
      AppRoutes.register,
      arguments: AppRoutes.login,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.lightSystemUiOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: SingleChildScrollView(
            key: const Key('login_scroll_view'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LokalKitaBanner(),
                    const SizedBox(height: 18),
                    _buildFormCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Form(
        key: _formKey,
        autovalidateMode: _hasSubmitted
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masuk Konsumen',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.35,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Katalog UMKM Kota Padang',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 20),
              LokalKitaTextField(
                fieldKey: const Key('login_email_field'),
                label: 'Email',
                hintText: 'nadia@unand.ac.id',
                prefixIcon: Icons.mail_outline_rounded,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: LoginFormValidator.validateEmail,
              ),
              const SizedBox(height: 16),
              LokalKitaTextField(
                fieldKey: const Key('login_password_field'),
                label: 'Kata Sandi',
                hintText: '•••••••••••',
                prefixIcon: Icons.lock_outline_rounded,
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: LoginFormValidator.validatePassword,
                onFieldSubmitted: (_) => _handleSubmit(),
                suffixIcon: IconButton(
                  key: const Key('login_toggle_password_visibility'),
                  onPressed: _togglePasswordVisibility,
                  tooltip: _obscurePassword
                      ? 'Tampilkan kata sandi'
                      : 'Sembunyikan kata sandi',
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppColors.iconMuted,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                key: const Key('login_submit_button'),
                onPressed: _handleSubmit,
                child: const Text('Masuk'),
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 14),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Belum punya akun? ',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    InkWell(
                      key: const Key('login_register_link'),
                      onTap: _handleRegisterTap,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          'Daftar',
                          style: TextStyle(
                            color: AppColors.brandGreen,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
