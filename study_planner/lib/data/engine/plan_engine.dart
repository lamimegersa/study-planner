import 'dart:math' as math;
import '../../core/utils/date_utils.dart';
import '../models/cp_models.dart';
import '../models/lesson_module.dart';
import '../models/study_plan.dart';

class PlanEngine {
  PlanEngine._();

  /// Generates a complete [StudyPlan] by filtering [curriculum] to [level],
  /// scaling optional modules to fit [durationDays], and distributing lesson,
  /// practice, and quiz tasks cleanly across `[1..durationDays]`.
  static StudyPlan generateStudyPlan({
    required String id,
    required LanguageCurriculum curriculum,
    required String level,
    required int durationDays,
    String? customName,
    DateTime? startDate,
  }) {
    final normalizedLevel = level.toLowerCase();
    final safeDays = durationDays.clamp(1, 365);
    final levelModules = curriculum.modules
        .where((m) => m.level.toLowerCase() == normalizedLevel)
        .toList();

    final sourceModules = levelModules.isNotEmpty ? levelModules : curriculum.modules;
    if (sourceModules.isEmpty) {
      throw StateError('No modules found for ${curriculum.technology} ($level)');
    }

    // 30-day sprint drops optional modules when there are non-optional core modules.
    final List<LessonModule> selected;
    if (safeDays <= 30) {
      final coreOnly = sourceModules.where((m) => !m.optional).toList();
      selected = coreOnly.isNotEmpty ? coreOnly : List<LessonModule>.from(sourceModules);
    } else {
      selected = List<LessonModule>.from(sourceModules);
    }

    final tasks = _distributeModulesAcrossDays(
      modules: selected.map(PlanModuleSummary.fromLesson).toList(),
      totalDays: safeDays,
      startDay: 1,
      idPrefix: id,
    );

    final effectiveName = (customName != null && customName.trim().isNotEmpty)
        ? customName.trim()
        : '${curriculum.technology} ${_capitalize(normalizedLevel)} (${safeDays}d)';

    return StudyPlan(
      id: id,
      name: effectiveName,
      languageId: curriculum.languageId,
      languageName: curriculum.technology,
      level: normalizedLevel,
      durationDays: safeDays,
      startDate: StudyDateUtils.dateOnly(startDate ?? DateTime.now()),
      modules: selected.map(PlanModuleSummary.fromLesson).toList(),
      tasks: tasks,
      completedModuleIds: const <String>{},
      completedTaskIds: const <String>{},
      quizScores: const <String, int>{},
      status: PlanStatus.active,
    );
  }

  /// Counts how many past plan days (before today) still have unfinished tasks.
  static int countBehindDays(StudyPlan plan, {DateTime? now}) {
    final currentDay = StudyDateUtils.planDayNumber(plan.startDate, now: now);
    if (currentDay <= 1) return 0;

    final missedDays = <int>{};
    for (final task in plan.tasks) {
      if (task.dayNumber < currentDay && !plan.completedTaskIds.contains(task.id)) {
        missedDays.add(task.dayNumber);
      }
    }
    return missedDays.length;
  }

  /// Redistributes all remaining uncompleted tasks from missed days evenly
  /// from [currentDay..durationDays] while keeping already-completed tasks intact.
  static StudyPlan rescheduleRemainingModules(StudyPlan plan, {DateTime? now}) {
    final currentDay = StudyDateUtils.planDayNumber(plan.startDate, now: now).clamp(1, plan.durationDays);
    final completedTasks = plan.tasks.where((t) => plan.completedTaskIds.contains(t.id)).toList();

    final unfinishedModules = plan.modules
        .where((m) => !plan.completedModuleIds.contains(m.id))
        .toList();

    if (unfinishedModules.isEmpty) {
      return plan.copyWith(status: PlanStatus.completed);
    }

    final remainingDays = math.max(1, plan.durationDays - currentDay + 1);
    final rebuiltTasks = _distributeModulesAcrossDays(
      modules: unfinishedModules,
      totalDays: remainingDays,
      startDay: currentDay,
      idPrefix: '${plan.id}_r$currentDay',
    );

    // Avoid duplicating task IDs or tasks for modules whose lesson task was already completed cleanly.
    final finishedModuleIds = plan.completedModuleIds;
    final filteredNewTasks = rebuiltTasks.where((t) => !finishedModuleIds.contains(t.moduleId)).toList();

    return plan.copyWith(
      tasks: [...completedTasks, ...filteredNewTasks],
    );
  }

