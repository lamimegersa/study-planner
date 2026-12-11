import 'dart:convert';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import '../models/assistant_models.dart';
import '../models/cp_models.dart';
import '../models/lesson_module.dart';

class ContentRepository {
  final AssetBundle _bundle;
  List<LanguageMeta>? _languagesCache;
  final Map<String, LanguageCurriculum> _curriculumCache = {};
  List<CpTopic>? _cpTopicsCache;

  ContentRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  Future<List<LanguageMeta>> loadLanguages() async {
    if (_languagesCache != null) return _languagesCache!;
    final raw = await _bundle.loadString('assets/data/index.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['learn'] as List<dynamic>? ?? const [])
        .map((e) => LanguageMeta.fromJson(e as Map<String, dynamic>))
        .toList();
    _languagesCache = list;
    return list;
  }

  Future<LanguageCurriculum> loadCurriculum(String languageId) async {
    if (_curriculumCache.containsKey(languageId)) {
      return _curriculumCache[languageId]!;
    }
    final languages = await loadLanguages();
    final meta = languages.firstWhere(
      (l) => l.id == languageId,
      orElse: () => LanguageMeta(
        id: languageId,
        name: languageId,
        type: 'language',
        prerequisite: null,
        available: true,
        levels: const ['beginner', 'intermediate', 'advanced'],
        dataFile: 'data/learn/$languageId.json',
      ),
    );
    final assetPath = meta.dataFile.startsWith('assets/') ? meta.dataFile : 'assets/${meta.dataFile}';
    final raw = await _bundle.loadString(assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final curriculum = LanguageCurriculum.fromJson(languageId, json);
    _curriculumCache[languageId] = curriculum;
    return curriculum;
  }

  Future<LessonModule?> loadModule(String languageId, String moduleId) async {
    final curriculum = await loadCurriculum(languageId);
    for (final m in curriculum.modules) {
      if (m.id == moduleId) return m;
    }
    return null;
  }

  Future<List<CpTopic>> loadCpTopics() async {
    if (_cpTopicsCache != null) return _cpTopicsCache!;
    final raw = await _bundle.loadString('assets/data/cp/topics.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final topics = (map['topics'] as List<dynamic>? ?? const [])
        .map((e) => CpTopic.fromJson(e as Map<String, dynamic>))
        .toList();
    _cpTopicsCache = topics;
    return topics;
  }

  /// Local keyword-scored RAG lookup over available built-in lesson modules.
  Future<List<RagCitation>> searchLessons(
    String query, {
    List<String>? preferredLanguages,
    int topK = 3,
  }) async {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9+#]+'))
        .where((t) => t.length >= 2)
        .toSet();
    if (tokens.isEmpty) return const [];

    final langs = await loadLanguages();
    final targetIds = (preferredLanguages != null && preferredLanguages.isNotEmpty)
        ? preferredLanguages
        : langs.where((l) => l.available).map((l) => l.id).toList();

    final scored = <({int score, RagCitation citation})>[];
    for (final langId in targetIds) {
      LanguageCurriculum curriculum;
      try {
        curriculum = await loadCurriculum(langId);
      } catch (_) {
        continue;
      }
      for (final mod in curriculum.modules) {
        var score = 0;
        final titleLow = mod.title.toLowerCase();
        for (final tok in tokens) {
          if (titleLow.contains(tok)) score += 6;
          if (langId == tok || curriculum.technology.toLowerCase() == tok) score += 4;
          for (final obj in mod.objectives) {
            if (obj.toLowerCase().contains(tok)) score += 2;
          }
          for (final sec in mod.sections) {
            if (sec.heading.toLowerCase().contains(tok)) score += 3;
            if (sec.content.toLowerCase().contains(tok)) score += 1;
          }
        }
        if (score > 0) {
          final rawSnippet = mod.sections.isNotEmpty
              ? mod.sections.first.content
              : mod.objectives.join(' ');
          final snippet = rawSnippet.length > 180 ? '${rawSnippet.substring(0, 177)}...' : rawSnippet;
          scored.add((
            score: score,
            citation: RagCitation(
              languageId: curriculum.technology,
              moduleId: mod.id,
              moduleTitle: mod.title,
              snippet: snippet,
            ),
          ));
        }
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(topK).map((e) => e.citation).toList();
  }
}
