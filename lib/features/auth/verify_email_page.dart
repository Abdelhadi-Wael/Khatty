import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import '../../core/widgets/khatty_mascot.dart';
import 'auth_api.dart';
import 'auth_session.dart';

/// Email verification screen (`POST /api/auth/verify-email` + resend).
class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key, this.email, this.initialToken});

  final String? email;
  final String? initialToken;

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  final _formKey = GlobalKey<FormState>();
  late final _tokenController = TextEditingController(
    text: widget.initialToken ?? Uri.base.queryParameters['token'] ?? '',
  );
  bool _submitting = false;
  bool _resending = false;
  String? _error;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    final l = context.l10n;
    try {
      await ref
          .read(authSessionProvider.notifier)
          .verifyEmail(email: widget.email, token: _tokenController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'Email verified! Welcome to Khatty.',
                'تم تأكيد البريد الإلكتروني بنجاح!',
              ),
            ),
          ),
        );
      Navigator.of(context).pop(true);
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = _localizeError(e, l));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _resend() async {
    final email = widget.email?.trim() ?? '';
    if (email.isEmpty || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    final l = context.l10n;
    try {
      await ref
          .read(authSessionProvider.notifier)
          .resendVerification(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'A new verification code has been sent to your email.',
                'تم إرسال رمز تأكيد جديد إلى بريدك الإلكتروني.',
              ),
            ),
          ),
        );
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = _localizeError(e, l));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  String _localizeError(AuthApiException e, L10n l) {
    if (e.isEmailNotConfigured || e.isEmailDeliveryFailed) {
      return l.t(
        'Email sending is currently unavailable. Please configure SMTP or Mailjet credentials in the backend settings.',
        'تعذّر إرسال رسالة البريد الإلكتروني حالياً. يرجى ضبط إعدادات الإرسال (SMTP أو Mailjet) في الـ Backend.',
      );
    }
    if (e.isNetworkError) {
      return l.t(
        'Unable to connect right now. Please check your connection and try again.',
        'تعذّر الاتصال حالياً. يرجى المحاولة مرة أخرى.',
      );
    }
    if (e.isRateLimited) {
      return l.t(
        'Too many attempts. Please wait a few minutes.',
        'تم تجاوز عدد المحاولات. انتظر قليلاً وحاول مجدداً.',
      );
    }
    if (e.statusCode == 400) {
      return l.t(
        'The verification code is invalid or expired.',
        'رمز التأكيد غير صحيح أو منتهي الصلاحية.',
      );
    }
    return l.t(
      'Something went wrong. Please try again.',
      'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final hasEmail = widget.email != null && widget.email!.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('Verify email', 'تأكيد البريد الإلكتروني')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                const Center(
                  child: QalloumMascot(pose: QalloumPose.wave, height: 100),
                ),
                const SizedBox(height: 12),
                Text(
                  l.t('Check your inbox', 'تحقّق من بريدك الإلكتروني'),
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                    color: KhattyColors.childInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasEmail
                      ? l.t(
                          'We sent a 6-digit verification code to ${widget.email}. Enter the code below to activate your account.',
                          'أرسلنا رمز تأكيد مكوناً من ٦ أرقام إلى ${widget.email}. أدخل الرمز أدناه لتفعيل حسابك.',
                        )
                      : l.t(
                          'Enter the 6-digit verification code from your email to activate your account.',
                          'أدخل رمز التأكيد المرسل إلى بريدك الإلكتروني لتفعيل حسابك.',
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
                          key: const Key('verify-token-input'),
                          controller: _tokenController,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l.t('Verification code', 'رمز التأكيد'),
                            hintText: '123456',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return l.t(
                                'Please enter the verification code',
                                'من فضلك أدخل رمز التأكيد',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          key: const Key('verify-submit'),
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
                              : Text(l.t('Verify account', 'تأكيد الحساب')),
                        ),
                        if (hasEmail) ...[
                          const SizedBox(height: 8),
                          Center(
                            child: TextButton(
                              key: const Key('verify-resend'),
                              onPressed: _resending ? null : _resend,
                              child: Text(
                                _resending
                                    ? l.t('Sending...', 'جاري الإرسال...')
                                    : l.t(
                                        'Resend verification code',
                                        'إعادة إرسال رمز التأكيد',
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
          ),
        ),
      ),
    );
  }
}
