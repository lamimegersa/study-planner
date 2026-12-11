import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/syntax_highlighter.dart';
import '../../data/models/lesson_module.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../quiz/quiz_screen.dart';

class LessonReaderScreen extends ConsumerStatefulWidget {
  final String planId;
  final String languageId;
  final String moduleId;
  final String moduleTitle;

  const LessonReaderScreen({
    super.key,
    required this.planId,
    required this.languageId,
    required this.moduleId,
    required this.moduleTitle,
  });

  @override
  ConsumerState<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends ConsumerState<LessonReaderScreen> {
  final _scrollCtrl = ScrollController();
  double _scrollRatio = 0.0;
  final Set<int> _revealedHints = {};
  final Set<int> _revealedSolutions = {};
  bool _challengeVisible = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    final ratio = max <= 0 ? 1.0 : (_scrollCtrl.offset / max).clamp(0.0, 1.0);
    if ((ratio - _scrollRatio).abs() > 0.02) {
      setState(() => _scrollRatio = ratio);
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plan = ref.watch(plansProvider).where((p) => p.id == widget.planId).firstOrNull;
    final isDone = plan?.completedModuleIds.contains(widget.moduleId) ?? false;

    return FutureBuilder<LessonModule?>(
      future: ref.read(contentRepositoryProvider).loadModule(widget.languageId, widget.moduleId),
      builder: (context, snap) {
        final module = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Hero(
              tag: 'mod_title_${widget.planId}_${widget.moduleId}',
              child: Material(
                color: Colors.transparent,
                child: Text(
                  module?.title ?? widget.moduleTitle,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            actions: [
              if (isDone)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Chip(
                    avatar: Icon(Icons.check_circle_rounded, color: soft.secondary, size: 18),
                    label: const Text('Completed'),
                  ),
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(
                value: _scrollRatio,
                minHeight: 4,
                backgroundColor: soft.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(soft.primary),
              ),
            ),
          ),
          body: snap.connectionState == ConnectionState.waiting
              ? const Center(child: CircularProgressIndicator())
              : module == null
                  ? Center(
                      child: Text(
                        'Lesson module not found.',
                        style: TextStyle(color: soft.textMuted),
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 920),
                        child: ListView(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 40),
                          children: [
                            // Header banner with metadata & objectives
                            SoftCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _Pill(label: widget.languageId.toUpperCase(), color: soft.primary),
                                      _Pill(label: module.level.toUpperCase(), color: soft.secondary),
                                      _Pill(label: '${module.hours}h study', color: soft.accentAmber),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    module.title,
                                    style: Theme.of(context).textTheme.headlineSmall,
                                  ),
                                  if (module.objectives.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      'Learning Objectives',
                                      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: soft.primary),
                                    ),
                                    const SizedBox(height: 8),
                                    ...module.objectives.map(
                                      (obj) => Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Icon(Icons.check_rounded, size: 17, color: soft.secondary),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text(obj)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

                            const SizedBox(height: 20),

                            // Lesson Sections
                            for (var i = 0; i < module.sections.length; i++) ...[
                              _SectionCard(section: module.sections[i], index: i),
                              const SizedBox(height: 16),
                            ],

                            // Code Examples
                            if (module.examples.isNotEmpty) ...[
                              Text('Code Examples', style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 12),
                              for (var i = 0; i < module.examples.length; i++) ...[
                                SoftCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              module.examples[i].title,
                                              style: Theme.of(context).textTheme.titleMedium,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Copy code',
                                            icon: const Icon(Icons.copy_rounded, size: 19),
                                            onPressed: () => _copyCode(module.examples[i].code),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF0F131C) : const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: soft.darkShadow.withValues(alpha: 0.4)),
                                        ),
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: SelectableText.rich(
                                            CodeSyntaxHighlighter.highlight(
                                              module.examples[i].code,
                                              isDark: isDark,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (module.examples[i].output.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        GlassPanel(
                                          padding: const EdgeInsets.all(12),
                                          borderRadius: 12,
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Icon(Icons.terminal_rounded, size: 17, color: soft.secondary),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Output: ${module.examples[i].output}',
                                                  style: TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 12.5,
                                                    color: soft.textPrimary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if (module.examples[i].explanation.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Text(
                                          module.examples[i].explanation,
                                          style: TextStyle(color: soft.textMuted, fontSize: 13),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ],

                            // Practice Tasks
                            if (module.exercises.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('Practice Tasks', style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 12),
                              for (var i = 0; i < module.exercises.length; i++) ...[
                                SoftCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          _Pill(
                                            label: module.exercises[i].difficulty.toUpperCase(),
                                            color: module.exercises[i].difficulty == 'hard'
                                                ? soft.accentRose
                                                : module.exercises[i].difficulty == 'medium'
                                                    ? soft.accentAmber
                                                    : soft.secondary,
                                          ),
                                          const SizedBox(width: 10),
                                          Text('Task ${i + 1}', style: Theme.of(context).textTheme.titleSmall),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(module.exercises[i].question),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 8,
                                        children: [
                                          SoftButton(
                                            label: _revealedHints.contains(i) ? 'Hide Hint' : 'Show Hint',
                                            variant: SoftButtonVariant.subtle,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                            onPressed: () => setState(() {
                                              if (!_revealedHints.add(i)) _revealedHints.remove(i);
                                            }),
                                          ),
                                          SoftButton(
                                            label: _revealedSolutions.contains(i) ? 'Hide Solution' : 'Show Solution',
                                            variant: SoftButtonVariant.secondary,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                            onPressed: () => setState(() {
                                              if (!_revealedSolutions.add(i)) _revealedSolutions.remove(i);
                                            }),
                                          ),
                                        ],
                                      ),
                                      if (_revealedHints.contains(i)) ...[
                                        const SizedBox(height: 10),
                                        GlassPanel(
                                          padding: const EdgeInsets.all(12),
                                          borderRadius: 12,
                                          child: Text('Hint: ${module.exercises[i].hint}'),
                                        ),
                                      ],
                                      if (_revealedSolutions.contains(i)) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF0F131C) : const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: SelectableText.rich(
                                            CodeSyntaxHighlighter.highlight(
                                              module.exercises[i].solution,
                                              isDark: isDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ],

                            // Mini Challenge
                            if (module.challenge != null) ...[
                              SoftCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.emoji_events_rounded, color: soft.accentAmber),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Mini Challenge: ${module.challenge!.title}',
                                            style: Theme.of(context).textTheme.titleMedium,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(module.challenge!.description),
                                    const SizedBox(height: 12),
                                    SoftButton(
                                      label: _challengeVisible ? 'Hide Reference Solution' : 'Reveal Reference Solution',
                                      variant: SoftButtonVariant.subtle,
                                      onPressed: () => setState(() => _challengeVisible = !_challengeVisible),
                                    ),
                                    if (_challengeVisible) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF0F131C) : const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: SelectableText.rich(
                                          CodeSyntaxHighlighter.highlight(
                                            module.challenge!.solution,
                                            isDark: isDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Key Points / Cheatsheet
                            if (module.cheatsheet.isNotEmpty) ...[
                              SoftCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Key Takeaways & Cheatsheet', style: Theme.of(context).textTheme.titleMedium),
                                    const SizedBox(height: 10),
                                    ...module.cheatsheet.map(
                                      (pt) => Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Icon(Icons.key_rounded, size: 16, color: soft.primary),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text(pt, style: const TextStyle(fontSize: 13))),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],

                            // Bottom Quiz & Complete Actions
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                if (module.quiz.isNotEmpty)
                                  SoftButton(
                                    label: 'Take Module Quiz (${module.quiz.length} Qs)',
                                    icon: Icons.quiz_rounded,
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => QuizScreen(
                                            planId: widget.planId,
                                            module: module,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                SoftButton(
                                  label: isDone ? 'Module Completed' : 'Mark Module Complete',
                                  icon: isDone ? Icons.check_circle_rounded : Icons.task_alt_rounded,
                                  variant: SoftButtonVariant.secondary,
                                  onPressed: isDone
                                      ? null
                                      : () async {
                                          await ref
                                              .read(plansProvider.notifier)
                                              .markModuleCompleted(widget.planId, widget.moduleId);
                                          if (!context.mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Completed "${module.title}"!')),
                                          );
                                        },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  final LessonSection section;
  final int index;

  const _SectionCard({required this.section, required this.index});

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${index + 1}. ${section.heading}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(section.content, style: const TextStyle(height: 1.55)),
          if (section.tips.isNotEmpty) ...[
            const SizedBox(height: 12),
            GlassPanel(
              padding: const EdgeInsets.all(12),
              borderRadius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline_rounded, size: 17, color: soft.secondary),
                      const SizedBox(width: 6),
                      Text('Best Practices', style: TextStyle(fontWeight: FontWeight.w600, color: soft.secondary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...section.tips.map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $t', style: const TextStyle(fontSize: 13)),
                      )),
                ],
              ),
            ),
          ],
          if (section.mistakes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: soft.accentRose.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: soft.accentRose.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 17, color: soft.accentRose),
                      const SizedBox(width: 6),
                      Text('Common Mistakes', style: TextStyle(fontWeight: FontWeight.w600, color: soft.accentRose)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...section.mistakes.map((m) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $m', style: const TextStyle(fontSize: 13)),
                      )),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;

  const _Pill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }
}
