import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/engine/plan_engine.dart';
import '../../data/models/cp_models.dart';
import '../../data/models/lesson_module.dart';
import '../../data/models/study_plan.dart';
import '../../data/repositories/content_repository.dart';
import '../../data/repositories/storage_repository.dart';
import '../utils/date_utils.dart';

// Overridden at startup inside ProviderScope.
final storageRepositoryProvider = Provider<StorageRepository>(
  (ref) => throw UnimplementedError('storageRepositoryProvider must be overridden'),
);

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(),
);

// ---------- Settings & Theme ----------
class AppSettingsState {
  final ThemeMode themeMode;
  final String userName;
  final bool onboardingDone;
  final String? selectedPlanId;
  final String aiBackendUrl;
  final bool useRemoteAi;

  const AppSettingsState({
    required this.themeMode,
    required this.userName,
    required this.onboardingDone,
    required this.selectedPlanId,
    required this.aiBackendUrl,
    required this.useRemoteAi,
  });

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    String? userName,
    bool? onboardingDone,
    String? selectedPlanId,
    bool clearSelectedPlan = false,
    String? aiBackendUrl,
    bool? useRemoteAi,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      userName: userName ?? this.userName,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      selectedPlanId: clearSelectedPlan ? null : (selectedPlanId ?? this.selectedPlanId),
      aiBackendUrl: aiBackendUrl ?? this.aiBackendUrl,
      useRemoteAi: useRemoteAi ?? this.useRemoteAi,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() {
    final repo = ref.read(storageRepositoryProvider);
    return AppSettingsState(
      themeMode: repo.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      userName: repo.userName,
      onboardingDone: repo.onboardingDone,
      selectedPlanId: repo.activePlanId,
      aiBackendUrl: repo.aiBackendUrl,
      useRemoteAi: repo.useRemoteAi,
    );
  }

  Future<void> toggleTheme() async {
    final next = state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = state.copyWith(themeMode: next);
    await ref.read(storageRepositoryProvider).setDarkMode(next == ThemeMode.dark);
  }

  Future<void> setDarkMode(bool isDark) async {
    state = state.copyWith(themeMode: isDark ? ThemeMode.dark : ThemeMode.light);
    await ref.read(storageRepositoryProvider).setDarkMode(isDark);
  }

  Future<void> completeOnboarding(String name) async {
    final trimmed = name.trim();
    state = state.copyWith(userName: trimmed, onboardingDone: true);
    final repo = ref.read(storageRepositoryProvider);
    await repo.setUserName(trimmed);
    await repo.setOnboardingDone(true);
  }

  Future<void> updateUserName(String name) async {
    final trimmed = name.trim();
    state = state.copyWith(userName: trimmed);
    await ref.read(storageRepositoryProvider).setUserName(trimmed);
  }

  Future<void> selectPlan(String? planId) async {
    state = state.copyWith(selectedPlanId: planId, clearSelectedPlan: planId == null);
    await ref.read(storageRepositoryProvider).setActivePlanId(planId);
  }

  Future<void> updateAiConfig({required String url, required bool useRemote}) async {
    final trimmed = url.trim();
    state = state.copyWith(aiBackendUrl: trimmed, useRemoteAi: useRemote);
    final repo = ref.read(storageRepositoryProvider);
    await repo.setAiBackendUrl(trimmed);
    await repo.setUseRemoteAi(useRemote);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettingsState>(SettingsNotifier.new);

// ---------- Activity History (for Streaks + Weekly Chart) ----------
class ActivityNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() {
    return ref.read(storageRepositoryProvider).loadActivityCounts();
  }

  Future<void> logCompletion({int delta = 1, DateTime? when}) async {
    final key = StudyDateUtils.isoDayKey(when ?? DateTime.now());
    final current = state[key] ?? 0;
    final nextVal = (current + delta).clamp(0, 999);
    final updated = Map<String, int>.from(state);
    if (nextVal == 0) {
      updated.remove(key);
    } else {
      updated[key] = nextVal;
    }
    state = updated;
    await ref.read(storageRepositoryProvider).recordActivity(key, delta: delta);
  }

  Future<void> reset() async {
    state = const {};
  }
}

final activityProvider = NotifierProvider<ActivityNotifier, Map<String, int>>(ActivityNotifier.new);

// ---------- Multi-Plan Study Notifier ----------
class PlansNotifier extends Notifier<List<StudyPlan>> {
  @override
  List<StudyPlan> build() {
    return ref.read(storageRepositoryProvider).loadPlans();
  }

