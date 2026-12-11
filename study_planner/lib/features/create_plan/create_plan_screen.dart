import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/lesson_module.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../plans/plan_details_screen.dart';

class CreatePlanScreen extends ConsumerStatefulWidget {
  const CreatePlanScreen({super.key});

  @override
  ConsumerState<CreatePlanScreen> createState() => _CreatePlanScreenState();
}

class _CreatePlanScreenState extends ConsumerState<CreatePlanScreen> {
  int _step = 0; // 0 = Language, 1 = Level, 2 = Deadline & Generate
  LanguageMeta? _selectedLang;
  String _selectedLevel = 'beginner';
  int _selectedDays = 30;
  final _nameCtrl = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final lang = _selectedLang;
    if (lang == null || !lang.available) return;
    setState(() => _creating = true);
    try {
      final curriculum = await ref.read(contentRepositoryProvider).loadCurriculum(lang.id);
      final plan = await ref.read(plansProvider.notifier).createPlan(
            curriculum: curriculum,
            level: _selectedLevel,
            durationDays: _selectedDays,
            customName: _nameCtrl.text,
          );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PlanDetailsScreen(planId: plan.id),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate plan: $e')),
      );
      setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final langsAsync = ref.watch(languagesCatalogProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Create Study Plan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Stepper indicator
                GlassPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  borderRadius: 18,
                  child: Row(
                    children: [
                      _StepDot(index: 0, current: _step, label: 'Language'),
                      const Expanded(child: Divider()),
                      _StepDot(index: 1, current: _step, label: 'Level'),
                      const Expanded(child: Divider()),
                      _StepDot(index: 2, current: _step, label: 'Deadline'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: langsAsync.when(
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Failed to load languages: $e')),
                    data: (languages) {
                      if (_step == 0) {
                        return _LanguagePickerStep(
                          languages: languages,
                          selected: _selectedLang,
                          onSelect: (lang) {
                            if (!lang.available) return;
                            setState(() {
                              _selectedLang = lang;
                              if (!lang.levels.contains(_selectedLevel)) {
                                _selectedLevel = lang.levels.first;
                              }
                            });
                          },
                        );
                      }
                      if (_step == 1) {
                        return _LevelStep(
                          lang: _selectedLang!,
                          selectedLevel: _selectedLevel,
                          onSelect: (lvl) => setState(() => _selectedLevel = lvl),
                        );
                      }
                      return _DeadlineStep(
                        lang: _selectedLang!,
                        level: _selectedLevel,
                        selectedDays: _selectedDays,
                        nameCtrl: _nameCtrl,
                        onSelectDays: (d) => setState(() => _selectedDays = d),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (_step > 0) ...[
                      SoftButton(
                        label: 'Back',
                        variant: SoftButtonVariant.subtle,
                        onPressed: () => setState(() => _step--),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: _step < 2
                          ? SoftButton(
                              label: 'Continue',
                              icon: Icons.arrow_forward_rounded,
                              expand: true,
                              onPressed: (_step == 0 && (_selectedLang == null || !_selectedLang!.available))
                                  ? null
                                  : () => setState(() => _step++),
                            )
                          : SoftButton(
                              label: 'Generate Plan',
                              icon: Icons.auto_awesome_rounded,
                              variant: SoftButtonVariant.secondary,
                              expand: true,
                              loading: _creating,
                              onPressed: _generate,
                            ),
                    ),
                  ],
                ),
                if (_step == 0 && _selectedLang == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Select any Ready language to continue. Coming soon tracks are disabled.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: soft.textMuted),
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

class _StepDot extends StatelessWidget {
  final int index;
  final int current;
  final String label;

  const _StepDot({required this.index, required this.current, required this.label});

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final active = index == current;
    final done = index < current;
    final color = (active || done) ? soft.primary : soft.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: (active || done) ? soft.primary : soft.surfaceAlt,
            child: done
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : soft.textMuted,
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguagePickerStep extends StatelessWidget {
  final List<LanguageMeta> languages;
  final LanguageMeta? selected;
  final ValueChanged<LanguageMeta> onSelect;

  const _LanguagePickerStep({
    required this.languages,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 780
            ? 3
            : constraints.maxWidth >= 500
                ? 2
                : 1;
        return GridView.builder(
          itemCount: languages.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 108,
          ),
          itemBuilder: (context, i) {
            final lang = languages[i];
            final isSelected = selected?.id == lang.id;
            final ready = lang.available;
            return Opacity(
              opacity: ready ? 1.0 : 0.52,
              child: SoftCard(
                key: ValueKey('lang_card_${lang.id}'),
                selected: isSelected,
                onTap: ready ? () => onSelect(lang) : null,
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (ready ? soft.primary : soft.textMuted).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        lang.type == 'framework' || lang.type == 'runtime'
                            ? Icons.layers_rounded
                            : Icons.code_rounded,
                        color: ready ? soft.primary : soft.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            lang.name,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: (ready ? soft.secondary : soft.textMuted).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  ready ? 'Ready' : 'Coming soon',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: ready ? soft.secondary : soft.textMuted,
                                  ),
                                ),
                              ),
                              if (lang.prerequisite != null) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    lang.type,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: soft.textMuted),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (isSelected) Icon(Icons.check_circle_rounded, color: soft.primary),
                  ],
                ),
              ).animate().fadeIn(delay: (i * 25).ms, duration: 220.ms),
            );
          },
        );
      },
    );
  }
}

