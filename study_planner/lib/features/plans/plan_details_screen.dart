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
import '../lessons/lesson_reader_screen.dart';

class PlanDetailsScreen extends ConsumerWidget {
  final String planId;

  const PlanDetailsScreen({super.key, required this.planId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(plansProvider).where((p) => p.id == planId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(plan?.name ?? 'Plan Details'),
      ),
      body: plan == null
          ? const Center(child: Text('Plan not found or deleted.'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 940),
                child: PlanDetailsContent(plan: plan, onDeleted: () => Navigator.of(context).pop()),
              ),
            ),
    );
  }
}

class PlanDetailsContent extends ConsumerWidget {
  final StudyPlan plan;
  final VoidCallback? onDeleted;

  const PlanDetailsContent({super.key, required this.plan, this.onDeleted});

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: plan.name);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Plan'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (result != null && result.isNotEmpty) {
      await ref.read(plansProvider.notifier).renamePlan(plan.id, result);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Study Plan?'),
        content: Text('Delete "${plan.name}" and its progress? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(plansProvider.notifier).deletePlan(plan.id);
      onDeleted?.call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soft = context.soft;
    final behindDays = PlanEngine.countBehindDays(plan);
    final currentDay = StudyDateUtils.planDayNumber(plan.startDate).clamp(1, plan.durationDays);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
      children: [
        SoftCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final infoRow = Row(
                children: [
                  Hero(
                    tag: 'plan_ring_${plan.id}',
                    child: Material(
                      color: Colors.transparent,
                      child: ProgressRing(
                        progress: plan.progress,
                        size: 78,
                        color: plan.status == PlanStatus.completed ? soft.secondary : soft.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(plan.name, style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          '${plan.languageName} • ${plan.level.toUpperCase()} • Day $currentDay of ${plan.durationDays}',
                          style: TextStyle(color: soft.textMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${plan.completedModuleIds.length} / ${plan.modules.length} modules complete',
                          style: TextStyle(fontWeight: FontWeight.w600, color: soft.secondary),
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
                    label: plan.status == PlanStatus.paused ? 'Resume' : 'Pause',
                    icon: plan.status == PlanStatus.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    variant: SoftButtonVariant.subtle,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    onPressed: plan.status == PlanStatus.completed
                        ? null
                        : () => ref.read(plansProvider.notifier).setPlanStatus(
                              plan.id,
                              plan.status == PlanStatus.paused ? PlanStatus.active : PlanStatus.paused,
                            ),
                  ),
                  SoftButton(
                    label: 'Rename',
                    icon: Icons.edit_outlined,
                    variant: SoftButtonVariant.subtle,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    onPressed: () => _rename(context, ref),
                  ),
                  SoftButton(
                    label: 'Delete',
                    icon: Icons.delete_outline_rounded,
                    variant: SoftButtonVariant.danger,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    onPressed: () => _confirmDelete(context, ref),
                  ),
                ],
              );

              if (constraints.maxWidth >= 740) {
                return Row(
                  children: [
                    Expanded(child: infoRow),
                    const SizedBox(width: 16),
                    actionButtons,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  infoRow,
                  const SizedBox(height: 14),
                  actionButtons,
                ],
              );
            },
          ),
        ).animate().fadeIn(duration: 240.ms),

        if (behindDays > 0 && plan.status == PlanStatus.active) ...[
          const SizedBox(height: 14),
          GlassPanel(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, color: soft.accentAmber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'You are $behindDays day${behindDays == 1 ? '' : 's'} behind schedule. Redistribute unfinished tasks evenly across remaining days.',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 10),
                SoftButton(
                  label: 'Reschedule',
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onPressed: () async {
                    await ref.read(plansProvider.notifier).reschedulePlan(plan.id);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Plan rescheduled cleanly across remaining days!')),
                    );
                  },
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),
        Text('Modules Timeline', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),

        ...List.generate(plan.modules.length, (i) {
          final mod = plan.modules[i];
          final modDone = plan.completedModuleIds.contains(mod.id);
          final modTasks = plan.tasks.where((t) => t.moduleId == mod.id).toList();
          final firstDay = modTasks.isEmpty ? 1 : modTasks.map((t) => t.dayNumber).reduce((a, b) => a < b ? a : b);
          final quizScore = plan.quizScores[mod.id];

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftCard(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LessonReaderScreen(
                      planId: plan.id,
                      languageId: mod.languageId.isEmpty ? plan.languageId : mod.languageId,
                      moduleId: mod.id,
                      moduleTitle: mod.title,
                    ),
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: (modDone ? soft.secondary : soft.primary).withValues(alpha: 0.15),
                        child: modDone
                            ? Icon(Icons.check_rounded, size: 18, color: soft.secondary)
                            : Text(
                                '${i + 1}',
                                style: TextStyle(fontWeight: FontWeight.w700, color: soft.primary, fontSize: 13),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Hero(
                              tag: 'mod_title_${plan.id}_${mod.id}',
                              child: Material(
                                color: Colors.transparent,
                                child: Text(mod.title, style: Theme.of(context).textTheme.titleMedium),
                              ),
                            ),
                            Text(
                              'Day $firstDay • ${mod.hours}h${quizScore != null ? ' • Best quiz: $quizScore' : ''}',
                              style: TextStyle(fontSize: 12, color: soft.textMuted),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  if (modTasks.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: modTasks.map((t) {
                        final checked = plan.completedTaskIds.contains(t.id);
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => ref.read(plansProvider.notifier).toggleTask(plan.id, t.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: soft.surfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedSoftCheckbox(
                                  checked: checked,
                                  size: 19,
                                  onToggle: () => ref.read(plansProvider.notifier).toggleTask(plan.id, t.id),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'D${t.dayNumber}: ${t.kind.name}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    decoration: checked ? TextDecoration.lineThrough : null,
                                    color: checked ? soft.textMuted : soft.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