  Future<StudyPlan> createPlan({
    required LanguageCurriculum curriculum,
    required String level,
    required int durationDays,
    String? customName,
    DateTime? startDate,
  }) async {
    final id = 'plan_${DateTime.now().microsecondsSinceEpoch}';
    final plan = PlanEngine.generateStudyPlan(
      id: id,
      curriculum: curriculum,
      level: level,
      durationDays: durationDays,
      customName: customName,
      startDate: startDate,
    );
    state = [plan, ...state];
    await ref.read(storageRepositoryProvider).savePlan(plan);
    await ref.read(settingsProvider.notifier).selectPlan(plan.id);
    return plan;
  }

  Future<void> toggleTask(String planId, String taskId) async {
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return;
    final plan = state[idx];
    final task = plan.tasks.firstWhere((t) => t.id == taskId);

    final completedTasks = Set<String>.from(plan.completedTaskIds);
    final wasChecked = completedTasks.contains(taskId);
    if (wasChecked) {
      completedTasks.remove(taskId);
    } else {
      completedTasks.add(taskId);
    }

    // Recompute module completion cleanly: module is complete if all its tasks are done OR marked complete explicitly.
    final completedModules = Set<String>.from(plan.completedModuleIds);
    final moduleTasks = plan.tasks.where((t) => t.moduleId == task.moduleId).toList();
    if (moduleTasks.isNotEmpty && moduleTasks.every((t) => completedTasks.contains(t.id))) {
      completedModules.add(task.moduleId);
    }

    final nextStatus = completedModules.length >= plan.modules.length && plan.modules.isNotEmpty
        ? PlanStatus.completed
        : (plan.status == PlanStatus.completed ? PlanStatus.active : plan.status);

    final updated = plan.copyWith(
      completedTaskIds: completedTasks,
      completedModuleIds: completedModules,
      status: nextStatus,
    );

    await _replacePlan(updated);
    await ref.read(activityProvider.notifier).logCompletion(delta: wasChecked ? -1 : 1);
  }

  Future<void> markModuleCompleted(String planId, String moduleId, {int? quizScore}) async {
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return;
    final plan = state[idx];
    final completedModules = Set<String>.from(plan.completedModuleIds)..add(moduleId);
    final completedTasks = Set<String>.from(plan.completedTaskIds);
    for (final t in plan.tasks.where((t) => t.moduleId == moduleId)) {
      completedTasks.add(t.id);
    }

    final updatedScores = Map<String, int>.from(plan.quizScores);
    if (quizScore != null) {
      final prev = updatedScores[moduleId] ?? 0;
      if (quizScore >= prev) updatedScores[moduleId] = quizScore;
    }

    final nextStatus =
        completedModules.length >= plan.modules.length ? PlanStatus.completed : plan.status;

    final updated = plan.copyWith(
      completedModuleIds: completedModules,
      completedTaskIds: completedTasks,
      quizScores: updatedScores,
      status: nextStatus,
    );
    await _replacePlan(updated);
    await ref.read(activityProvider.notifier).logCompletion(delta: 1);
  }

  Future<void> saveQuizScore(String planId, String moduleId, int score, {bool completeModule = false}) async {
    if (completeModule) {
      await markModuleCompleted(planId, moduleId, quizScore: score);
      return;
    }
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return;
    final plan = state[idx];
    final updatedScores = Map<String, int>.from(plan.quizScores);
    final prev = updatedScores[moduleId] ?? 0;
    if (score >= prev) updatedScores[moduleId] = score;
    await _replacePlan(plan.copyWith(quizScores: updatedScores));
  }

  Future<void> setPlanStatus(String planId, PlanStatus status) async {
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return;
    await _replacePlan(state[idx].copyWith(status: status));
  }

  Future<void> renamePlan(String planId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return;
    await _replacePlan(state[idx].copyWith(name: trimmed));
  }