  static List<DailyTaskItem> _distributeModulesAcrossDays({
    required List<PlanModuleSummary> modules,
    required int totalDays,
    required int startDay,
    required String idPrefix,
  }) {
    if (modules.isEmpty) return const [];

    // Build granular study tasks per module: Lesson + Practice (+ Quiz if substantial).
    final units = <({PlanModuleSummary mod, String suffix, String label, TaskKind kind, int mins})>[];
    for (var i = 0; i < modules.length; i++) {
      final m = modules[i];
      final isProject = m.title.toLowerCase().contains('project');
      final totalMins = math.max(30, (m.hours * 60).round());
      final lessonMins = math.max(20, (totalMins * 0.5).round());
      final practiceMins = math.max(15, (totalMins * 0.35).round());

      units.add((
        mod: m,
        suffix: 'lesson',
        label: isProject ? 'Build: ${m.title}' : 'Read: ${m.title}',
        kind: isProject ? TaskKind.project : TaskKind.lesson,
        mins: lessonMins,
      ));
      units.add((
        mod: m,
        suffix: 'practice',
        label: 'Practice: ${m.title}',
        kind: TaskKind.practice,
        mins: practiceMins,
      ));
      units.add((
        mod: m,
        suffix: 'quiz',
        label: 'Quiz: ${m.title}',
        kind: TaskKind.quiz,
        mins: 15,
      ));
    }

    final result = <DailyTaskItem>[];
    final dayTasksCount = <int, int>{};

    for (var idx = 0; idx < units.length; idx++) {
      final u = units[idx];
      // Proportional placement across [startDay .. startDay + totalDays - 1].
      var dayOffset = ((idx * totalDays) / units.length).floor().clamp(0, totalDays - 1);
      var targetDay = startDay + dayOffset;

      // Smoothly bump forward if a day exceeds 3 tasks and space remains later.
      while ((dayTasksCount[targetDay] ?? 0) >= 3 && dayOffset < totalDays - 1) {
        dayOffset++;
        targetDay = startDay + dayOffset;
      }

      dayTasksCount[targetDay] = (dayTasksCount[targetDay] ?? 0) + 1;
      result.add(
        DailyTaskItem(
          id: '${idPrefix}_${u.mod.id}_${u.suffix}',
          moduleId: u.mod.id,
          languageId: u.mod.languageId,
          title: u.label,
          kind: u.kind,
          dayNumber: targetDay,
          estimatedMinutes: u.mins,
        ),
      );
    }

    return result;
  }

  /// Generates an independent Competitive Programming practice plan.
  static CpPlan generateCpPlan({
    required String id,
    required List<CpTopic> topics,
    required String platform, // leetcode | codeforces | both
    required String level, // beginner | intermediate | advanced
    required int durationDays,
    required int dailyGoal,
    required String solvingLanguage,
    DateTime? startDate,
  }) {
    final normPlatform = platform.toLowerCase();
    final normLevel = level.toLowerCase();
    final safeDays = durationDays.clamp(1, 365);
    final safeGoal = dailyGoal.clamp(1, 10);

    final matched = <CpProblem>[];
    for (final topic in topics) {
      for (final p in topic.problems) {
        final platMatch = normPlatform == 'both' || p.platform == normPlatform;
        final lvlMatch = p.level == normLevel;
        if (platMatch && lvlMatch) matched.add(p);
      }
    }

    // Fallback gracefully if a chosen platform/level combination is thin.
    if (matched.isEmpty) {
      for (final topic in topics) {
        for (final p in topic.problems) {
          if (normPlatform == 'both' || p.platform == normPlatform) {
            matched.add(p);
          }
        }
      }
    }

    final schedule = <CpDailyScheduleItem>[];
    var cursor = 0;
    for (var day = 1; day <= safeDays && cursor < matched.length; day++) {
      final slice = <String>[];
      while (slice.length < safeGoal && cursor < matched.length) {
        slice.add(matched[cursor].id);
        cursor++;
      }
      final isContestDay = day > safeDays - 7 && day % 3 == 0;
      schedule.add(
        CpDailyScheduleItem(
          dayNumber: day,
          problemIds: slice,
          isMockContest: isContestDay,
        ),
      );
    }

    final platTitle = normPlatform == 'both' ? 'LC + CF' : _capitalize(normPlatform);
    return CpPlan(
      id: id,
      name: '$platTitle ${_capitalize(normLevel)} ($solvingLanguage • ${safeDays}d)',
      platform: normPlatform,
      level: normLevel,
      durationDays: safeDays,
      dailyGoal: safeGoal,
      solvingLanguage: solvingLanguage,
      startDate: StudyDateUtils.dateOnly(startDate ?? DateTime.now()),
      problems: matched,
      schedule: schedule,
      completedProblemIds: const <String>{},
    );
  }

  static String _capitalize(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
