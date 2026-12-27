import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';

enum _TracePromptKind { word, letter, connectedSemicircles }

class _TracePromptSpec {
  const _TracePromptSpec({
    required this.kind,
    required this.titleEn,
    required this.titleAr,
    required this.instructionEn,
    required this.instructionAr,
    this.guideEn,
    this.guideAr,
  });

  final _TracePromptKind kind;
  final String titleEn;
  final String titleAr;
  final String instructionEn;
  final String instructionAr;
  final String? guideEn;
  final String? guideAr;
}

/// Step 4 — Writing Exercise (`تمارين الكتابة`) with 3 sequential tracing prompts
/// (word, letter, and connected semicircles) on a stylus/finger drawing canvas.
class AssessmentWritingPage extends StatefulWidget {
  const AssessmentWritingPage({
    super.key,
    this.enableTimer = true,
    this.initialState,
    this.onProgressSaved,
  });

  final bool enableTimer;
  final AssessmentWritingState? initialState;
  final FutureOr<void> Function(AssessmentWritingState state)? onProgressSaved;

  @override
  State<AssessmentWritingPage> createState() => _AssessmentWritingPageState();
}

class _AssessmentWritingPageState extends State<AssessmentWritingPage> {
  static const List<_TracePromptSpec> _prompts = [
    _TracePromptSpec(
      kind: _TracePromptKind.word,
      titleEn: 'Trace the word',
      titleAr: 'تتبّع الكلمة',
      instructionEn: 'Trace over the word below with your finger or stylus',
      instructionAr: 'تتبّع الكلمة التالية بإصبعك أو القلم',
      guideEn: 'Blue',
      guideAr: 'قلم',
    ),
    _TracePromptSpec(
      kind: _TracePromptKind.letter,
      titleEn: 'Trace the letter',
      titleAr: 'تتبّع الحرف',
      instructionEn: 'Trace over the letter below carefully',
      instructionAr: 'تتبّع الحرف التالي بإصبعك أو القلم',
      guideEn: 'a',
      guideAr: 'ح',
    ),
    _TracePromptSpec(
      kind: _TracePromptKind.connectedSemicircles,
      titleEn: 'Trace the shape',
      titleAr: 'تتبّع الشكل',
      instructionEn: 'Follow the connected semicircles smoothly',
      instructionAr: 'تتبّع أنصاف الدوائر المتصلة بدقة',
    ),
  ];

  late int _index = _resolveInitialIndex();
  late final List<AssessmentWritingTaskRecord> _savedTasks = [
    for (final t in widget.initialState?.tasks ?? const []) t,
  ];
  int _secondsLeft = 299;
  int _revision = 0;
  int? _activePointer;
  Timer? _timer;
  final List<List<Offset>> _strokes = [];
  List<Offset>? _activeStroke;

  int _resolveInitialIndex() {
    final init = widget.initialState;
    if (init == null) return 0;
    final i = init.currentIndex;
    if (i >= 0 && i < _prompts.length) return i;
    return 0;
  }

