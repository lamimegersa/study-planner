class RagCitation {
  final String languageId;
  final String moduleId;
  final String moduleTitle;
  final String snippet;

  const RagCitation({
    required this.languageId,
    required this.moduleId,
    required this.moduleTitle,
    required this.snippet,
  });
}

enum AssistantActionType { none, reschedulePlan, pausePlan, resumePlan }

class AssistantAction {
  final AssistantActionType type;
  final String? planId;
  final String? summary;

  const AssistantAction({
    required this.type,
    this.planId,
    this.summary,
  });

  static const none = AssistantAction(type: AssistantActionType.none);
}

class AssistantMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final List<RagCitation> citations;
  final AssistantAction action;
  final bool fromRemoteBackend;

  const AssistantMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.citations = const [],
    this.action = AssistantAction.none,
    this.fromRemoteBackend = false,
  });
}
