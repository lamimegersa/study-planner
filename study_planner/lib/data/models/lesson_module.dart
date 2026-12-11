class LanguageMeta {
  final String id;
  final String name;
  final String type; // language | framework | runtime
  final String? prerequisite;
  final bool available;
  final List<String> levels;
  final String dataFile;

  const LanguageMeta({
    required this.id,
    required this.name,
    required this.type,
    required this.prerequisite,
    required this.available,
    required this.levels,
    required this.dataFile,
  });

  factory LanguageMeta.fromJson(Map<String, dynamic> json) {
    return LanguageMeta(
      id: json['id'] as String,
      name: json['name'] as String,
      type: (json['type'] as String?) ?? 'language',
      prerequisite: json['prerequisite'] as String?,
      available: (json['available'] as bool?) ?? true,
      levels: ((json['levels'] as List<dynamic>?) ?? const ['beginner', 'intermediate', 'advanced'])
          .map((e) => e.toString())
          .toList(),
      dataFile: json['dataFile'] as String,
    );
  }
}

class LessonSection {
  final String heading;
  final String content;
  final List<String> mistakes;
  final List<String> tips;

  const LessonSection({
    required this.heading,
    required this.content,
    required this.mistakes,
    required this.tips,
  });

  factory LessonSection.fromJson(Map<String, dynamic> json) {
    return LessonSection(
      heading: (json['heading'] as String?) ?? 'Overview',
      content: (json['content'] as String?) ?? '',
      mistakes: ((json['mistakes'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
      tips: ((json['tips'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'heading': heading,
        'content': content,
        'mistakes': mistakes,
        'tips': tips,
      };
}

class CodeExample {
  final String title;
  final String code;
  final String output;
  final String explanation;

  const CodeExample({
    required this.title,
    required this.code,
    required this.output,
    required this.explanation,
  });

  factory CodeExample.fromJson(Map<String, dynamic> json) {
    return CodeExample(
      title: (json['title'] as String?) ?? 'Example',
      code: (json['code'] as String?) ?? '',
      output: (json['output'] as String?) ?? '',
      explanation: (json['explanation'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'code': code,
        'output': output,
        'explanation': explanation,
      };
}

class PracticeExercise {
  final String difficulty;
  final String question;
  final String hint;
  final String solution;

  const PracticeExercise({
    required this.difficulty,
    required this.question,
    required this.hint,
    required this.solution,
  });

  factory PracticeExercise.fromJson(Map<String, dynamic> json) {
    return PracticeExercise(
      difficulty: (json['difficulty'] as String?) ?? 'medium',
      question: (json['question'] as String?) ?? '',
      hint: (json['hint'] as String?) ?? '',
      solution: (json['solution'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'difficulty': difficulty,
        'question': question,
        'hint': hint,
        'solution': solution,
      };
}

class MiniChallenge {
  final String title;
  final String description;
  final String solution;

  const MiniChallenge({
    required this.title,
    required this.description,
    required this.solution,
  });

  factory MiniChallenge.fromJson(Map<String, dynamic> json) {
    return MiniChallenge(
      title: (json['title'] as String?) ?? 'Mini Challenge',
      description: (json['description'] as String?) ?? '',
      solution: (json['solution'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'solution': solution,
      };
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answerIndex;
  final String explanation;

  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.explanation,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) {
    return QuizQuestion(
      question: (json['q'] as String?) ?? (json['question'] as String?) ?? '',
      options: ((json['options'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
      answerIndex: (json['answer'] as int?) ?? 0,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'q': question,
        'options': options,
        'answer': answerIndex,
        'explanation': explanation,
      };
}

class LessonModule {
  final String id;
  final String languageId;
  final String title;
  final String level;
  final double hours;
  final bool optional;
  final List<String> objectives;
  final List<LessonSection> sections;
  final List<CodeExample> examples;
  final List<PracticeExercise> exercises;
  final MiniChallenge? challenge;
  final List<QuizQuestion> quiz;
  final List<String> cheatsheet;

  const LessonModule({
    required this.id,
    required this.languageId,
    required this.title,
    required this.level,
    required this.hours,
    required this.optional,
    required this.objectives,
    required this.sections,
    required this.examples,
    required this.exercises,
    this.challenge,
    required this.quiz,
    required this.cheatsheet,
  });

  factory LessonModule.fromJson(Map<String, dynamic> json, {String languageId = ''}) {
    final challengeRaw = json['challenge'];
    return LessonModule(
      id: json['id'] as String,
      languageId: (json['languageId'] as String?) ?? (json['techId'] as String?) ?? languageId,
      title: (json['title'] as String?) ?? 'Untitled Module',
      level: ((json['level'] as String?) ?? 'beginner').toLowerCase(),
      hours: ((json['hours'] as num?) ?? 1.5).toDouble(),
      optional: (json['optional'] as bool?) ?? false,
      objectives: ((json['objectives'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
      sections: ((json['sections'] as List<dynamic>?) ?? const [])
          .map((e) => LessonSection.fromJson(e as Map<String, dynamic>))
          .toList(),
      examples: ((json['examples'] as List<dynamic>?) ?? const [])
          .map((e) => CodeExample.fromJson(e as Map<String, dynamic>))
          .toList(),
      exercises: ((json['exercises'] as List<dynamic>?) ?? const [])
          .map((e) => PracticeExercise.fromJson(e as Map<String, dynamic>))
          .toList(),
      challenge: challengeRaw is Map<String, dynamic> ? MiniChallenge.fromJson(challengeRaw) : null,
      quiz: ((json['quiz'] as List<dynamic>?) ?? const [])
          .map((e) => QuizQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      cheatsheet: ((json['cheatsheet'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'languageId': languageId,
        'title': title,
        'level': level,
        'hours': hours,
        'optional': optional,
        'objectives': objectives,
        'sections': sections.map((e) => e.toJson()).toList(),
        'examples': examples.map((e) => e.toJson()).toList(),
        'exercises': exercises.map((e) => e.toJson()).toList(),
        if (challenge != null) 'challenge': challenge!.toJson(),
        'quiz': quiz.map((e) => e.toJson()).toList(),
        'cheatsheet': cheatsheet,
      };
}

class LanguageCurriculum {
  final String languageId;
  final String technology;
  final String type;
  final String? prerequisite;
  final List<LessonModule> modules;

  const LanguageCurriculum({
    required this.languageId,
    required this.technology,
    required this.type,
    this.prerequisite,
    required this.modules,
  });

  factory LanguageCurriculum.fromJson(String languageId, Map<String, dynamic> json) {
    final rawMods = (json['modules'] as List<dynamic>?) ?? const [];
    return LanguageCurriculum(
      languageId: languageId,
      technology: (json['technology'] as String?) ?? languageId,
      type: (json['type'] as String?) ?? 'language',
      prerequisite: json['prerequisite'] as String?,
      modules: rawMods
          .map((e) => LessonModule.fromJson(e as Map<String, dynamic>, languageId: languageId))
          .toList(),
    );
  }
}
