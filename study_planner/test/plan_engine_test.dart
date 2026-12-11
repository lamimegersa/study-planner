import 'package:flutter_test/flutter_test.dart';
import 'package:study_planner/core/utils/date_utils.dart';
import 'package:study_planner/data/engine/plan_engine.dart';
import 'package:study_planner/data/models/cp_models.dart';
import 'package:study_planner/data/models/lesson_module.dart';
import 'package:study_planner/data/models/study_plan.dart';
import 'package:study_planner/data/repositories/content_repository.dart';

LanguageCurriculum _sampleCurriculum({String langId = 'python', String name = 'Python'}) {
  final mods = <LessonModule>[
    for (var i = 1; i <= 8; i++)
      LessonModule(
        id: '${langId}_b_$i',
        languageId: langId,
        title: '$name Basics $i',
        level: 'beginner',
        hours: 2.0,
        optional: i % 4 == 0,
        objectives: const ['Obj 1', 'Obj 2', 'Obj 3'],
        sections: const [
          LessonSection(
            heading: 'Intro',
            content: 'Detailed explanation of module concepts.',
            mistakes: ['M1'],
            tips: ['T1'],
          ),
        ],
        examples: const [
          CodeExample(
            title: 'Sample',
            code: 'print("hello")',
            output: 'hello',
            explanation: 'Prints hello.',
          ),
        ],
        exercises: const [
          PracticeExercise(difficulty: 'easy', question: 'Q1', hint: 'H1', solution: 'S1'),
        ],
        quiz: const [
          QuizQuestion(
            question: 'What prints hello?',
            options: ['print("hello")', 'echo', 'put', 'log'],
            answerIndex: 0,
            explanation: 'print outputs to stdout.',
          ),
        ],
        cheatsheet: const ['print() writes output'],
      ),
    for (var i = 1; i <= 4; i++)
      LessonModule(
        id: '${langId}_i_$i',
        languageId: langId,
        title: '$name Intermediate $i',
        level: 'intermediate',
        hours: 2.5,
        optional: false,
        objectives: const ['Obj'],
        sections: const [],
        examples: const [],
        exercises: const [],
        quiz: const [],
        cheatsheet: const [],
      ),
  ];

  return LanguageCurriculum(
    languageId: langId,
    technology: name,
    type: 'language',
    modules: mods,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlanEngine.generateStudyPlan', () {
    test('30-day sprint drops optional modules and fits days cleanly', () {
      final curriculum = _sampleCurriculum();
      final plan = PlanEngine.generateStudyPlan(
        id: 'p1',
        curriculum: curriculum,
        level: 'beginner',
        durationDays: 30,
        startDate: DateTime(2026, 12, 1),
      );

      expect(plan.modules.any((m) => m.optional), isFalse);
      expect(plan.modules.length, 6);
      expect(plan.tasks, isNotEmpty);
      expect(plan.tasks.every((t) => t.dayNumber >= 1 && t.dayNumber <= 30), isTrue);
      expect(plan.status, PlanStatus.active);
    });

    test('60-day and 90-day plans include all modules for chosen level', () {
      final curriculum = _sampleCurriculum();
      for (final days in [60, 90]) {
        final plan = PlanEngine.generateStudyPlan(
          id: 'p_$days',
          curriculum: curriculum,
          level: 'beginner',
          durationDays: days,
        );
        expect(plan.modules.length, 8);
        expect(plan.modules.every((m) => m.level == 'beginner'), isTrue);
        expect(plan.tasks.every((t) => t.dayNumber >= 1 && t.dayNumber <= days), isTrue);
      }
    });

    test('supports multiple independent plans without interference', () {
      final py = PlanEngine.generateStudyPlan(
        id: 'plan_py',
        curriculum: _sampleCurriculum(langId: 'python', name: 'Python'),
        level: 'beginner',
        durationDays: 30,
      );
      final java = PlanEngine.generateStudyPlan(
        id: 'plan_java',
        curriculum: _sampleCurriculum(langId: 'java', name: 'Java'),
        level: 'intermediate',
        durationDays: 60,
      );

      expect(py.id, isNot(java.id));
      expect(py.languageId, 'python');
      expect(java.languageId, 'java');
      expect(java.level, 'intermediate');
      expect(java.modules.length, 4);
    });
  });

  group('PlanEngine rescheduling & behind detection', () {
    test('detects behind days and reschedules remaining modules onto future days', () {
      final curriculum = _sampleCurriculum();
      final start = DateTime(2026, 12, 1);
      var plan = PlanEngine.generateStudyPlan(
        id: 'p_behind',
        curriculum: curriculum,
        level: 'beginner',
        durationDays: 30,
        startDate: start,
      );

      // Complete module 1 cleanly.
      final mod1 = plan.modules.first.id;
      final mod1Tasks = plan.tasks.where((t) => t.moduleId == mod1).map((t) => t.id).toSet();
      plan = plan.copyWith(
        completedModuleIds: {mod1},
        completedTaskIds: mod1Tasks,
      );

      // Suppose today is Day 12 -> earlier days have uncompleted tasks.
      final day12Now = start.add(const Duration(days: 11));
      final behind = PlanEngine.countBehindDays(plan, now: day12Now);
      expect(behind, greaterThan(0));

      final rescheduled = PlanEngine.rescheduleRemainingModules(plan, now: day12Now);
      final remainingTasks = rescheduled.tasks.where((t) => !rescheduled.completedTaskIds.contains(t.id));
      expect(remainingTasks, isNotEmpty);
      expect(remainingTasks.every((t) => t.dayNumber >= 12 && t.dayNumber <= 30), isTrue);
      expect(rescheduled.completedModuleIds, contains(mod1));
      expect(PlanEngine.countBehindDays(rescheduled, now: day12Now), 0);
    });
  });

  group('PlanEngine.generateCpPlan & Streaks', () {
    test('generates independent CP schedule filtered by platform and level', () {
      final topics = [
        const CpTopic(
          id: 'arrays',
          title: 'Arrays',
          note: 'Notes',
          problems: [
            CpProblem(
              id: 'lc1',
              title: 'Two Sum',
              platform: 'leetcode',
              link: 'https://leetcode.com/problems/two-sum/',
              difficulty: 'easy',
              tag: 'arrays',
              level: 'beginner',
            ),
            CpProblem(
              id: 'cf1',
              title: 'Team',
              platform: 'codeforces',
              link: 'https://codeforces.com/problemset/problem/231/A',
              difficulty: '800',
              tag: 'arrays',
              level: 'beginner',
            ),
            CpProblem(
              id: 'lc2',
              title: '3Sum',
              platform: 'leetcode',
              link: 'https://leetcode.com/problems/3sum/',
              difficulty: 'medium',
              tag: 'arrays',
              level: 'intermediate',
            ),
          ],
        ),
      ];

      final cpPlan = PlanEngine.generateCpPlan(
        id: 'cp1',
        topics: topics,
        platform: 'leetcode',
        level: 'beginner',
        durationDays: 30,
        dailyGoal: 2,
        solvingLanguage: 'Python',
      );

      expect(cpPlan.problems.length, 1);
      expect(cpPlan.problems.single.platform, 'leetcode');
      expect(cpPlan.schedule, isNotEmpty);
    });

    test('computes consecutive study streak accurately', () {
      final today = DateTime(2026, 12, 11);
      final keys = [
        StudyDateUtils.isoDayKey(today),
        StudyDateUtils.isoDayKey(today.subtract(const Duration(days: 1))),
        StudyDateUtils.isoDayKey(today.subtract(const Duration(days: 2))),
        StudyDateUtils.isoDayKey(today.subtract(const Duration(days: 5))),
      ];
      expect(StudyDateUtils.computeStreak(keys, now: today), 3);
    });
  });

  group('Bundled ContentRepository verification', () {
    test('loads index.json with 8 Ready languages + Coming soon languages and valid CP topics', () async {
      final repo = ContentRepository();
      final languages = await repo.loadLanguages();
      final readyIds = languages.where((l) => l.available).map((l) => l.id).toSet();
      final comingSoonIds = languages.where((l) => !l.available).map((l) => l.id).toSet();

      expect(readyIds, containsAll(['python', 'java', 'javascript', 'dart', 'php', 'react', 'nodejs', 'flutter']));
      expect(comingSoonIds, containsAll(['typescript', 'c', 'cpp', 'csharp', 'go', 'kotlin']));

      for (final id in readyIds) {
        final curriculum = await repo.loadCurriculum(id);
        expect(curriculum.modules, isNotEmpty, reason: 'Curriculum $id has no modules');
        for (final level in ['beginner', 'intermediate', 'advanced']) {
          expect(
            curriculum.modules.any((m) => m.level == level),
            isTrue,
            reason: '$id missing $level modules',
          );
        }
      }

      final topics = await repo.loadCpTopics();
      expect(topics.length, greaterThanOrEqualTo(10));
      expect(topics.every((t) => t.problems.isNotEmpty), isTrue);
    });
  });
}
