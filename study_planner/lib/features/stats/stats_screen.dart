import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/study_plan.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/soft_card.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soft = context.soft;
    final plans = ref.watch(plansProvider);
    final cpPlans = ref.watch(cpPlansProvider);
    final streak = ref.watch(overallStreakProvider);
    final activity = ref.watch(activityProvider);

    final totalCompletedModules = plans.fold<int>(0, (sum, p) => sum + p.completedModuleIds.length);
    final totalModules = plans.fold<int>(0, (sum, p) => sum + p.modules.length);
    final totalCompletedTasks = plans.fold<int>(0, (sum, p) => sum + p.completedTaskIds.length);
    final cpSolved = cpPlans.fold<int>(0, (sum, c) => sum + c.completedProblemIds.length);

    final today = StudyDateUtils.dateOnly(DateTime.now());
    final weekDays = List.generate(7, (idx) => today.subtract(Duration(days: 6 - idx)));
    final maxCount = weekDays.fold<int>(
      1,
      (m, d) {
        final c = activity[StudyDateUtils.isoDayKey(d)] ?? 0;
        return c > m ? c : m;
      },
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 780
                ? 4
                : constraints.maxWidth >= 420
                    ? 2
                    : 1;
            final itemWidth = (constraints.maxWidth - (cols - 1) * 12) / cols;
            final metrics = [
              (title: 'Current Streak', value: '$streak days', icon: Icons.local_fire_department_rounded, color: soft.accentAmber),
              (title: 'Modules Done', value: '$totalCompletedModules / $totalModules', icon: Icons.menu_book_rounded, color: soft.primary),
              (title: 'Tasks Ticked', value: '$totalCompletedTasks', icon: Icons.check_circle_rounded, color: soft.secondary),
              (title: 'CP Solved', value: '$cpSolved', icon: Icons.code_rounded, color: soft.accentRose),
            ];
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: metrics.map((m) {
                return SizedBox(
                  width: itemWidth,
                  child: SoftCard(
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: m.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(m.icon, color: m.color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.title, style: TextStyle(fontSize: 12, color: soft.textMuted)),
                              Text(m.value, style: Theme.of(context).textTheme.titleLarge),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ).animate().fadeIn(duration: 240.ms),

        const SizedBox(height: 22),

        // Weekly Activity Chart
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Weekly Activity', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Tasks and CP problems completed over the last 7 days',
                style: TextStyle(fontSize: 12.5, color: soft.textMuted),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 158,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: weekDays.map((day) {
                    final key = StudyDateUtils.isoDayKey(day);
                    final count = activity[key] ?? 0;
                    final fraction = count / maxCount;
                    final isToday = key == StudyDateUtils.isoDayKey(today);
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: count > 0 ? soft.primary : soft.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: fraction),
                              duration: const Duration(milliseconds: 420),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, _) {
                                final h = 10 + (86 * v);
                                return Container(
                                  height: h,
                                  width: 22,
                                  decoration: BoxDecoration(
                                    color: count > 0
                                        ? (isToday ? soft.primary : soft.secondary)
                                        : soft.surfaceAlt,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              StudyDateUtils.formatWeekdayShort(day),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                                color: isToday ? soft.primary : soft.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: 100.ms, duration: 260.ms),

        const SizedBox(height: 22),
        Text('Per-Plan Progress', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),

        if (plans.isEmpty)
          SoftCard(
            child: Text('No language study plans created yet.', style: TextStyle(color: soft.textMuted)),
          )
        else
          ...plans.map((p) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftCard(
                child: Row(
                  children: [
                    ProgressRing(
                      progress: p.progress,
                      size: 60,
                      strokeWidth: 6.5,
                      color: p.status == PlanStatus.completed ? soft.secondary : soft.primary,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 3),
                          Text(
                            '${p.completedModuleIds.length}/${p.modules.length} modules • ${p.completedTaskIds.length}/${p.tasks.length} tasks • ${p.status.name}',
                            style: TextStyle(fontSize: 12, color: soft.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
