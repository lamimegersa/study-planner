import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../data/engine/plan_engine.dart';
import '../../data/models/study_plan.dart';
import '../../shared/widgets/animated_checkbox.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../create_plan/create_plan_screen.dart';
import '../lessons/lesson_reader_screen.dart';
import '../plans/plan_details_screen.dart';

class HomeScreen extends ConsumerWidget {
  final VoidCallback onOpenPlansTab;
  final VoidCallback onOpenAssistantTab;

  const HomeScreen({
    super.key,
    required this.onOpenPlansTab,
    required this.onOpenAssistantTab,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soft = context.soft;
    final plans = ref.watch(plansProvider);
    final activePlans = plans.where((p) => p.status == PlanStatus.active).toList();
    final streak = ref.watch(overallStreakProvider);
    final userName = ref.watch(settingsProvider).userName;

    // Gather Today's tasks grouped per active plan
    final groups = <({StudyPlan plan, int dayNum, List<DailyTaskItem> tasks, int behind})>[];
    var totalToday = 0;
    var doneToday = 0;

    for (final p in activePlans) {
      final day = StudyDateUtils.planDayNumber(p.startDate).clamp(1, p.durationDays);
      var todayTasks = p.tasksForDay(day);
      // If today has no tasks scheduled, surface the next upcoming uncompleted tasks so users always see actionable items.
      if (todayTasks.isEmpty) {
        todayTasks = p.tasks.where((t) => !p.completedTaskIds.contains(t.id)).take(2).toList();
      }
      totalToday += todayTasks.length;
      doneToday += todayTasks.where((t) => p.completedTaskIds.contains(t.id)).length;
      groups.add((
        plan: p,
        dayNum: day,
        tasks: todayTasks,
        behind: PlanEngine.countBehindDays(p),
      ));
    }

    final todayProgress = totalToday == 0 ? 0.0 : doneToday / totalToday;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
      children: [
        // Top overview Hero / Metrics card
        SoftCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 740;
              final headerRow = Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ProgressRing(
                    progress: todayProgress,
                    size: 78,
                    strokeWidth: 8,
                    color: soft.primary,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hey, ${userName.isEmpty ? 'Learner' : userName}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          totalToday == 0
                              ? 'No active tasks scheduled for today'
                              : '$doneToday of $totalToday tasks completed today',
                          style: TextStyle(fontSize: 13, color: soft.textMuted),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            GlassPanel(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              borderRadius: 999,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.local_fire_department_rounded, size: 16, color: soft.accentAmber),
                                  const SizedBox(width: 4),
                                  Text('$streak day streak', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            GlassPanel(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              borderRadius: 999,
                              child: Text(
                                '${activePlans.length} active plan${activePlans.length == 1 ? '' : 's'}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final ctaButtons = Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SoftButton(
                    label: 'New Plan',
                    icon: Icons.add_rounded,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const CreatePlanScreen()),
                      );
                    },
                  ),
                  SoftButton(
                    label: 'Study AI',
                    icon: Icons.auto_awesome_rounded,
                    variant: SoftButtonVariant.subtle,
                    onPressed: onOpenAssistantTab,
                  ),
                ],
              );

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: headerRow),
                    const SizedBox(width: 16),
                    ctaButtons,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  headerRow,
                  const SizedBox(height: 16),
                  ctaButtons,
                ],
              );
            },
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        const SizedBox(height: 22),

        if (activePlans.isEmpty)
          SoftCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.rocket_launch_rounded, size: 46, color: soft.primary),
                const SizedBox(height: 12),
                Text('Start your next learning sprint', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  plans.isEmpty
                      ? 'Pick from 8 full programming curricula with built-in lessons, code examples, and quizzes.'
                      : 'All plans are paused or finished. Resume a plan or create a fresh one!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: soft.textMuted),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    SoftButton(
                      label: 'Create Study Plan',
                      icon: Icons.add_rounded,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const CreatePlanScreen()),
                      ),
                    ),
                    if (plans.isNotEmpty)
                      SoftButton(
                        label: 'View My Plans',
                        variant: SoftButtonVariant.subtle,
                        onPressed: onOpenPlansTab,
                      ),
                  ],
                ),
              ],
            ),
          )
        else ...[
          Text("Today's Checklist by Plan", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 780 && groups.length > 1;
              if (twoCols) {
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: groups.map((g) {
                    return SizedBox(
                      width: (constraints.maxWidth - 16) / 2,
                      child: _PlanTodayGroupCard(group: g),
                    );
                  }).toList(),
                );
              }
              return Column(
                children: groups
                    .map((g) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _PlanTodayGroupCard(group: g),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _PlanTodayGroupCard extends ConsumerWidget {
  final ({StudyPlan plan, int dayNum, List<DailyTaskItem> tasks, int behind}) group;

  const _PlanTodayGroupCard({required this.group});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soft = context.soft;
    final p = group.plan;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => PlanDetailsScreen(planId: p.id)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        'Day ${group.dayNum}/${p.durationDays} • ${(p.progress * 100).round()}% done',
                        style: TextStyle(fontSize: 12, color: soft.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              if (group.behind > 0)
                TextButton.icon(
                  onPressed: () => ref.read(plansProvider.notifier).reschedulePlan(p.id),
                  icon: Icon(Icons.update_rounded, size: 17, color: soft.accentAmber),
                  label: Text(
                    'Reschedule (${group.behind}d)',
                    style: TextStyle(color: soft.accentAmber, fontSize: 12),
                  ),
                ),
              IconButton(
                tooltip: 'Open plan details',
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => PlanDetailsScreen(planId: p.id)),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          if (group.tasks.isEmpty)
            Text('Everything scheduled for today is wrapped up!', style: TextStyle(color: soft.secondary))
          else
            ...group.tasks.map((task) {
              final checked = p.completedTaskIds.contains(task.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: soft.surfaceAlt.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      AnimatedSoftCheckbox(
                        checked: checked,
                        onToggle: () => ref.read(plansProvider.notifier).toggleTask(p.id, task.id),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => LessonReaderScreen(
                                planId: p.id,
                                languageId: task.languageId.isEmpty ? p.languageId : task.languageId,
                                moduleId: task.moduleId,
                                moduleTitle: task.title,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  decoration: checked ? TextDecoration.lineThrough : null,
                                  color: checked ? soft.textMuted : soft.textPrimary,
                                ),
                              ),
                              Text(
                                '${task.kind.name.toUpperCase()} • ${task.estimatedMinutes} min • Tap to open lesson',
                                style: TextStyle(fontSize: 11, color: soft.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    ).animate().fadeIn(duration: 240.ms);
  }
}