  @override
  void initState() {
    super.initState();
    if (widget.enableTimer) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          _timer?.cancel();
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _activeStroke = null;
      _activePointer = null;
      _revision++;
    });
  }

  List<List<Map<String, num>>> _compactStrokes() {
    return [
      for (final s in _strokes)
        if (s.isNotEmpty)
          [
            for (var i = 0; i < s.length; i += 2)
              {
                'x': (s[i].dx * 10).roundToDouble() / 10,
                'y': (s[i].dy * 10).roundToDouble() / 10,
              },
          ],
    ];
  }

  Future<void> _next() async {
    final l = context.l10n;
    final item = _prompts[_index];
    final record = AssessmentWritingTaskRecord(
      kind: item.kind.name,
      prompt: l.isAr ? item.guideAr : item.guideEn,
      durationSeconds: (299 - _secondsLeft).clamp(1, 299),
      strokeCount: _strokes.length,
      pointCount: _strokes.fold(0, (sum, s) => sum + s.length),
      strokes: _compactStrokes(),
    );

    if (_index < _savedTasks.length) {
      _savedTasks[_index] = record;
    } else {
      _savedTasks.add(record);
    }

    final isLast = _index >= _prompts.length - 1;
    final nextIndex = isLast ? _index : _index + 1;
    final state = AssessmentWritingState(
      completed: isLast,
      currentIndex: nextIndex,
      tasks: List<AssessmentWritingTaskRecord>.unmodifiable(_savedTasks),
    );

    if (widget.onProgressSaved != null) {
      await widget.onProgressSaved!(state);
    }
    if (!mounted) return;

    if (!isLast) {
      setState(() {
        _index = nextIndex;
        _strokes.clear();
        _activeStroke = null;
        _activePointer = null;
        _revision++;
        _secondsLeft = 299;
      });
    } else {
      Navigator.of(context).pop(state);
    }
  }

  void _onPointerDown(PointerDownEvent e) {
    if (_activePointer != null) return;
    _activePointer = e.pointer;
    setState(() {
      _activeStroke = [e.localPosition];
      _strokes.add(_activeStroke!);
      _revision++;
    });
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (e.pointer != _activePointer || _activeStroke == null) return;
    setState(() {
      _activeStroke!.add(e.localPosition);
      _revision++;
    });
  }

  void _onPointerUpOrCancel(int pointer) {
    if (pointer != _activePointer) return;
    _activePointer = null;
    _activeStroke = null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final item = _prompts[_index];
    final isLast = _index == _prompts.length - 1;
    final guideText = l.isAr ? item.guideAr : item.guideEn;

    return Scaffold(
      appBar: AppBar(title: Text(l.t(item.titleEn, item.titleAr))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.t(item.instructionEn, item.instructionAr),
                                  style: text.titleSmall?.copyWith(
                                    color: KhattyColors.childInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l.t(
                                    'Take your time and follow the lines carefully!',
                                    'خذ وقتك واتبع الخطوط بعناية!',
                                  ),
                                  style: text.bodySmall?.copyWith(
                                    color: KhattyColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          KhattyPillBadge(
                            label: l.t(
                              '${_index + 1} / ${_prompts.length}',
                              '${_index + 1} من ${_prompts.length}',
                            ),
                            background: KhattyColors.primarySoft,
                            foreground: KhattyColors.primaryDark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        height: 290,
                        decoration: BoxDecoration(
                          color: KhattyColors.canvasPaper,
                          borderRadius: BorderRadius.circular(
                            KhattyRadii.canvas,
                          ),
                          border: Border.all(
                            color: KhattyColors.canvasGuide,
                            width: 1.8,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: const BoxDecoration(
                                color: KhattyColors.surfaceCard,
                                border: Border(
                                  bottom: BorderSide(
                                    color: KhattyColors.surfaceBorder,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  KhattyPillBadge(
                                    label: l.t(
                                      '$_secondsLeft sec',
                                      '$_secondsLeft ث',
                                    ),
                                    icon: Icons.timer_outlined,
                                    background: KhattyColors.primarySoft,
                                    foreground: KhattyColors.primaryDark,
                                  ),
                                  Material(
                                    color: KhattyColors.amberSoft,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      key: const Key(
                                        'assessment-writing-clear',
                                      ),
                                      customBorder: const CircleBorder(),
                                      onTap: _clear,
                                      child: const SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: Icon(
                                          Icons.refresh_rounded,
                                          size: 19,
                                          color: KhattyColors.riskModerate,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ClipRect(
                                child: RawGestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  gestures: {
                                    EagerGestureRecognizer:
                                        GestureRecognizerFactoryWithHandlers<
                                          EagerGestureRecognizer
                                        >(EagerGestureRecognizer.new, (_) {}),
                                  },
                                  child: Listener(
                                    key: const Key(
                                      'assessment-writing-surface',
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    onPointerDown: _onPointerDown,
                                    onPointerMove: _onPointerMove,
                                    onPointerUp: (e) =>
                                        _onPointerUpOrCancel(e.pointer),
                                    onPointerCancel: (e) =>
                                        _onPointerUpOrCancel(e.pointer),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        CustomPaint(
                                          painter: _TraceGuidePainter(
                                            kind: item.kind,
                                            guideText: guideText,
                                            isArabic: l.isAr,
                                          ),
                                        ),
                                        CustomPaint(
                                          painter: _FreehandInkPainter(
                                            strokes: _strokes,
                                            revision: _revision,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('assessment-writing-next'),
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                        ),
                        child: Text(isLast ? l.t('Finish', 'إنهاء') : l.next),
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

class _TraceGuidePainter extends CustomPainter {
  const _TraceGuidePainter({
    required this.kind,
    required this.isArabic,
    this.guideText,
  });

  final _TracePromptKind kind;
  final bool isArabic;
  final String? guideText;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawLine(
      Offset(20, h * 0.68),
      Offset(w - 20, h * 0.68),
      Paint()
        ..color = KhattyColors.canvasGuide.withValues(alpha: 0.30)
        ..strokeWidth = 1.4,
    );

    if (kind == _TracePromptKind.connectedSemicircles) {
      final startX = w * 0.14;
      final endX = w * 0.86;
      final span = (endX - startX) / 3;
      final baseY = h * 0.60;
      final archH = h * 0.28;
      final path = Path()..moveTo(startX, baseY);
      for (var i = 0; i < 3; i++) {
        final x0 = startX + i * span;
        path.cubicTo(
          x0 + span * 0.15,
          baseY - archH,
          x0 + span * 0.85,
          baseY - archH,
          x0 + span,
          baseY,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = KhattyColors.canvasGuide.withValues(alpha: 0.60)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }

    if (guideText == null) return;
    final fontSize = kind == _TracePromptKind.word ? 88.0 : 112.0;
    final dir = isArabic ? TextDirection.rtl : TextDirection.ltr;

    final fillPainter = TextPainter(
      text: TextSpan(
        text: guideText,
        style: TextStyle(
          fontFamily: KhattyTheme.fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: KhattyColors.canvasGuide.withValues(alpha: 0.14),
        ),
      ),
      textDirection: dir,
    )..layout();

    final strokePainter = TextPainter(
      text: TextSpan(
        text: guideText,
        style: TextStyle(
          fontFamily: KhattyTheme.fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..color = KhattyColors.canvasGuide.withValues(alpha: 0.65),
        ),
      ),
      textDirection: dir,
    )..layout();

    final offset = Offset(
      (w - strokePainter.width) / 2,
      (h - strokePainter.height) / 2 - 6,
    );
    fillPainter.paint(canvas, offset);
    strokePainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TraceGuidePainter old) =>
      old.kind != kind ||
      old.guideText != guideText ||
      old.isArabic != isArabic;
}

class _FreehandInkPainter extends CustomPainter {
  const _FreehandInkPainter({required this.strokes, required this.revision});

  final List<List<Offset>> strokes;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = KhattyColors.canvasInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    for (final s in strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(s.first, 3, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length; i++) {
        path.lineTo(s[i].dx, s[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FreehandInkPainter old) =>
      old.revision != revision;
}
