import 'lesson_module.dart';

enum PlanStatus { active, paused, completed }

enum TaskKind { lesson, practice, quiz, project }

class DailyTaskItem {
  final String id;
  final String moduleId;
  final String languageId;
  final String title;
  final TaskKind kind;
  final int dayNumber;
  final int estimatedMinutes;

  const DailyTaskItem({
    required this.id,
    required this.moduleId,
    required this.languageId,
    required this.title,
    required this.kind,
    required this.dayNumber,
    required this.estimatedMinutes,
  });

  factory DailyTaskItem.fromJson(Map<String, dynamic> json) {
    final kindStr = (json['kind'] as String?) ?? 'lesson';
    final kind = TaskKind.values.firstWhere((e) => e.name == kindStr, orElse: () => TaskKind.lesson);
    return DailyTaskItem(
      id: json['id'] as String,
      moduleId: json['moduleId'] as String,
      languageId: (json['languageId'] as String?) ?? '',
      title: json['title'] as String,
      kind: kind,
      dayNumber: (json['dayNumber'] as int?) ?? 1,
      estimatedMinutes: (json['estimatedMinutes'] as int?) ?? 45,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'moduleId': moduleId,
        'languageId': languageId,
        'title': title,
        'kind': kind.name,
        'dayNumber': dayNumber,
        'estimatedMinutes': estimatedMinutes,
      };
}

class PlanModuleSummary {
  final String id;
  final String languageId;
  final String title;
  final String level;
  final double hours;
  final bool optional;

  const PlanModuleSummary({
    required this.id,
    required this.languageId,
    required this.title,
    required this.level,
    required this.hours,
    required this.optional,
  });

  factory PlanModuleSummary.fromLesson(LessonModule mod) => PlanModuleSummary(
        id: mod.id,
        languageId: mod.languageId,
        title: mod.title,
        level: mod.level,
        hours: mod.hours,
        optional: mod.optional,
      );

  factory PlanModuleSummary.fromJson(Map<String, dynamic> json) => PlanModuleSummary(
        id: json['id'] as String,
        languageId: (json['languageId'] as String?) ?? '',
        title: json['title'] as String,
        level: (json['level'] as String?) ?? 'beginner',
        hours: ((json['hours'] as num?) ?? 1.5).toDouble(),
        optional: (json['optional'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'languageId': languageId,
        'title': title,
        'level': level,
        'hours': hours,
        'optional': optional,
      };
}

class StudyPlan {
  final String id;
  final String name;
  final String languageId;
  final String languageName;
  final String level;
  final int durationDays;
  final DateTime startDate;
  final List<PlanModuleSummary> modules;
  final List<DailyTaskItem> tasks;
  final Set<String> completedModuleIds;
  final Set<String> completedTaskIds;
  final Map<String, int> quizScores; // moduleId -> best score out of quiz length
  final PlanStatus status;

  const StudyPlan({
    required this.id,
    required this.name,
    required this.languageId,
    required this.languageName,
    required this.level,
    required this.durationDays,
    required this.startDate,
    required this.modules,
    required this.tasks,
    required this.completedModuleIds,
    required this.completedTaskIds,
    required this.quizScores,
    required this.status,
  });

  double get progress {
    if (modules.isEmpty) return 0.0;
    return (completedModuleIds.length / modules.length).clamp(0.0, 1.0);
  }

  List<DailyTaskItem> tasksForDay(int dayNumber) =>
      tasks.where((t) => t.dayNumber == dayNumber).toList();

  StudyPlan copyWith({
    String? name,
    int? durationDays,
    DateTime? startDate,
    List<PlanModuleSummary>? modules,
    List<DailyTaskItem>? tasks,
    Set<String>? completedModuleIds,
    Set<String>? completedTaskIds,
    Map<String, int>? quizScores,
    PlanStatus? status,
  }) {
    return StudyPlan(
      id: id,
      name: name ?? this.name,
      languageId: languageId,
      languageName: languageName,
      level: level,
      durationDays: durationDays ?? this.durationDays,
      startDate: startDate ?? this.startDate,
      modules: modules ?? this.modules,
      tasks: tasks ?? this.tasks,
      completedModuleIds: completedModuleIds ?? this.completedModuleIds,
      completedTaskIds: completedTaskIds ?? this.completedTaskIds,
      quizScores: quizScores ?? this.quizScores,
      status: status ?? this.status,
    );
  }

  factory StudyPlan.fromJson(Map<String, dynamic> json) {
    final statusStr = (json['status'] as String?) ?? 'active';
    final status = PlanStatus.values.firstWhere((s) => s.name == statusStr, orElse: () => PlanStatus.active);
    return StudyPlan(
      id: json['id'] as String,
      name: json['name'] as String,
      languageId: json['languageId'] as String,
      languageName: (json['languageName'] as String?) ?? (json['languageId'] as String),
      level: (json['level'] as String?) ?? 'beginner',
      durationDays: (json['durationDays'] as int?) ?? 30,
      startDate: DateTime.parse(json['startDate'] as String),
      modules: ((json['modules'] as List<dynamic>?) ?? const [])
          .map((e) => PlanModuleSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      tasks: ((json['tasks'] as List<dynamic>?) ?? const [])
          .map((e) => DailyTaskItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      completedModuleIds: ((json['completedModuleIds'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toSet(),
      completedTaskIds: ((json['completedTaskIds'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toSet(),
      quizScores: ((json['quizScores'] as Map<String, dynamic>?) ?? const {})
          .map((k, v) => MapEntry(k, (v as num).toInt())),
      status: status,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'languageId': languageId,
        'languageName': languageName,
        'level': level,
        'durationDays': durationDays,
        'startDate': startDate.toIso8601String(),
        'modules': modules.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'completedModuleIds': completedModuleIds.toList(),
        'completedTaskIds': completedTaskIds.toList(),
        'quizScores': quizScores,
        'status': status.name,
      };
}
