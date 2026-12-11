import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/cp_models.dart';
import '../../shared/widgets/animated_checkbox.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';

class CompetitiveScreen extends ConsumerStatefulWidget {
  const CompetitiveScreen({super.key});

  @override
  ConsumerState<CompetitiveScreen> createState() => _CompetitiveScreenState();
}

class _CompetitiveScreenState extends ConsumerState<CompetitiveScreen> {
  String _platform = 'both';
  String _level = 'beginner';
  int _days = 30;
  int _dailyGoal = 2;
  String _solvingLang = 'Python';
  bool _creating = false;
  bool _showCreateForm = false;

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open link: $url')),
      );
    }
  }

  Future<void> _createPlan(List<CpTopic> topics) async {
    setState(() => _creating = true);
    try {
      await ref.read(cpPlansProvider.notifier).createCpPlan(
            topics: topics,
            platform: _platform,
            level: _level,
            durationDays: _days,
            dailyGoal: _dailyGoal,
            solvingLanguage: _solvingLang,
          );
      if (mounted) {
        setState(() {
          _creating = false;
          _showCreateForm = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error creating CP plan: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final cpPlans = ref.watch(cpPlansProvider);
    final topicsAsync = ref.watch(cpTopicsProvider);

    return topicsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Failed to load CP topics: $e')),
      data: (topics) {
        if (cpPlans.isEmpty || _showCreateForm) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            children: [
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.terminal_rounded, color: soft.accentAmber),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Competitive Programming Track (Independent)',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (cpPlans.isNotEmpty)
                          TextButton(
                            onPressed: () => setState(() => _showCreateForm = false),
                            child: const Text('Cancel'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Dedicated Codeforces & LeetCode practice schedule separated completely from your language study plans.',
                      style: TextStyle(fontSize: 13, color: soft.textMuted),
                    ),
                    const SizedBox(height: 18),
                    _Label('Platform'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in [('both', 'Both (LC + CF)'), ('leetcode', 'LeetCode'), ('codeforces', 'Codeforces')])
                          ChoiceChip(
                            label: Text(p.$2),
                            selected: _platform == p.$1,
                            onSelected: (_) => setState(() => _platform = p.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Label('Difficulty Level'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final l in [
                          ('beginner', 'Beginner (Easy / 800)'),
                          ('intermediate', 'Intermediate (Med / 1200-1500)'),
                          ('advanced', 'Advanced (Hard / 1500+)'),
                        ])
                          ChoiceChip(
                            label: Text(l.$2),
                            selected: _level == l.$1,
                            onSelected: (_) => setState(() => _level = l.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Label('Duration & Daily Goal'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in [30, 60, 90])
                          ChoiceChip(
                            label: Text('$d Days'),
                            selected: _days == d,
                            onSelected: (_) => setState(() => _days = d),
                          ),
                        const SizedBox(width: 8),
                        for (final g in [2, 3, 5])
                          ChoiceChip(
                            label: Text('$g problems/day'),
                            selected: _dailyGoal == g,
                            onSelected: (_) => setState(() => _dailyGoal = g),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Label('Solving Language'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final lang in ['Python', 'C++', 'Java', 'JavaScript'])
                          ChoiceChip(
                            label: Text(lang),
                            selected: _solvingLang == lang,
                            onSelected: (_) => setState(() => _solvingLang = lang),
                          ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    SoftButton(
                      label: 'Generate Independent CP Plan',
                      icon: Icons.bolt_rounded,
                      expand: true,
                      loading: _creating,
                      onPressed: () => _createPlan(topics),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 240.ms),
              const SizedBox(height: 22),
              Text('Browse Topics Library', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              ...topics.map((t) => _TopicReadOnlyPreview(topic: t, onOpenUrl: _openUrl)),
            ],
          );
        }

        final activeCp = cpPlans.first;
        final problemById = {for (final p in activeCp.problems) p.id: p};

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
          children: [
            SoftCard(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final summaryRow = Row(
                    children: [
                      ProgressRing(
                        progress: activeCp.progress,
                        size: 74,
                        color: soft.accentAmber,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(activeCp.name, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              '${activeCp.completedProblemIds.length} / ${activeCp.problems.length} problems solved • ${activeCp.dailyGoal}/day',
                              style: TextStyle(fontSize: 12.5, color: soft.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  final actionButtons = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SoftButton(
                        label: 'New CP Plan',
                        icon: Icons.add_rounded,
                        variant: SoftButtonVariant.subtle,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        onPressed: () => setState(() => _showCreateForm = true),
                      ),
                      SoftButton(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        variant: SoftButtonVariant.danger,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        onPressed: () => ref.read(cpPlansProvider.notifier).deleteCpPlan(activeCp.id),
                      ),
                    ],
                  );
                  if (constraints.maxWidth >= 740) {
                    return Row(
                      children: [
                        Expanded(child: summaryRow),
                        const SizedBox(width: 16),
                        actionButtons,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summaryRow,
                      const SizedBox(height: 14),
                      actionButtons,
                    ],
                  );
                },
              ),
            ).animate().fadeIn(duration: 240.ms),
            const SizedBox(height: 18),
            Text('Topics Progress & Practice Problems', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            ...topics.map((topic) {
              final topicProbs = activeCp.problems.where((p) => p.tag == topic.id).toList();
              final displayProbs = topicProbs.isNotEmpty
                  ? topicProbs
                  : topic.problems.where((p) => p.level == activeCp.level).toList();
              if (displayProbs.isEmpty) return const SizedBox.shrink();
              final doneInTopic = displayProbs.where((p) => activeCp.completedProblemIds.contains(p.id)).length;

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(topic.title, style: Theme.of(context).textTheme.titleMedium),
                          ),
                          GlassPanel(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            borderRadius: 999,
                            child: Text(
                              '$doneInTopic / ${displayProbs.length} solved',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: soft.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(topic.note, style: TextStyle(fontSize: 12.5, color: soft.textMuted)),
                      const Divider(height: 20),
                      ...displayProbs.map((prob) {
                        final matched = problemById[prob.id] ?? prob;
                        final done = activeCp.completedProblemIds.contains(matched.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              AnimatedSoftCheckbox(
                                checked: done,
                                activeColor: soft.accentAmber,
                                onToggle: () => ref
                                    .read(cpPlansProvider.notifier)
                                    .toggleProblem(activeCp.id, matched.id),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () => _openUrl(matched.link),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        matched.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          decoration: done ? TextDecoration.lineThrough : null,
                                          color: done ? soft.textMuted : soft.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${matched.platform.toUpperCase()} • ${matched.difficulty}',
                                        style: TextStyle(fontSize: 11.5, color: soft.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Open problem link',
                                icon: Icon(Icons.open_in_new_rounded, size: 18, color: soft.primary),
                                onPressed: () => _openUrl(matched.link),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _TopicReadOnlyPreview extends StatelessWidget {
  final CpTopic topic;
  final ValueChanged<String> onOpenUrl;

  const _TopicReadOnlyPreview({required this.topic, required this.onOpenUrl});

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(topic.title, style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(
            '${topic.problems.length} curated Codeforces & LeetCode problems',
            style: TextStyle(fontSize: 12, color: soft.textMuted),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(topic.note, style: TextStyle(fontSize: 13, color: soft.textMuted)),
            ),
            ...topic.problems.take(4).map(
                  (p) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.title),
                    subtitle: Text('${p.platform.toUpperCase()} • ${p.difficulty} • ${p.level}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      onPressed: () => onOpenUrl(p.link),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
