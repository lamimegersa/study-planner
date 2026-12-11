import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/assistant_models.dart';
import '../../data/models/study_plan.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../lessons/lesson_reader_screen.dart';
import 'ai_assistant_service.dart';

final aiAssistantServiceProvider = Provider<AiAssistantService>(
  (ref) => HybridAiAssistantService(contentRepo: ref.read(contentRepositoryProvider)),
);

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<AssistantMessage> _messages = [
    AssistantMessage(
      id: 'welcome',
      isUser: false,
      text:
          'Hi! I can answer questions using RAG over your built-in lesson modules, or help adjust your plans (for example: "I missed 3 days, reschedule").',
      timestamp: DateTime.now(),
    ),
  ];
  bool _sending = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String rawPrompt) async {
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty || _sending) return;
    _inputCtrl.clear();

    setState(() {
      _messages.add(
        AssistantMessage(
          id: 'u_${DateTime.now().microsecondsSinceEpoch}',
          isUser: true,
          text: prompt,
          timestamp: DateTime.now(),
        ),
      );
      _sending = true;
    });

    final plans = ref.read(plansProvider);
    final settings = ref.read(settingsProvider);
    final reply = await ref.read(aiAssistantServiceProvider).ask(
          prompt: prompt,
          plans: plans,
          backendUrl: settings.aiBackendUrl,
          preferRemote: settings.useRemoteAi,
        );

    // Apply plan-agent mutations cleanly via PlansNotifier when requested.
    if (reply.action.type == AssistantActionType.reschedulePlan && reply.action.planId != null) {
      await ref.read(plansProvider.notifier).reschedulePlan(reply.action.planId!);
    } else if (reply.action.type == AssistantActionType.pausePlan && reply.action.planId != null) {
      await ref.read(plansProvider.notifier).setPlanStatus(reply.action.planId!, PlanStatus.paused);
    } else if (reply.action.type == AssistantActionType.resumePlan && reply.action.planId != null) {
      await ref.read(plansProvider.notifier).setPlanStatus(reply.action.planId!, PlanStatus.active);
    }

    if (!mounted) return;
    setState(() {
      _messages.add(reply);
      _sending = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final settings = ref.watch(settingsProvider);
    final plans = ref.watch(plansProvider);

    const suggestions = [
      'I missed 3 days, reschedule',
      'Explain Python decorators',
      'How does Flutter setState work?',
      'Async programming in JavaScript',
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
          child: GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            borderRadius: 16,
            child: Row(
              children: [
                Icon(
                  settings.useRemoteAi ? Icons.cloud_sync_rounded : Icons.offline_bolt_rounded,
                  size: 18,
                  color: settings.useRemoteAi ? soft.primary : soft.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    settings.useRemoteAi
                        ? 'Remote RAG (${settings.aiBackendUrl}) with offline fallback'
                        : 'Local Offline RAG + Plan Agent active',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Row(
            children: suggestions.map((s) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _send(s),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: ListView.separated(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            itemCount: _messages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final msg = _messages[i];
              return Align(
                alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: SoftCard(
                    color: msg.isUser ? soft.primary.withValues(alpha: 0.14) : soft.surface,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              msg.isUser ? Icons.person_rounded : Icons.auto_awesome_rounded,
                              size: 15,
                              color: msg.isUser ? soft.primary : soft.secondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              msg.isUser
                                  ? 'You'
                                  : msg.fromRemoteBackend
                                      ? 'Study AI (LlamaIndex)'
                                      : 'Study AI (Local RAG)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: msg.isUser ? soft.primary : soft.secondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(msg.text.replaceAll('**', '')),
                        if (msg.action.type != AssistantActionType.none && msg.action.summary != null) ...[
                          const SizedBox(height: 8),
                          Chip(
                            avatar: Icon(Icons.check_circle_rounded, size: 16, color: soft.secondary),
                            label: Text('Action applied: ${msg.action.summary}'),
                          ),
                        ],
                        if (msg.citations.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: msg.citations.map((c) {
                              final matchingPlan = plans.firstOrNull;
                              return ActionChip(
                                avatar: const Icon(Icons.menu_book_rounded, size: 15),
                                label: Text('${c.languageId}: ${c.moduleTitle}'),
                                onPressed: () {
                                  final langKey = c.languageId.toLowerCase().replaceAll('.', '');
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => LessonReaderScreen(
                                        planId: matchingPlan?.id ?? 'preview',
                                        languageId: langKey == 'nodejs' ? 'nodejs' : langKey,
                                        moduleId: c.moduleId,
                                        moduleTitle: c.moduleTitle,
                                      ),
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ).animate().fadeIn(duration: 220.ms),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: const InputDecoration(
                    hintText: 'Ask about any lesson or say "I missed 3 days, reschedule"...',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SoftButton(
                label: 'Send',
                icon: Icons.send_rounded,
                loading: _sending,
                onPressed: () => _send(_inputCtrl.text),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