  Future<StudyPlan?> reschedulePlan(String planId, {DateTime? now}) async {
    final idx = state.indexWhere((p) => p.id == planId);
    if (idx == -1) return null;
    final rescheduled = PlanEngine.rescheduleRemainingModules(state[idx], now: now);
    await _replacePlan(rescheduled);
    return rescheduled;
  }

  Future<void> deletePlan(String planId) async {
    state = state.where((p) => p.id != planId).toList();
    await ref.read(storageRepositoryProvider).deletePlan(planId);
    final currentSelected = ref.read(settingsProvider).selectedPlanId;
    if (currentSelected == planId) {
      final fallback = state.isNotEmpty ? state.first.id : null;
      await ref.read(settingsProvider.notifier).selectPlan(fallback);
    }
  }

  Future<void> clearAll() async {
    state = const [];
    await ref.read(settingsProvider.notifier).selectPlan(null);
  }

  Future<void> _replacePlan(StudyPlan updated) async {
    state = [
      for (final p in state)
        if (p.id == updated.id) updated else p,
    ];
    await ref.read(storageRepositoryProvider).savePlan(updated);
  }
}

final plansProvider = NotifierProvider<PlansNotifier, List<StudyPlan>>(PlansNotifier.new);

// ---------- Independent Competitive Programming Track ----------
class CpPlansNotifier extends Notifier<List<CpPlan>> {
  @override
  List<CpPlan> build() {
    return ref.read(storageRepositoryProvider).loadCpPlans();
  }

  Future<CpPlan> createCpPlan({
    required List<CpTopic> topics,
    required String platform,
    required String level,
    required int durationDays,
    required int dailyGoal,
    required String solvingLanguage,
    DateTime? startDate,
  }) async {
    final plan = PlanEngine.generateCpPlan(
      id: 'cp_${DateTime.now().microsecondsSinceEpoch}',
      topics: topics,
      platform: platform,
      level: level,
      durationDays: durationDays,
      dailyGoal: dailyGoal,
      solvingLanguage: solvingLanguage,
      startDate: startDate,
    );
    state = [plan, ...state];
    await ref.read(storageRepositoryProvider).saveCpPlan(plan);
    return plan;
  }

  Future<void> toggleProblem(String cpPlanId, String problemId) async {
    final idx = state.indexWhere((p) => p.id == cpPlanId);
    if (idx == -1) return;
    final plan = state[idx];
    final nextSet = Set<String>.from(plan.completedProblemIds);
    final wasDone = nextSet.contains(problemId);
    if (wasDone) {
      nextSet.remove(problemId);
    } else {
      nextSet.add(problemId);
    }
    final updated = plan.copyWith(completedProblemIds: nextSet);
    state = [
      for (final p in state)
        if (p.id == updated.id) updated else p,
    ];
    await ref.read(storageRepositoryProvider).saveCpPlan(updated);
    await ref.read(activityProvider.notifier).logCompletion(delta: wasDone ? -1 : 1);
  }

  Future<void> deleteCpPlan(String cpPlanId) async {
    state = state.where((p) => p.id != cpPlanId).toList();
    await ref.read(storageRepositoryProvider).deleteCpPlan(cpPlanId);
  }

  Future<void> clearAll() async {
    state = const [];
    await ref.read(storageRepositoryProvider).clearCpPlans();
  }
}

final cpPlansProvider = NotifierProvider<CpPlansNotifier, List<CpPlan>>(CpPlansNotifier.new);

// ---------- Async Content Futures ----------
final languagesCatalogProvider = FutureProvider<List<LanguageMeta>>((ref) {
  return ref.read(contentRepositoryProvider).loadLanguages();
});

final cpTopicsProvider = FutureProvider<List<CpTopic>>((ref) {
  return ref.read(contentRepositoryProvider).loadCpTopics();
});

// ---------- Computed Navigation & Dashboard Providers ----------
class ShellTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int idx) => state = idx;
}

final shellTabProvider = NotifierProvider<ShellTabNotifier, int>(ShellTabNotifier.new);

final overallStreakProvider = Provider<int>((ref) {
  final activity = ref.watch(activityProvider);
  final activeDays = activity.entries.where((e) => e.value > 0).map((e) => e.key);
  return StudyDateUtils.computeStreak(activeDays);
});
