import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';

class SplashOnboardingScreen extends ConsumerStatefulWidget {
  const SplashOnboardingScreen({super.key});

  @override
  ConsumerState<SplashOnboardingScreen> createState() => _SplashOnboardingScreenState();
}

class _SplashOnboardingScreenState extends ConsumerState<SplashOnboardingScreen> {
  final _nameCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _saving = true);
    final name = _nameCtrl.text.trim().isEmpty ? 'Learner' : _nameCtrl.text.trim();
    await ref.read(settingsProvider.notifier).completeOnboarding(name);
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: soft.primary,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: soft.primary.withValues(alpha: 0.35),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.bolt_rounded, size: 46, color: Colors.white),
                  )
                      .animate()
                      .fadeIn(duration: 360.ms)
                      .scale(begin: const Offset(0.82, 0.82), end: const Offset(1, 1), curve: Curves.easeOutBack),
                  const SizedBox(height: 24),
                  Text(
                    AppConstants.appName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ).animate().fadeIn(delay: 100.ms, duration: 300.ms),
                  const SizedBox(height: 8),
                  Text(
                    AppConstants.tagline,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: soft.textMuted),
                  ).animate().fadeIn(delay: 160.ms, duration: 300.ms),
                  const SizedBox(height: 28),
                  SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.all(14),
                          borderRadius: 16,
                          child: Row(
                            children: [
                              Icon(Icons.auto_stories_rounded, color: soft.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Multi-plan daily schedules, built-in offline lessons & quizzes, plus an independent Competitive Programming track.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'What should we call you?',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nameCtrl,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _continue(),
                          decoration: const InputDecoration(
                            hintText: 'Your first name (e.g. Alex)',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 20),
                        SoftButton(
                          label: 'Start Studying',
                          icon: Icons.arrow_forward_rounded,
                          expand: true,
                          loading: _saving,
                          onPressed: _continue,
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 220.ms, duration: 340.ms).slideY(begin: 0.06, end: 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
