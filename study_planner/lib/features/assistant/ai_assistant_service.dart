import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../data/models/assistant_models.dart';
import '../../data/models/study_plan.dart';
import '../../data/repositories/content_repository.dart';

abstract class AiAssistantService {
  Future<AssistantMessage> ask({
    required String prompt,
    required List<StudyPlan> plans,
    required String backendUrl,
    required bool preferRemote,
  });
}

class HybridAiAssistantService implements AiAssistantService {
  final ContentRepository contentRepo;
  final http.Client _httpClient;

  HybridAiAssistantService({
    required this.contentRepo,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  @override
  Future<AssistantMessage> ask({
    required String prompt,
    required List<StudyPlan> plans,
    required String backendUrl,
    required bool preferRemote,
  }) async {
    if (preferRemote && backendUrl.isNotEmpty) {
      try {
        final uri = Uri.parse('${backendUrl.replaceAll(RegExp(r'/+$'), '')}/ask');
        final res = await _httpClient
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'query': prompt,
                'plans': plans
                    .map((p) => {
                          'id': p.id,
                          'name': p.name,
                          'language': p.languageId,
                          'level': p.level,
                          'durationDays': p.durationDays,
                          'status': p.status.name,
                          'progress': p.progress,
                        })
                    .toList(),
              }),
            )
            .timeout(const Duration(seconds: 4));

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final actionRaw = data['action'] as Map<String, dynamic>?;
          final actionType = _parseActionType(actionRaw?['type'] as String?);
          final citationsRaw = (data['citations'] as List<dynamic>? ?? const []);
          final citations = citationsRaw.map((c) {
            final m = c as Map<String, dynamic>;
            return RagCitation(
              languageId: (m['language'] as String?) ?? '',
              moduleId: (m['moduleId'] as String?) ?? '',
              moduleTitle: (m['title'] as String?) ?? 'Lesson',
              snippet: (m['snippet'] as String?) ?? '',
            );
          }).toList();

          return AssistantMessage(
            id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: (data['answer'] as String?) ?? 'Done.',
            timestamp: DateTime.now(),
            citations: citations,
            action: AssistantAction(
              type: actionType,
              planId: actionRaw?['planId'] as String?,
              summary: actionRaw?['summary'] as String?,
            ),
            fromRemoteBackend: true,
          );
        }
      } catch (_) {
        // Fall through cleanly to local RAG + rule agent when backend is offline.
      }
    }

    return _runLocalRagAndAgent(prompt: prompt, plans: plans);
  }

  Future<AssistantMessage> _runLocalRagAndAgent({
    required String prompt,
    required List<StudyPlan> plans,
  }) async {
    final lower = prompt.toLowerCase();
    final targetPlan = _matchPlanInPrompt(lower, plans);

    // 1. Agent intent: Reschedule missed days
    if (lower.contains('reschedule') || lower.contains('missed') || lower.contains('behind')) {
      if (targetPlan == null) {
        return AssistantMessage(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          isUser: false,
          text: 'You do not have an active study plan yet. Create one in "My Plans" first and I can reschedule it anytime.',
          timestamp: DateTime.now(),
        );
      }
      return AssistantMessage(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: 'Rescheduling "${targetPlan.name}": remaining unfinished modules have been redistributed evenly across your remaining days cleanly.',
        timestamp: DateTime.now(),
        action: AssistantAction(
          type: AssistantActionType.reschedulePlan,
          planId: targetPlan.id,
          summary: 'Rescheduled ${targetPlan.name}',
        ),
      );
    }

    // 2. Agent intent: Pause / Resume
    if (lower.contains('pause ') || lower == 'pause') {
      if (targetPlan != null) {
        return AssistantMessage(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          isUser: false,
          text: 'Paused "${targetPlan.name}". Its tasks are hidden from Today until you resume it.',
          timestamp: DateTime.now(),
          action: AssistantAction(
            type: AssistantActionType.pausePlan,
            planId: targetPlan.id,
            summary: 'Paused ${targetPlan.name}',
          ),
        );
      }
    }
    if (lower.contains('resume ') || lower == 'resume') {
      final pausedTarget = plans.where((p) => p.status == PlanStatus.paused).firstOrNull ?? targetPlan;
      if (pausedTarget != null) {
        return AssistantMessage(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          isUser: false,
          text: 'Resumed "${pausedTarget.name}". Welcome back!',
          timestamp: DateTime.now(),
          action: AssistantAction(
            type: AssistantActionType.resumePlan,
            planId: pausedTarget.id,
            summary: 'Resumed ${pausedTarget.name}',
          ),
        );
      }
    }

    // 3. Local RAG over built-in lesson modules
    final preferredLangs = plans.map((p) => p.languageId).toSet().toList();
    final citations = await contentRepo.searchLessons(
      prompt,
      preferredLanguages: preferredLangs.isNotEmpty ? preferredLangs : null,
      topK: 3,
    );

    if (citations.isEmpty) {
      return AssistantMessage(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text:
            'I searched the built-in Ready curricula (Python, Java, JS, Dart, PHP, React, Node.js, Flutter) but could not match that exact term. Try asking about a concept like "decorators", "async await", "state management", or say "I missed 3 days, reschedule".',
        timestamp: DateTime.now(),
      );
    }

    final top = citations.first;
    final reply = StringBuffer()
      ..writeln('Based on **${top.languageId} — ${top.moduleTitle}**:')
      ..writeln(top.snippet)
      ..writeln()
      ..write('Tap any cited lesson card below to jump straight into the full interactive notes & examples.');

    return AssistantMessage(
      id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
      isUser: false,
      text: reply.toString(),
      timestamp: DateTime.now(),
      citations: citations,
    );
  }

  StudyPlan? _matchPlanInPrompt(String lower, List<StudyPlan> plans) {
    for (final p in plans) {
      if (lower.contains(p.languageId.toLowerCase()) || lower.contains(p.languageName.toLowerCase())) {
        return p;
      }
    }
    return plans.where((p) => p.status == PlanStatus.active).firstOrNull ?? plans.firstOrNull;
  }

  AssistantActionType _parseActionType(String? raw) {
    switch (raw) {
      case 'reschedule':
        return AssistantActionType.reschedulePlan;
      case 'pause':
        return AssistantActionType.pausePlan;
      case 'resume':
        return AssistantActionType.resumePlan;
      default:
        return AssistantActionType.none;
    }
  }
}
