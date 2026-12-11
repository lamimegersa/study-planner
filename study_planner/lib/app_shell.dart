import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/state/app_providers.dart';
import 'core/theme/app_colors.dart';
import 'features/assistant/assistant_screen.dart';
import 'features/competitive/competitive_screen.dart';
import 'features/create_plan/create_plan_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/splash_onboarding_screen.dart';
import 'features/plans/my_plans_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/stats/stats_screen.dart';
import 'shared/widgets/responsive_scaffold.dart';

class StudyPlannerShell extends ConsumerWidget {
  const StudyPlannerShell({super.key});

  static const _destinations = [
    NavDestinationItem(label: 'Today', icon: Icons.today_outlined, activeIcon: Icons.today_rounded),
    NavDestinationItem(label: 'My Plans', icon: Icons.layers_outlined, activeIcon: Icons.layers_rounded),
    NavDestinationItem(label: 'CP Track', icon: Icons.terminal_outlined, activeIcon: Icons.terminal_rounded),
    NavDestinationItem(label: 'Stats', icon: Icons.bar_chart_outlined, activeIcon: Icons.bar_chart_rounded),
    NavDestinationItem(label: 'Assistant', icon: Icons.auto_awesome_outlined, activeIcon: Icons.auto_awesome_rounded),
    NavDestinationItem(label: 'Settings', icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.onboardingDone) {
      return const SplashOnboardingScreen();
    }

    final idx = ref.watch(shellTabProvider);
    final soft = context.soft;
    final isDark = settings.themeMode == ThemeMode.dark;

    String title;
    String subtitle;
    Widget body;

    switch (idx) {
      case 1:
        title = 'My Study Plans';
        subtitle = 'Manage multiple active, paused, or finished tracks';
        body = const MyPlansScreen();
      case 2:
        title = 'Competitive Programming';
        subtitle = 'Independent Codeforces & LeetCode practice track';
        body = const CompetitiveScreen();
      case 3:
        title = 'Progress & Stats';
        subtitle = 'Streaks, weekly chart & per-plan completion';
        body = const StatsScreen();
      case 4:
        title = 'Study Assistant';
        subtitle = 'RAG over lesson notes + smart plan rescheduler';
        body = const AssistantScreen();
      case 5:
        title = 'Settings';
        subtitle = 'Theme, profile & optional AI backend';
        body = const SettingsScreen();
      case 0:
      default:
        title = 'Today';
        subtitle = 'Daily checklist across your active plans';
        body = HomeScreen(
          onOpenPlansTab: () => ref.read(shellTabProvider.notifier).setIndex(1),
          onOpenAssistantTab: () => ref.read(shellTabProvider.notifier).setIndex(4),
        );
    }

    return ResponsiveScaffold(
      selectedIndex: idx,
      onSelectIndex: (next) => ref.read(shellTabProvider.notifier).setIndex(next),
      destinations: _destinations,
      title: title,
      subtitle: subtitle,
      actions: [
        IconButton(
          tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
          icon: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            color: soft.primary,
          ),
          onPressed: () => ref.read(settingsProvider.notifier).toggleTheme(),
        ),
        IconButton(
          tooltip: 'Settings',
          icon: Icon(
            idx == 5 ? Icons.settings_rounded : Icons.settings_outlined,
            color: idx == 5 ? soft.primary : soft.textMuted,
          ),
          onPressed: () => ref.read(shellTabProvider.notifier).setIndex(5),
        ),
      ],
      floatingActionButton: idx == 0 || idx == 1
          ? FloatingActionButton(
              tooltip: 'Create Plan',
              backgroundColor: soft.primary,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CreatePlanScreen()),
              ),
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        child: KeyedSubtree(key: ValueKey('tab_$idx'), child: body),
      ),
    );
  }
}
