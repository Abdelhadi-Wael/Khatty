import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/profile.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_mascot.dart';

/// Transition loading screen shown after completing the 4 assessment steps
/// ("Reviewing your answers..." / "جاري مراجعة الإجابات...").
class AssessmentReviewPage extends StatefulWidget {
  const AssessmentReviewPage({
    super.key,
    required this.profile,
    required this.onFinished,
    this.reviewDuration = const Duration(milliseconds: 1800),
  });

  final Profile profile;
  final VoidCallback onFinished;
  final Duration reviewDuration;

  @override
  State<AssessmentReviewPage> createState() => _AssessmentReviewPageState();
}

class _AssessmentReviewPageState extends State<AssessmentReviewPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.reviewDuration > Duration.zero) {
      _timer = Timer(widget.reviewDuration, () {
        if (mounted) widget.onFinished();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: KhattyColors.creamBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const QalloumMascot(pose: QalloumPose.celebrate, height: 150),
                const SizedBox(height: 24),
                Text(
                  l.t('Reviewing your answers...', 'جاري مراجعة الإجابات...'),
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                    color: KhattyColors.childInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l.t(
                    'Preparing initial screening indicators and play recommendations for ${widget.profile.name}.',
                    'نُعدّ مؤشرات الفحص الأولي وتوصيات اللعب المناسبة لـ ${widget.profile.name}.',
                  ),
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(
                    color: KhattyColors.textMuted,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.4,
                    color: KhattyColors.primary,
                    backgroundColor: KhattyColors.primarySoft,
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
