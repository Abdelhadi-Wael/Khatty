import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import 'assessment_models.dart';

/// Step-by-step questionnaire with a top completion bar, persistent answer
/// saving, and resume from the last answered question.
class QuestionnairePage extends StatefulWidget {
  const QuestionnairePage({
    super.key,
    required this.title,
    required this.questions,
    this.initialState,
    this.onProgressSaved,
    this.accentColor = KhattyColors.primary,
    this.softAccentColor = KhattyColors.primarySoft,
  });

  final String title;
  final List<AssessmentQuestion> questions;
  final AssessmentQuestionnaireState? initialState;
  final FutureOr<void> Function(AssessmentQuestionnaireState state)?
  onProgressSaved;
  final Color accentColor;
  final Color softAccentColor;

  @override
  State<QuestionnairePage> createState() => _QuestionnairePageState();
}

class _QuestionnairePageState extends State<QuestionnairePage> {
  late final int _initialIndex = _resolveInitialIndex();
  late final PageController _pageController = PageController(
    initialPage: _initialIndex,
  );
  late final List<int?> _answers = _initAnswers();
  late int _currentIndex = _initialIndex;
  bool _transitioning = false;

  int _resolveInitialIndex() {
    final init = widget.initialState;
    if (init == null || widget.questions.isEmpty) return 0;
    final raw = init.currentIndex;
    if (raw >= 0 && raw < widget.questions.length) return raw;
    return 0;
  }

  List<int?> _initAnswers() {
    final list = List<int?>.filled(widget.questions.length, null);
    final saved = widget.initialState?.answers ?? const <int?>[];
    for (var i = 0; i < list.length && i < saved.length; i++) {
      list[i] = saved[i];
    }
    return list;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _selectOption(int optionIndex) async {
    if (_transitioning) return;
    final isLast = _currentIndex >= widget.questions.length - 1;
    final nextIndex = isLast ? _currentIndex : _currentIndex + 1;

    setState(() {
      _answers[_currentIndex] = optionIndex;
      _transitioning = true;
    });

    final snapshot = AssessmentQuestionnaireState(
      completed: isLast,
      currentIndex: nextIndex,
      answers: List<int?>.unmodifiable(_answers),
    );
    if (widget.onProgressSaved != null) {
      await widget.onProgressSaved!(snapshot);
    }

    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;

    if (!isLast) {
      setState(() {
        _currentIndex = nextIndex;
        _transitioning = false;
      });
      await _pageController.animateToPage(
        nextIndex,
        duration: KhattyMotion.normal,
        curve: KhattyMotion.easeOut,
      );
    } else {
      _transitioning = false;
      Navigator.of(context).pop(snapshot);
    }
  }

  void _onBack() {
    if (_currentIndex > 0) {
      final prev = _currentIndex - 1;
      setState(() => _currentIndex = prev);
      _pageController.animateToPage(
        prev,
        duration: KhattyMotion.normal,
        curve: KhattyMotion.easeOut,
      );
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final total = widget.questions.length;
    final answered = _answers.where((a) => a != null).length;
    final progress =
        (answered > _currentIndex ? answered : _currentIndex + 1) / total;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: l.back,
        ),
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KhattyPastelCard(
                    background: KhattyColors.surfaceCard,
                    borderColor: KhattyColors.surfaceBorder,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l.t(
                                'Question ${_currentIndex + 1} of $total',
                                'السؤال ${_currentIndex + 1} من $total',
                              ),
                              style: text.titleSmall?.copyWith(
                                color: KhattyColors.childInk,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l.t(
                                '$answered answered',
                                'تمت الإجابة على $answered',
                              ),
                              style: text.bodySmall?.copyWith(
                                color: widget.accentColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: progress),
                            duration: KhattyMotion.fast,
                            builder: (context, value, _) =>
                                LinearProgressIndicator(
                                  value: value,
                                  minHeight: 8,
                                  backgroundColor: KhattyColors.surfaceApp,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    widget.accentColor,
                                  ),
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: total,
                      itemBuilder: (context, qIdx) {
                        final q = widget.questions[qIdx];
                        final options = q.options(l);
                        final selected = _answers[qIdx];
                        return ListView(
                          children: [
                            KhattyPastelCard(
                              background: KhattyColors.surfaceCard,
                              borderColor: KhattyColors.surfaceBorder,
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    q.prompt(l),
                                    style: text.titleLarge?.copyWith(
                                      color: KhattyColors.childInk,
                                      fontWeight: FontWeight.w700,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  for (var i = 0; i < options.length; i++) ...[
                                    if (i > 0) const SizedBox(height: 10),
                                    _AnswerTile(
                                      label: options[i],
                                      selected: selected == i,
                                      accent: widget.accentColor,
                                      softBg: widget.softAccentColor,
                                      onTap: () => _selectOption(i),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({
    required this.label,
    required this.selected,
    required this.accent,
    required this.softBg,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color softBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? softBg : KhattyColors.surfaceApp,
      borderRadius: BorderRadius.circular(KhattyRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KhattyRadii.card),
        child: AnimatedContainer(
          duration: KhattyMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KhattyRadii.card),
            border: Border.all(
              color: selected ? accent : KhattyColors.surfaceBorder,
              width: selected ? 1.8 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? accent : KhattyColors.surfaceCard,
                  border: Border.all(
                    color: selected ? accent : KhattyColors.surfaceBorder,
                    width: 1.6,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: KhattyTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: selected ? accent : KhattyColors.childInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
