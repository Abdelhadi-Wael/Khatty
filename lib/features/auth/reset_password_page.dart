import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import 'auth_api.dart';
import 'auth_session.dart';

/// Reset password screen (`POST /api/auth/reset-password`).
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key, this.email, this.initialToken});

  final String? email;
  final String? initialToken;

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  late final _tokenController = TextEditingController(
    text: widget.initialToken ?? Uri.base.queryParameters['token'] ?? '',
  );
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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
          .resetPassword(
            email: widget.email,
            token: _tokenController.text,
            newPassword: _passwordController.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'Password updated! You can now log in.',
                'تم تغيير كلمة المرور بنجاح! يمكنك تسجيل الدخول الآن.',
              ),
            ),
          ),
        );
      Navigator.of(context).pop(true);
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.isNetworkError) {
          _error = l.t(
            'Unable to connect right now. Please check your connection and try again.',
            'تعذّر الاتصال حالياً. يرجى المحاولة مرة أخرى.',
          );
        } else if (e.isRateLimited) {
          _error = l.t(
            'Too many attempts. Please wait a few minutes.',
            'تم تجاوز عدد المحاولات. انتظر قليلاً وحاول مجدداً.',
          );
        } else if (e.statusCode == 400) {
          _error = l.t(
            'The reset code is invalid or expired.',
            'رمز الاستعادة غير صحيح أو منتهي الصلاحية.',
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
      appBar: AppBar(title: Text(l.t('New password', 'تعيين كلمة مرور جديدة'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                if (widget.email != null && widget.email!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: KhattyColors.successSoft,
                      borderRadius: BorderRadius.circular(KhattyRadii.card),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.mark_email_read_outlined,
                          color: KhattyColors.success,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l.t(
                              'If ${widget.email} is registered, a 6-digit reset code was sent (valid for 1 hour).',
                              'إذا كان البريد ${widget.email} مسجلاً، فقد أرسلنا رمز استعادة مكوناً من ٦ أرقام (صالح لمدة ساعة).',
                            ),
                            style: text.bodySmall?.copyWith(
                              color: KhattyColors.childInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.t('Choose a new password', 'اختر كلمة مرور جديدة'),
                          style: text.titleLarge?.copyWith(
                            color: KhattyColors.childInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.t(
                            'Enter the 6-digit reset code from your email, then set your new password.',
                            'أدخل رمز الاستعادة المرسل إلى بريدك الإلكتروني، ثم أدخل كلمة المرور الجديدة.',
                          ),
                          style: text.bodyMedium?.copyWith(
                            color: KhattyColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 18),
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
                          key: const Key('reset-token-input'),
                          controller: _tokenController,
                          textInputAction: TextInputAction.next,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l.t('Reset code', 'رمز الاستعادة'),
                            hintText: '123456',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return l.t(
                                'Please enter the reset code',
                                'من فضلك أدخل رمز الاستعادة',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const Key('reset-password-input'),
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l.t(
                              'New password',
                              'كلمة المرور الجديدة',
                            ),
                            hintText: '••••••••',
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.length < 6) {
                              return l.t(
                                'Password must be at least 6 characters',
                                'كلمة المرور يجب أن تكون ٦ أحرف على الأقل',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const Key('reset-confirm-input'),
                          controller: _confirmController,
                          obscureText: _obscureConfirm,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: l.t(
                              'Confirm new password',
                              'تأكيد كلمة المرور الجديدة',
                            ),
                            hintText: '••••••••',
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscureConfirm = !_obscureConfirm,
                              ),
                              icon: Icon(
                                _obscureConfirm
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) {
                            if (v != _passwordController.text) {
                              return l.t(
                                'Passwords do not match',
                                'كلمتا المرور غير متطابقتين',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 22),
                        FilledButton(
                          key: const Key('reset-submit'),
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
                                  l.t('Reset password', 'تحديث كلمة المرور'),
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
