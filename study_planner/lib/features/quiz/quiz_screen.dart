import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/lesson_module.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';

class QuizScreen extends ConsumerStatefulWidget {
  final String planId;
  final LessonModule module;

  const QuizScreen({
    super.key,
    required this.planId,
    required this.module,
  });

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  int _currentIndex = 0;
  int _correctCount = 0;
  int? _selectedOption;
  bool _finished = false;

  void _selectOption(int idx) {
    if (_selectedOption != null) return;
    final question = widget.module.quiz[_currentIndex];
    setState(() {
      _selectedOption = idx;
      if (idx == question.answerIndex) _correctCount++;
    });
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < widget.module.quiz.length) {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
      });
    } else {
      setState(() => _finished = true);
      final passed = _correctCount >= (widget.module.quiz.length * 0.6).ceil();
      await ref.read(plansProvider.notifier).saveQuizScore(
            widget.planId,
            widget.module.id,
            _correctCount,
            completeModule: passed,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final total = widget.module.quiz.length;

    if (total == 0) {
      return Scaffold(
        appBar: AppBar(title: Text('${widget.module.title} Quiz')),
        body: const Center(child: Text('No quiz questions in this module yet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.module.title} • Quiz'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: _finished
                ? _QuizResultView(
                    correct: _correctCount,
                    total: total,
                    onRetry: () => setState(() {
                      _currentIndex = 0;
                      _correctCount = 0;
                      _selectedOption = null;
                      _finished = false;
                    }),
                    onDone: () => Navigator.of(context).pop(),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Question ${_currentIndex + 1} of $total',
                            style: TextStyle(fontWeight: FontWeight.w600, color: soft.primary),
                          ),
                          Text(
                            'Score: $_correctCount',
                            style: TextStyle(color: soft.textMuted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (_currentIndex + 1) / total,
                          minHeight: 8,
                          backgroundColor: soft.surfaceAlt,
                          valueColor: AlwaysStoppedAnimation(soft.primary),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SoftCard(
                                child: Text(
                                  widget.module.quiz[_currentIndex].question,
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18),
                                ),
                              ).animate(key: ValueKey('q_$_currentIndex')).fadeIn(duration: 240.ms),
                              const SizedBox(height: 16),
                              ...List.generate(widget.module.quiz[_currentIndex].options.length, (i) {
                                final q = widget.module.quiz[_currentIndex];
                                final isPicked = _selectedOption == i;
                                final isRight = q.answerIndex == i;
                                Color? tint;
                                BorderSide? border;
                                if (_selectedOption != null) {
                                  if (isRight) {
                                    tint = soft.secondary.withValues(alpha: 0.16);
                                    border = BorderSide(color: soft.secondary, width: 1.8);
                                  } else if (isPicked) {
                                    tint = soft.accentRose.withValues(alpha: 0.16);
                                    border = BorderSide(color: soft.accentRose, width: 1.8);
                                  }
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: SoftCard(
                                    color: tint,
                                    border: border,
                                    onTap: _selectedOption == null ? () => _selectOption(i) : null,
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 15,
                                          backgroundColor: soft.surfaceAlt,
                                          child: Text(
                                            String.fromCharCode(65 + i),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: soft.textPrimary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(child: Text(q.options[i])),
                                        if (_selectedOption != null && isRight)
                                          Icon(Icons.check_circle_rounded, color: soft.secondary),
                                        if (_selectedOption != null && isPicked && !isRight)
                                          Icon(Icons.cancel_rounded, color: soft.accentRose),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                              if (_selectedOption != null) ...[
                                const SizedBox(height: 8),
                                SoftCard(
                                  color: soft.surfaceAlt,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _selectedOption == widget.module.quiz[_currentIndex].answerIndex
                                            ? 'Correct!'
                                            : 'Explanation',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: _selectedOption == widget.module.quiz[_currentIndex].answerIndex
                                              ? soft.secondary
                                              : soft.accentAmber,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(widget.module.quiz[_currentIndex].explanation),
                                    ],
                                  ),
                                ).animate().fadeIn(duration: 200.ms),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SoftButton(
                        label: _currentIndex + 1 < total ? 'Next Question' : 'Finish Quiz',
                        icon: Icons.arrow_forward_rounded,
                        expand: true,
                        onPressed: _selectedOption == null ? null : _nextQuestion,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _QuizResultView extends StatelessWidget {
  final int correct;
  final int total;
  final VoidCallback onRetry;
  final VoidCallback onDone;

  const _QuizResultView({
    required this.correct,
    required this.total,
    required this.onRetry,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final ratio = total == 0 ? 0.0 : correct / total;
    final passed = ratio >= 0.6;
    return Center(
      child: SoftCard(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProgressRing(
              progress: ratio,
              size: 112,
              strokeWidth: 10,
              color: passed ? soft.secondary : soft.accentAmber,
              centerLabel: '$correct / $total',
            ),
            const SizedBox(height: 20),
            Text(
              passed ? 'Quiz Passed!' : 'Keep Practicing!',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              passed
                  ? 'Module marked complete and saved to your plan progress.'
                  : 'Score at least 60% to automatically mark the module complete.',
              textAlign: TextAlign.center,
              style: TextStyle(color: soft.textMuted),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                SoftButton(
                  label: 'Retry Quiz',
                  variant: SoftButtonVariant.subtle,
                  onPressed: onRetry,
                ),
                SoftButton(
                  label: 'Back to Lesson',
                  onPressed: onDone,
                ),
              ],
            ),
          ],
        ),
      ).animate().fadeIn(duration: 280.ms).scale(begin: const Offset(0.94, 0.94), end: const Offset(1, 1)),
    );
  }
}
