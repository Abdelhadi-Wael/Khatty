import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import '../../core/widgets/khatty_mascot.dart';
import 'auth_api.dart';
import 'auth_session.dart';
import 'forgot_password_page.dart';
import 'verify_email_page.dart';

/// Active tab inside [AuthPage].
enum AuthTab { login, register }

enum _AuthRole { parent, specialist }

/// Parent login/sign-up + Specialist Web Portal screen wired to the Khatty
/// Express/MongoDB backend (`/api/auth/*`).
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({
    super.key,
    this.initialTab = AuthTab.login,
    this.onLogin,
    this.onRegister,
    this.onBack,
  });

  final AuthTab initialTab;
  final VoidCallback? onLogin;
  final VoidCallback? onRegister;
  final VoidCallback? onBack;

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  _AuthRole _role = _AuthRole.parent;
  late AuthTab _tab = widget.initialTab;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  bool _submittedOnce = false;
  String? _errorMessage;
  bool _showVerifyShortcut = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _switchTab(AuthTab tab) {
    if (_tab == tab) return;
    _formKey.currentState?.reset();
    setState(() {
      _tab = tab;
      _submittedOnce = false;
      _errorMessage = null;
      _showVerifyShortcut = false;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submittedOnce = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _showVerifyShortcut = false;
    });

    final l = context.l10n;
    final auth = ref.read(authSessionProvider.notifier);

    try {
      if (_tab == AuthTab.login) {
        await auth.login(
          email: _emailController.text,
          password: _passwordController.text,
        );
        if (!mounted) return;
        _completeAuth(isNewRegistration: false);
      } else {
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        await auth.register(
          username: _nameController.text,
          email: email,
          password: password,
        );
        if (!mounted) return;

        final verified = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => VerifyEmailPage(email: email),
          ),
        );
        if (!mounted) return;

        if (verified == true) {
          await auth.login(email: email, password: password);
          if (!mounted) return;
          _completeAuth(isNewRegistration: true);
        } else {
          setState(() => _tab = AuthTab.login);
        }
      }
    } on AuthApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _localizeAuthError(e, l);
        _showVerifyShortcut = e.isUnverified;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _localizeAuthError(AuthApiException e, L10n l) {
    if (e.isEmailNotConfigured || e.isEmailDeliveryFailed) {
      return l.t(
        'Email sending is currently unavailable. Please configure SMTP or Mailjet credentials in the backend settings.',
        'تعذّر إرسال رسالة البريد الإلكتروني حالياً. يرجى ضبط إعدادات الإرسال (SMTP أو Mailjet) في الـ Backend.',
      );
    }
    if (e.isNetworkError) {
      return l.t(
        'Unable to connect right now. Please check your connection and try again.',
        'تعذّر الاتصال بالخادم حالياً. تأكد من اتصالك وتشغيل الخادم ثم حاول مرة أخرى.',
      );
    }
    if (e.isRateLimited) {
      return l.t(
        'Too many attempts. Please wait a few minutes and try again.',
        'تم تجاوز عدد المحاولات المسموح بها. انتظر قليلاً وحاول مجدداً.',
      );
    }
    if (e.isUnverified) {
      return l.t(
        'Please verify your email address before logging in.',
        'يرجى تأكيد بريدك الإلكتروني أولاً قبل تسجيل الدخول.',
      );
    }
    if (e.statusCode == 401) {
      return l.t(
        'Invalid email or password.',
        'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
      );
    }
    if (e.statusCode == 400 && _tab == AuthTab.register) {
      return l.t(
        'An account with this email already exists or the details are invalid.',
        'هذا البريد الإلكتروني مسجّل بالفعل أو البيانات المدخلة غير صالحة.',
      );
    }
    return l.t(
      'Something went wrong. Please try again.',
      'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
    );
  }

  void _completeAuth({required bool isNewRegistration}) {
    if (isNewRegistration && widget.onRegister != null) {
      widget.onRegister!();
      return;
    }
    if (!isNewRegistration && widget.onLogin != null) {
      widget.onLogin!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  Future<void> _openVerifyEmail() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => VerifyEmailPage(email: _emailController.text.trim()),
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _errorMessage = null;
        _showVerifyShortcut = false;
      });
    }
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ForgotPasswordPage(initialEmail: _emailController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.of(context).size.width;
    final subtitle = _role == _AuthRole.specialist || _tab == AuthTab.login
        ? l.t(
            'Welcome back! Sign in to continue',
            'أهلاً بك! سجّل الدخول للمتابعة',
          )
        : l.t(
            'Welcome! Create an account to begin',
            'أهلاً بك! أنشئ حسابك للمتابعة',
          );

    return Scaffold(
      backgroundColor: KhattyColors.creamBg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -width * 0.24,
            left: -width * 0.18,
            child: IgnorePointer(
              child: Container(
                width: width * 0.56,
                height: width * 0.56,
                decoration: BoxDecoration(
                  color: KhattyColors.pastelPeach.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Positioned(
            top: -width * 0.22,
            right: -width * 0.18,
            child: IgnorePointer(
              child: Container(
                width: width * 0.50,
                height: width * 0.50,
                decoration: BoxDecoration(
                  color: KhattyColors.pastelSky.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (widget.onBack != null)
                          IconButton(
                            key: const Key('auth-back'),
                            onPressed: widget.onBack,
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: l.back,
                          )
                        else if (Navigator.of(context).canPop())
                          IconButton(
                            key: const Key('auth-back'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: l.back,
                          )
                        else
                          const SizedBox(width: 48),
                        const LanguageToggleButton(),
                      ],
                    ),
                    const Center(
                      child: QalloumMascot(pose: QalloumPose.wave, height: 108),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.appName,
                      textAlign: TextAlign.center,
                      style: text.headlineLarge?.copyWith(
                        fontSize: 38,
                        color: KhattyColors.primaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(
                        color: KhattyColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Role Selector: Parent vs Specialist
                    Row(
                      children: [
                        Expanded(
                          child: _RoleCard(
                            key: const Key('role-parent'),
                            label: l.t("I'm a parent", 'أنا ولي أمر'),
                            icon: Icons.waving_hand_outlined,
                            background: KhattyColors.successSoft,
                            accent: KhattyColors.success,
                            selected: _role == _AuthRole.parent,
                            onTap: () =>
                                setState(() => _role = _AuthRole.parent),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _RoleCard(
                            key: const Key('role-specialist'),
                            label: l.t("I'm a specialist", 'أنا أخصائي'),
                            icon: Icons.groups_outlined,
                            background: KhattyColors.pastelLavender,
                            accent: KhattyColors.pastelLavenderStrong,
                            selected: _role == _AuthRole.specialist,
                            onTap: () =>
                                setState(() => _role = _AuthRole.specialist),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    AnimatedSwitcher(
                      duration: KhattyMotion.normal,
                      child: _role == _AuthRole.specialist
                          ? const _SpecialistPortalCard(
                              key: ValueKey('specialist'),
                            )
                          : _buildParentForm(context, l, text),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParentForm(BuildContext context, L10n l, TextTheme text) {
    final isRegister = _tab == AuthTab.register;
    return Form(
      key: _formKey,
      autovalidateMode: _submittedOnce
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        key: const ValueKey('parent'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 50,
            decoration: BoxDecoration(
              color: KhattyColors.surfaceCard,
              borderRadius: BorderRadius.circular(KhattyRadii.childButton),
              border: Border.all(color: KhattyColors.surfaceBorder),
              boxShadow: const [
                BoxShadow(
                  color: KhattyColors.cardShadow,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TabPillButton(
                    key: const Key('auth-tab-register'),
                    label: l.t('Sign up', 'إنشاء حساب'),
                    selected: isRegister,
                    onTap: () => _switchTab(AuthTab.register),
                  ),
                ),
                Expanded(
                  child: _TabPillButton(
                    key: const Key('auth-tab-login'),
                    label: l.t('Log in', 'تسجيل الدخول'),
                    selected: !isRegister,
                    onTap: () => _switchTab(AuthTab.login),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_errorMessage != null) ...[
            Container(
              key: const Key('auth-error-banner'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: KhattyColors.riskHighSoft,
                borderRadius: BorderRadius.circular(KhattyRadii.card),
                border: Border.all(
                  color: KhattyColors.riskHigh.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 20,
                        color: KhattyColors.riskHigh,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: text.bodyMedium?.copyWith(
                            color: KhattyColors.riskHigh,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showVerifyShortcut) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: const Key('auth-verify-shortcut'),
                        onPressed: _openVerifyEmail,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 34),
                        ),
                        child: Text(
                          l.t('Verify email now', 'تأكيد البريد الإلكتروني'),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (isRegister) ...[
            TextFormField(
              key: const Key('auth-name'),
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l.t('Your name', 'الاسم'),
                hintText: l.t('e.g. Sara Ahmed', 'مثال: سارة أحمد'),
              ),
              validator: (v) {
                if (v == null || v.trim().length < 2) {
                  return l.t(
                    'Please enter your name (at least 2 characters)',
                    'من فضلك أدخل الاسم (حرفان على الأقل)',
                  );
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
          ],

          TextFormField(
            key: const Key('auth-email'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l.t('Email address', 'البريد الإلكتروني'),
              hintText: 'name@example.com',
            ),
            validator: (v) {
              final s = v?.trim() ?? '';
              final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s);
              if (!valid) {
                return l.t(
                  'Enter a valid email address',
                  'من فضلك أدخل بريداً إلكترونياً صحيحاً',
                );
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          TextFormField(
            key: const Key('auth-password'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: isRegister
                ? TextInputAction.next
                : TextInputAction.done,
            onFieldSubmitted: isRegister ? null : (_) => _submit(),
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l.t('Password', 'كلمة المرور'),
              hintText: '••••••••',
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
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

          if (isRegister) ...[
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('auth-confirm-password'),
              controller: _confirmController,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l.t('Confirm password', 'تأكيد كلمة المرور'),
                hintText: '••••••••',
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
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
          ],

          const SizedBox(height: 22),
          FilledButton(
            key: const Key('auth-submit'),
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
                    isRegister
                        ? l.t('Create account', 'إنشاء حساب')
                        : l.t('Log in', 'تسجيل الدخول'),
                  ),
          ),

          if (!isRegister) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const Key('auth-forgot-password'),
                onPressed: _openForgotPassword,
                child: Text(
                  l.t('Forgot password?', 'نسيت كلمة المرور؟'),
                  style: text.labelLarge?.copyWith(
                    color: KhattyColors.primaryDark,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: KhattyMotion.fast,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? accent : Colors.transparent,
              width: 2.2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: KhattyColors.childInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabPillButton extends StatelessWidget {
  const _TabPillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: KhattyMotion.fast,
        decoration: BoxDecoration(
          color: selected ? KhattyColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(KhattyRadii.childButton),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: KhattyTheme.fontFamily,
            fontSize: 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : KhattyColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _SpecialistPortalCard extends StatelessWidget {
  const _SpecialistPortalCard({super.key});

  static const _url = 'dysgraphia.app/pro';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    return KhattyPastelCard(
      background: KhattyColors.surfaceCard,
      borderColor: KhattyColors.surfaceBorder,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.t(
              'Specialist dashboard is on the web',
              'لوحة الأخصائي متاحة على الويب',
            ),
            style: text.titleMedium?.copyWith(
              color: KhattyColors.childInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l.t(
              'Open this link on your computer and sign in with your specialist account. The mobile app is built for parents and children.',
              'افتح الرابط من حاسوبك وسجّل الدخول بحساب الأخصائي. التطبيق مخصّص للأهل والأطفال.',
            ),
            style: text.bodyMedium?.copyWith(color: KhattyColors.textMuted),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: KhattyColors.pastelLavender,
                        borderRadius: BorderRadius.circular(
                          KhattyRadii.childButton,
                        ),
                      ),
                      child: const Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _url,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: KhattyTheme.fontFamily,
                            color: KhattyColors.pastelLavenderStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(text: 'https://$_url'),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                l.t('Link copied', 'تم نسخ الرابط بنجاح'),
                              ),
                            ),
                          );
                      },
                      child: Text(l.t('Copy link', 'نسخ الرابط')),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 96,
                height: 96,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: KhattyColors.surfaceCard,
                  borderRadius: BorderRadius.circular(KhattyRadii.card),
                  border: Border.all(color: KhattyColors.surfaceBorder),
                ),
                child: const CustomPaint(painter: _QrGridPainter()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QrGridPainter extends CustomPainter {
  const _QrGridPainter();

  static const _grid = [
    [1, 1, 0, 1, 0, 1, 0, 0, 0],
    [0, 1, 0, 1, 0, 1, 0, 1, 0],
    [0, 1, 0, 0, 1, 0, 1, 1, 0],
    [0, 1, 0, 1, 0, 1, 0, 1, 0],
    [1, 1, 0, 1, 0, 0, 1, 0, 0],
    [1, 0, 1, 0, 1, 0, 0, 1, 0],
    [0, 0, 1, 0, 1, 1, 0, 1, 0],
    [0, 1, 0, 0, 1, 0, 1, 0, 0],
    [0, 1, 0, 1, 0, 1, 0, 0, 0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / _grid[0].length;
    final ch = size.height / _grid.length;
    final paint = Paint()..color = KhattyColors.childInk;
    for (var r = 0; r < _grid.length; r++) {
      for (var c = 0; c < _grid[r].length; c++) {
        if (_grid[r][c] == 1) {
          canvas.drawRect(
            Rect.fromLTWH(c * cw, r * ch, cw + 0.3, ch + 0.3),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrGridPainter oldDelegate) => false;
}
