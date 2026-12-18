import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/app_services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lokal_kita_banner.dart';
import '../../../core/widgets/lokal_kita_text_field.dart';
import '../validators/register_form_validator.dart';

/// Layar Daftar Akun Konsumen (Customer Mobile / 01 · Daftar).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _hasSubmitted = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  void _toggleConfirmPasswordVisibility() {
    setState(() {
      _obscureConfirmPassword = !_obscureConfirmPassword;
    });
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) {
      return;
    }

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

    final services = AppServices.instance;
    if (services.isDemo || services.authRepository == null) {
      _showFeedbackSnackBar(
        message: 'Form valid. Pendaftaran belum terhubung ke server.',
        backgroundColor: AppColors.primaryButton,
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await services.authRepository!.register(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) {
        return;
      }

      _showFeedbackSnackBar(
        message: result.message,
        backgroundColor: AppColors.primaryButton,
      );

      final navigator = Navigator.of(context);
      final openedFrom = ModalRoute.of(context)?.settings.arguments;
      if (openedFrom == AppRoutes.login && navigator.canPop()) {
        navigator.pop();
      } else {
        navigator.pushReplacementNamed(AppRoutes.login);
      }
    } on ApiException catch (err) {
      if (!mounted) {
        return;
      }
      final detailMsg = err.fieldMessage('email') ??
          err.fieldMessage('password') ??
          err.fieldMessage('fullName') ??
          err.message;
      _showFeedbackSnackBar(
        message: detailMsg,
        backgroundColor: AppColors.error,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showFeedbackSnackBar(
        message: 'Terjadi kesalahan saat mendaftarkan akun. Silakan coba lagi.',
        backgroundColor: AppColors.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _handleLoginTap() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final navigator = Navigator.of(context);
    final openedFrom = ModalRoute.of(context)?.settings.arguments;

    if (openedFrom == AppRoutes.login && navigator.canPop()) {
      navigator.pop();
      return;
    }

    navigator.pushNamed(
      AppRoutes.login,
      arguments: AppRoutes.register,
    );
  }

  void _showFeedbackSnackBar({
    required String message,
    required Color backgroundColor,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: backgroundColor,
        ),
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
            key: const Key('register_scroll_view'),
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
                'Daftar Akun Konsumen',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.35,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 20),
              LokalKitaTextField(
                fieldKey: const Key('register_full_name_field'),
                label: 'Nama Lengkap',
                hintText: 'Contoh: Nadia Putri',
                prefixIcon: Icons.person_outline_rounded,
                controller: _fullNameController,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: RegisterFormValidator.validateFullName,
              ),
              const SizedBox(height: 16),
              LokalKitaTextField(
                fieldKey: const Key('register_email_field'),
                label: 'Email',
                hintText: 'nama@email.com',
                prefixIcon: Icons.mail_outline_rounded,
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: RegisterFormValidator.validateEmail,
              ),
              const SizedBox(height: 16),
              LokalKitaTextField(
                fieldKey: const Key('register_password_field'),
                label: 'Kata Sandi',
                hintText: 'Minimal 8 karakter',
                prefixIcon: Icons.lock_outline_rounded,
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: RegisterFormValidator.validatePassword,
                onChanged: (_) {
                  if (_hasSubmitted &&
                      _confirmPasswordController.text.isNotEmpty) {
                    _formKey.currentState?.validate();
                  }
                },
                suffixIcon: IconButton(
                  key: const Key('toggle_password_visibility'),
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
              const SizedBox(height: 16),
              LokalKitaTextField(
                fieldKey: const Key('register_confirm_password_field'),
                label: 'Konfirmasi Kata Sandi',
                hintText: 'Ulangi kata sandi',
                prefixIcon: Icons.lock_outline_rounded,
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                validator: (value) =>
                    RegisterFormValidator.validateConfirmPassword(
                  value,
                  _passwordController.text,
                ),
                onFieldSubmitted: (_) => _handleSubmit(),
                suffixIcon: IconButton(
                  key: const Key('toggle_confirm_password_visibility'),
                  onPressed: _toggleConfirmPasswordVisibility,
                  tooltip: _obscureConfirmPassword
                      ? 'Tampilkan konfirmasi kata sandi'
                      : 'Sembunyikan konfirmasi kata sandi',
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppColors.iconMuted,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                key: const Key('register_submit_button'),
                onPressed: _isSubmitting ? null : _handleSubmit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Daftar Sekarang'),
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
                      'Sudah punya akun? ',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    InkWell(
                      key: const Key('register_login_link'),
                      onTap: _handleLoginTap,
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          'Masuk',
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
