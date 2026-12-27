import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/i18n/app_language.dart';
import '../../core/i18n/l10n.dart';
import '../../core/models/profile.dart';
import '../../core/state/app_data.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_chrome.dart';
import '../../core/widgets/khatty_components.dart';
import '../assessment/assessment_report_page.dart';
import '../assessment/initial_assessment_page.dart';
import '../auth/auth_page.dart';
import '../auth/auth_session.dart';
import '../dev/dev_tools_page.dart';
import '../onboarding/consent_page.dart';
import '../profiles/profile_avatar.dart';
import '../profiles/profile_form_page.dart';

/// Parent Settings tab: profile management, audio, privacy, and app info.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({
    super.key,
    this.onSwitchToChild,
    this.showDevTools = kDebugMode,
  });

  final VoidCallback? onSwitchToChild;

  /// Exposes [DevToolsPage]. Defaults to [kDebugMode] so release builds
  /// never ship developer shortcuts to end users.
  final bool showDevTools;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appDataProvider).value;
    final p = data?.current;
    if (data == null || p == null) {
      return const SizedBox.shrink(); // switching away
    }
    final l = context.l10n;
    void push(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      appBar: onSwitchToChild == null
          ? AppBar(title: Text(l.t('Me', 'ملفي')))
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                if (onSwitchToChild != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: KhattyParentHeader(
                      title: l.navSettings,
                      onSwitchToChild: onSwitchToChild!,
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      KhattyPastelCard(
                        background: KhattyColors.amberSoft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: ProfileAvatar(avatar: p.avatar, size: 52),
                          title: Text(
                            p.name,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(color: KhattyColors.childInk),
                          ),
                          subtitle: Text(
                            '${p.hand == Hand.left ? l.leftHanded : l.rightHanded}'
                            ' · ${p.language.nativeLabel}'
                            '${p.researchCode != null ? ' · ${l.t('Code', 'رمز')} ${p.researchCode}' : ''}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      KhattyPastelCard(
                        background: KhattyColors.surfaceCard,
                        borderColor: KhattyColors.surfaceBorder,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.edit_outlined),
                              title: Text(l.t('Edit profile', 'تعديل الملف')),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => push(ProfileFormPage(profile: p)),
                            ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.language_rounded),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      l.languageLabel,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyLarge,
                                    ),
                                  ),
                                  SegmentedButton<AppLanguage>(
                                    key: const Key('settings-language'),
                                    showSelectedIcon: false,
                                    segments: [
                                      for (final lang in AppLanguage.values)
                                        ButtonSegment(
                                          value: lang,
                                          label: Text(lang.nativeLabel),
                                        ),
                                    ],
                                    selected: {p.language},
                                    onSelectionChanged: (s) {
                                      final next = s.single;
                                      ref
                                          .read(appLanguageProvider.notifier)
                                          .set(next);
                                      ref
                                          .read(appDataProvider.notifier)
                                          .updateProfile(
                                            p.copyWith(language: next),
                                          );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              key: const Key('me-read-aloud'),
                              secondary: const Icon(
                                Icons.record_voice_over_outlined,
                              ),
                              title: Text(
                                l.t(
                                  'Read instructions aloud',
                                  'قراءة التعليمات بصوت عالٍ',
                                ),
                              ),
                              value: p.readAloud,
                              onChanged: (v) => ref
                                  .read(appDataProvider.notifier)
                                  .updateProfile(p.copyWith(readAloud: v)),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              key: const Key('me-sounds'),
                              secondary: const Icon(Icons.music_note_outlined),
                              title: Text(l.t('Sounds', 'الأصوات')),
                              value: p.sounds,
                              onChanged: (v) => ref
                                  .read(appDataProvider.notifier)
                                  .updateProfile(p.copyWith(sounds: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      KhattyPastelCard(
                        background: KhattyColors.surfaceCard,
                        borderColor: KhattyColors.surfaceBorder,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            ListTile(
                              key: const Key('settings-switch-or-add'),
                              leading: const Icon(
                                Icons.switch_account_outlined,
                              ),
                              title: Text(
                                l.t(
                                  'Switch or add learner',
                                  'تبديل أو إضافة متعلم',
                                ),
                              ),
                              subtitle: Text(
                                l.t(
                                  'Switch child, add new, or delete a profile',
                                  'التبديل بين الأطفال أو إضافة أو حذف ملف',
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () {
                                Navigator.of(context)
                                    .popUntil((r) => r.isFirst);
                                ref.read(appDataProvider.notifier).select(null);
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              key: const Key('settings-initial-assessment'),
                              leading: const Icon(Icons.assignment_outlined),
                              title: Text(
                                l.t('Initial assessment', 'التقييم الأولي'),
                              ),
                              subtitle: p.assessment.isSubmitted
                                  ? Text(
                                      l.t(
                                        'Completed · Tap to view report',
                                        'مكتمل · التقرير جاهز',
                                      ),
                                    )
                                  : p.assessment.completedSteps > 0
                                  ? Text(
                                      l.t(
                                        '${p.assessment.completedSteps} of 4 completed',
                                        'مكتمل ${p.assessment.completedSteps} من ٤',
                                      ),
                                    )
                                  : null,
                              trailing: p.assessment.isSubmitted
                                  ? FilledButton.tonal(
                                      key: const Key(
                                        'settings-view-assessment-report',
                                      ),
                                      onPressed: () => push(
                                        AssessmentReportPage(profile: p),
                                      ),
                                      child: Text(
                                        l.t('View report', 'عرض التقرير'),
                                      ),
                                    )
                                  : const Icon(Icons.chevron_right_rounded),
                              onTap: () => push(
                                p.assessment.isSubmitted
                                    ? AssessmentReportPage(profile: p)
                                    : InitialAssessmentPage(profile: p),
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              key: const Key('settings-account-auth'),
                              leading: const Icon(
                                Icons.account_circle_outlined,
                              ),
                              title: Text(
                                ref.watch(authSessionProvider).isAuthenticated
                                    ? ref
                                          .watch(authSessionProvider)
                                          .user!
                                          .username
                                    : l.t(
                                        'Account & sign in',
                                        'الحساب وتسجيل الدخول',
                                      ),
                              ),
                              subtitle:
                                  ref.watch(authSessionProvider).isAuthenticated
                                  ? Text(
                                      ref
                                          .watch(authSessionProvider)
                                          .user!
                                          .email,
                                    )
                                  : null,
                              trailing:
                                  ref.watch(authSessionProvider).isAuthenticated
                                  ? TextButton(
                                      key: const Key('settings-logout'),
                                      onPressed: () async {
                                        await ref
                                            .read(authSessionProvider.notifier)
                                            .logout();
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  l.t(
                                                    'Logged out.',
                                                    'تم تسجيل الخروج.',
                                                  ),
                                                ),
                                              ),
                                            );
                                      },
                                      child: Text(
                                        l.t('Log out', 'تسجيل الخروج'),
                                        style: const TextStyle(
                                          color: KhattyColors.riskHigh,
                                        ),
                                      ),
                                    )
                                  : const Icon(Icons.chevron_right_rounded),
                              onTap:
                                  ref.watch(authSessionProvider).isAuthenticated
                                  ? null
                                  : () => push(const AuthPage()),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      KhattyPastelCard(
                        background: KhattyColors.surfaceCard,
                        borderColor: KhattyColors.surfaceBorder,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            if (showDevTools) ...[
                              ListTile(
                                leading: const Icon(Icons.build_outlined),
                                title: Text(
                                  l.t('Developer tools', 'أدوات المطور'),
                                ),
                                subtitle: Text(
                                  l.t(
                                    'Canvas test, letter gallery, exports',
                                    'اختبار اللوحة، معرض الحروف، التصدير',
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => push(const DevToolsPage()),
                              ),
                              const Divider(height: 1),
                            ],
                            ListTile(
                              leading: const Icon(Icons.privacy_tip_outlined),
                              title: Text(
                                l.t('Privacy & data', 'الخصوصية والبيانات'),
                              ),
                              subtitle: Text(
                                l.t(
                                  'Data handling and reset practice history',
                                  'إدارة البيانات وإعادة تعيين سجل التمرين',
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => push(
                                ConsentPage(
                                  showAppBar: true,
                                  footerActions: OutlinedButton.icon(
                                    key: const Key('reset-history-button'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: KhattyColors.riskHigh,
                                      side: const BorderSide(
                                        color: KhattyColors.riskHigh,
                                      ),
                                      minimumSize: const Size.fromHeight(52),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_sweep_outlined,
                                    ),
                                    label: Text(
                                      l.t(
                                        "Reset ${p.name}'s practice history",
                                        'إعادة تعيين سجل تمرين ${p.name}',
                                      ),
                                    ),
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: Text(
                                            l.t(
                                              "Reset ${p.name}'s history?",
                                              'إعادة تعيين سجل ${p.name}؟',
                                            ),
                                          ),
                                          content: Text(
                                            l.t(
                                              'This clears all stars and '
                                                  'practice history for this profile '
                                                  'on this device. Exported files '
                                                  'are kept.',
                                              'سيؤدي هذا إلى مسح جميع النجوم وسجل التمرين لهذا الملف على هذا الجهاز. تبقى الملفات المصدّرة محفوظة.',
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, false),
                                              child: Text(l.cancel),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    KhattyColors.riskHigh,
                                              ),
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: Text(
                                                l.t('Reset', 'إعادة تعيين'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok != true || !context.mounted) {
                                        return;
                                      }
                                      await ref
                                          .read(appDataProvider.notifier)
                                          .clearCurrentHistory();
                                      if (!context.mounted) return;
                                      Navigator.of(context).pop();
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l.t(
                                              "${p.name}'s history was reset",
                                              'تمت إعادة تعيين سجل ${p.name}',
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.info_outline),
                              title: Text(l.t('About', 'عن التطبيق')),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => showAboutDialog(
                                context: context,
                                applicationName: l.appName,
                                applicationVersion: AppInfo.version,
                                children: [
                                  Text(
                                    l.t(
                                      AppInfo.description,
                                      'تطبيق خطي لتدريب الخط ودعم الأطفال بأسلوب ممتع وتفاعلي.',
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    l.t(
                                      AppInfo.privacySummary,
                                      'تُحفظ ملفات الأطفال وإجابات التقييم وسجل التمرين في حسابك لتكمل من حيث توقفت في أي وقت.',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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