class _LevelStep extends StatelessWidget {
  final LanguageMeta lang;
  final String selectedLevel;
  final ValueChanged<String> onSelect;

  const _LevelStep({
    required this.lang,
    required this.selectedLevel,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    const levels = [
      (id: 'beginner', title: 'Beginner', desc: 'Core syntax, control flow, data structures & first projects'),
      (id: 'intermediate', title: 'Intermediate', desc: 'Idiomatic patterns, OOP/modules, files, APIs & real apps'),
      (id: 'advanced', title: 'Advanced', desc: 'Architecture, concurrency, testing, performance & capstones'),
    ];
    return ListView(
      children: [
        Text(
          'Choose your ${lang.name} level',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        ...levels.map((lvl) {
          final isSelected = selectedLevel == lvl.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftCard(
              selected: isSelected,
              onTap: () => onSelect(lvl.id),
              child: Row(
                children: [
                  Icon(
                    lvl.id == 'beginner'
                        ? Icons.eco_rounded
                        : lvl.id == 'intermediate'
                            ? Icons.rocket_launch_rounded
                            : Icons.workspace_premium_rounded,
                    color: isSelected ? soft.primary : soft.textMuted,
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(lvl.title, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(lvl.desc, style: TextStyle(fontSize: 13, color: soft.textMuted)),
                      ],
                    ),
                  ),
                  if (isSelected) Icon(Icons.check_circle_rounded, color: soft.primary),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _DeadlineStep extends StatelessWidget {
  final LanguageMeta lang;
  final String level;
  final int selectedDays;
  final TextEditingController nameCtrl;
  final ValueChanged<int> onSelectDays;

  const _DeadlineStep({
    required this.lang,
    required this.level,
    required this.selectedDays,
    required this.nameCtrl,
    required this.onSelectDays,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    const options = [
      (days: 30, tag: 'Focused Sprint', sub: 'Prioritizes core non-optional modules for rapid mastery'),
      (days: 60, tag: 'Balanced Pace', sub: 'Includes every core + optional module at a comfortable pace'),
      (days: 90, tag: 'Deep Mastery', sub: 'Spreads all modules + exercises + capstones cleanly across 90 days'),
    ];
    return ListView(
      children: [
        Text(
          'Choose duration for ${lang.name} ($level)',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        ...options.map((opt) {
          final isSelected = selectedDays == opt.days;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SoftCard(
              selected: isSelected,
              onTap: () => onSelectDays(opt.days),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: (isSelected ? soft.primary : soft.surfaceAlt).withValues(alpha: isSelected ? 0.16 : 1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${opt.days}d',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isSelected ? soft.primary : soft.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(opt.tag, style: Theme.of(context).textTheme.titleMedium),
                        Text(opt.sub, style: TextStyle(fontSize: 12.5, color: soft.textMuted)),
                      ],
                    ),
                  ),
                  if (isSelected) Icon(Icons.check_circle_rounded, color: soft.primary),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Text('Plan Name (Optional)', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: nameCtrl,
          decoration: InputDecoration(
            hintText: '${lang.name} $level (${selectedDays}d)',
            prefixIcon: const Icon(Icons.edit_outlined),
          ),
        ),
      ],
    );
  }
}
