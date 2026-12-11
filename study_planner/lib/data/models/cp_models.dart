class CpProblem {
  final String id;
  final String title;
  final String platform; // leetcode | codeforces
  final String link;
  final String difficulty; // easy | medium | hard | 800..1800
  final String tag;
  final String level; // beginner | intermediate | advanced

  const CpProblem({
    required this.id,
    required this.title,
    required this.platform,
    required this.link,
    required this.difficulty,
    required this.tag,
    required this.level,
  });

  factory CpProblem.fromJson(Map<String, dynamic> json, {String fallbackTag = ''}) {
    final title = json['title'] as String;
    final platform = ((json['platform'] as String?) ?? 'leetcode').toLowerCase();
    final tag = ((json['tag'] as String?) ?? fallbackTag).toLowerCase();
    final generatedId = (json['id'] as String?) ??
        '${platform}_${tag}_${title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
    return CpProblem(
      id: generatedId,
      title: title,
      platform: platform,
      link: (json['link'] as String?) ?? '',
      difficulty: (json['difficulty'] as String?) ?? 'easy',
      tag: tag,
      level: ((json['level'] as String?) ?? 'beginner').toLowerCase(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'platform': platform,
        'link': link,
        'difficulty': difficulty,
        'tag': tag,
        'level': level,
      };
}

class CpTopic {
  final String id;
  final String title;
  final String note;
  final List<CpProblem> problems;

  const CpTopic({
    required this.id,
    required this.title,
    required this.note,
    required this.problems,
  });

  factory CpTopic.fromJson(Map<String, dynamic> json) {
    final topicId = json['id'] as String;
    return CpTopic(
      id: topicId,
      title: (json['title'] as String?) ?? topicId,
      note: (json['note'] as String?) ?? '',
      problems: ((json['problems'] as List<dynamic>?) ?? const [])
          .map((e) => CpProblem.fromJson(e as Map<String, dynamic>, fallbackTag: topicId))
          .toList(),
    );
  }
}

class CpDailyScheduleItem {
  final int dayNumber;
  final List<String> problemIds;
  final bool isMockContest;

  const CpDailyScheduleItem({
    required this.dayNumber,
    required this.problemIds,
    this.isMockContest = false,
  });

  factory CpDailyScheduleItem.fromJson(Map<String, dynamic> json) => CpDailyScheduleItem(
        dayNumber: (json['dayNumber'] as int?) ?? 1,
        problemIds: ((json['problemIds'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
        isMockContest: (json['isMockContest'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'dayNumber': dayNumber,
        'problemIds': problemIds,
        'isMockContest': isMockContest,
      };
}

class CpPlan {
  final String id;
  final String name;
  final String platform; // leetcode | codeforces | both
  final String level; // beginner | intermediate | advanced
  final int durationDays;
  final int dailyGoal;
  final String solvingLanguage;
  final DateTime startDate;
  final List<CpProblem> problems;
  final List<CpDailyScheduleItem> schedule;
  final Set<String> completedProblemIds;

  const CpPlan({
    required this.id,
    required this.name,
    required this.platform,
    required this.level,
    required this.durationDays,
    required this.dailyGoal,
    required this.solvingLanguage,
    required this.startDate,
    required this.problems,
    required this.schedule,
    required this.completedProblemIds,
  });

  double get progress => problems.isEmpty ? 0.0 : (completedProblemIds.length / problems.length).clamp(0.0, 1.0);

  CpPlan copyWith({
    Set<String>? completedProblemIds,
    List<CpDailyScheduleItem>? schedule,
    String? name,
  }) {
    return CpPlan(
      id: id,
      name: name ?? this.name,
      platform: platform,
      level: level,
      durationDays: durationDays,
      dailyGoal: dailyGoal,
      solvingLanguage: solvingLanguage,
      startDate: startDate,
      problems: problems,
      schedule: schedule ?? this.schedule,
      completedProblemIds: completedProblemIds ?? this.completedProblemIds,
    );
  }

  factory CpPlan.fromJson(Map<String, dynamic> json) => CpPlan(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? 'CP Practice Plan',
        platform: (json['platform'] as String?) ?? 'both',
        level: (json['level'] as String?) ?? 'beginner',
        durationDays: (json['durationDays'] as int?) ?? 30,
        dailyGoal: (json['dailyGoal'] as int?) ?? 2,
        solvingLanguage: (json['solvingLanguage'] as String?) ?? 'Python',
        startDate: DateTime.parse(json['startDate'] as String),
        problems: ((json['problems'] as List<dynamic>?) ?? const [])
            .map((e) => CpProblem.fromJson(e as Map<String, dynamic>))
            .toList(),
        schedule: ((json['schedule'] as List<dynamic>?) ?? const [])
            .map((e) => CpDailyScheduleItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        completedProblemIds:
            ((json['completedProblemIds'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toSet(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'platform': platform,
        'level': level,
        'durationDays': durationDays,
        'dailyGoal': dailyGoal,
        'solvingLanguage': solvingLanguage,
        'startDate': startDate.toIso8601String(),
        'problems': problems.map((e) => e.toJson()).toList(),
        'schedule': schedule.map((e) => e.toJson()).toList(),
        'completedProblemIds': completedProblemIds.toList(),
      };
}
