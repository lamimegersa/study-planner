import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/study_plan.dart';
import '../../shared/widgets/progress_ring.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../create_plan/create_plan_screen.dart';
import 'plan_details_screen.dart';

class MyPlansScreen extends ConsumerStatefulWidget {
  const MyPlansScreen({super.key});

  @override
  ConsumerState<MyPlansScreen> createState() => _MyPlansScreenState();
}

class _MyPlansScreenState extends ConsumerState<MyPlansScreen> {
  PlanStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final plans = ref.watch(plansProvider);
    final selectedId = ref.watch(settingsProvider).selectedPlanId;
    final filtered = _filter == null ? plans : plans.where((p) => p.status == _filter).toList();
    final isDesktop = MediaQuery.sizeOf(context).width > AppConstants.tabletBreakpoint;

    final activeDetailPlan = filtered.where((p) => p.id == selectedId).firstOrNull ??
        (filtered.isNotEmpty ? filtered.first : null);

    void openCreate() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CreatePlanScreen()),
      );
    }

    final headerControls = Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text('All (${plans.length})'),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                ChoiceChip(
                  label: const Text('Active'),
                  selected: _filter == PlanStatus.active,
                  onSelected: (_) => setState(() => _filter = PlanStatus.active),
                ),
                ChoiceChip(
                  label: const Text('Paused'),
                  selected: _filter == PlanStatus.paused,
                  onSelected: (_) => setState(() => _filter = PlanStatus.paused),
                ),
                ChoiceChip(
                  label: const Text('Completed'),
                  selected: _filter == PlanStatus.completed,
                  onSelected: (_) => setState(() => _filter = PlanStatus.completed),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SoftButton(
            label: 'New Plan',
            icon: Icons.add_rounded,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onPressed: openCreate,
          ),
        ],
      ),
    );

    if (plans.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SoftCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.library_books_rounded, size: 52, color: soft.primary),
                  const SizedBox(height: 14),
                  Text('No Study Plans Yet', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Create one or more independent language plans—for example Python 30 days and Java 60 days side by side.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: soft.textMuted),
                  ),
                  const SizedBox(height: 20),
                  SoftButton(
                    label: 'Create Your First Plan',
                    icon: Icons.add_rounded,
                    onPressed: openCreate,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget buildPlanList(bool masterDetail) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        itemCount: filtered.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final p = filtered[i];
          final isSelected = p.id == activeDetailPlan?.id;
          return SoftCard(
            selected: masterDetail && isSelected,
            onTap: () {
              ref.read(settingsProvider.notifier).selectPlan(p.id);
              if (!masterDetail) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => PlanDetailsScreen(planId: p.id)),
                );
              }
            },
            child: Row(
              children: [
                Hero(
                  tag: masterDetail ? 'master_ring_${p.id}' : 'plan_ring_${p.id}',
                  child: Material(
                    color: Colors.transparent,
                    child: ProgressRing(
                      progress: p.progress,
                      size: 60,
                      strokeWidth: 6.5,
                      color: p.status == PlanStatus.completed
                          ? soft.secondary
                          : p.status == PlanStatus.paused
                              ? soft.accentAmber
                              : soft.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.languageName} • ${p.level} • ${p.durationDays}d • ${p.status.name.toUpperCase()}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: soft.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: p.status == PlanStatus.paused ? 'Resume' : 'Pause',
                  icon: Icon(
                    p.status == PlanStatus.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                  onPressed: p.status == PlanStatus.completed
                      ? null
                      : () => ref.read(plansProvider.notifier).setPlanStatus(
                            p.id,
                            p.status == PlanStatus.paused ? PlanStatus.active : PlanStatus.paused,
                          ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: (i * 35).ms, duration: 240.ms);
        },
      );
    }

    if (isDesktop) {
      return Column(
        children: [
          headerControls,
          Expanded(
            child: Row(
              children: [
                SizedBox(width: 390, child: buildPlanList(true)),
                const SizedBox(width: 8),
                Expanded(
                  child: activeDetailPlan == null
                      ? const Center(child: Text('Select a plan to view details.'))
                      : PlanDetailsContent(plan: activeDetailPlan),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        headerControls,
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 680) {
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    mainAxisExtent: 112,
                  ),
                  itemBuilder: (context, i) {
                    final p = filtered[i];
                    return SoftCard(
                      onTap: () {
                        ref.read(settingsProvider.notifier).selectPlan(p.id);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => PlanDetailsScreen(planId: p.id)),
                        );
                      },
                      child: Row(
                        children: [
                          ProgressRing(progress: p.progress, size: 58, strokeWidth: 6),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                                Text('${p.languageName} • ${p.status.name}', style: TextStyle(fontSize: 12, color: soft.textMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }
              return buildPlanList(false);
            },
          ),
        ),
      ],
    );
  }
}
