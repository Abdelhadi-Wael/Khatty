import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import '../../core/widgets/khatty_mascot.dart';
import 'auth_api.dart';
import 'auth_session.dart';
import 'reset_password_page.dart';

/// Clean single-step Forgot Password screen (`POST /api/auth/forgot-password`).
/// Navigates directly to [ResetPasswordPage] after sending the reset link.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    final l = context.l10n;
    final email = _emailController.text.trim();
    try {
      await ref.read(authSessionProvider.notifier).forgotPassword(email: email);
      if (!mounted) return;
      final resetOk = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => ResetPasswordPage(email: email),
        ),
      );
      if (resetOk == true && mounted) {
        Navigator.of(context).pop(true);
      }
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.isNetworkError) {
          _error = l.t(
            'Unable to connect right now. Please check your internet connection and try again.',
            'تعذّر الاتصال بالإنترنت حالياً. يرجى المحاولة مرة أخرى.',
          );
        } else if (e.isRateLimited) {
          _error = l.t(
            'Too many attempts. Please wait a few minutes.',
            'تم تجاوز عدد المحاولات. انتظر قليلاً وحاول مجدداً.',
          );
        } else {
          _error = l.t(
            'Something went wrong. Please try again.',
            'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
          );
        }
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('Forgot password', 'استعادة كلمة المرور')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                const Center(
                  child: QalloumMascot(pose: QalloumPose.idle, height: 96),
                ),
                const SizedBox(height: 12),
                Text(
                  l.t('Forgot your password?', 'نسيت كلمة المرور؟'),
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                    color: KhattyColors.childInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l.t(
                    'Enter your registered email and we will send you a reset code.',
                    'أدخل بريدك الإلكتروني المسجّل وسنرسل لك رمز إعادة التعيين.',
                  ),
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: KhattyColors.textMuted,
                  ),
                ),
                const SizedBox(height: 20),
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: KhattyColors.riskHighSoft,
                              borderRadius: BorderRadius.circular(
                                KhattyRadii.clinical,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 20,
                                  color: KhattyColors.riskHigh,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: text.bodyMedium?.copyWith(
                                      color: KhattyColors.riskHigh,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          key: const Key('forgot-email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l.t(
                              'Email address',
                              'البريد الإلكتروني',
                            ),
                            hintText: 'name@example.com',
                          ),
                          validator: (v) {
                            final s = v?.trim() ?? '';
                            final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(s);
                            if (!valid) {
                              return l.t(
                                'Enter a valid email address',
                                'من فضلك أدخل بريداً إلكترونياً صحيحاً',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          key: const Key('forgot-submit'),
                          onPressed: _submitting ? null : _submit,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  l.t('Send reset code', 'إرسال رمز الاستعادة'),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
