import 'dart:convert';

/// Model for AI response within a message
class AiResponseModel {
  final String modelId;
  final String modelName;
  final String content;
  final List<String> sources;

  AiResponseModel({
    required this.modelId,
    required this.modelName,
    required this.content,
    this.sources = const [],
  });

  factory AiResponseModel.fromJson(Map<String, dynamic> json) {
    final modelId = json['modelId'] as String? ?? '';
    // Extract modelName from modelId if not provided
    // e.g., 'deepseek-ai/DeepSeek-V3' → 'DeepSeek-V3'
    String modelName = json['modelName'] as String? ?? '';
    if (modelName.isEmpty && modelId.isNotEmpty) {
      modelName = modelId.contains('/') ? modelId.split('/').last : modelId;
    }

    return AiResponseModel(
      modelId: modelId,
      modelName: modelName,
      content: json['content'] as String? ?? '',
      sources: json['sources'] != null
          ? List<String>.from(json['sources'] as List)
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
    'modelId': modelId,
    'modelName': modelName,
    'content': content,
    'sources': sources,
  };
}

/// Model for message sender in group chats
class MessageSenderModel {
  final String name;
  final String? avatar;

  MessageSenderModel({required this.name, this.avatar});

  factory MessageSenderModel.fromJson(Map<String, dynamic> json) {
    return MessageSenderModel(
      name: json['name'] as String? ?? 'Unknown',
      avatar: json['avatar'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'avatar': avatar};
}

/// Model for a single message in session history
class SessionMessageModel {
  final String id;
  final String role; // 'user' or 'assistant'
  final String content;
  final int tokensUsed;
  final List<AiResponseModel> aiResponses;
  final DateTime createdAt;
  final MessageSenderModel?
  sender; // For group chats - user who sent the message

  SessionMessageModel({
    required this.id,
    required this.role,
    required this.content,
    this.tokensUsed = 0,
    this.aiResponses = const [],
    required this.createdAt,
    this.sender,
  });

  // API returns 'USER' or 'AI' - check case-insensitive
  bool get isUser => role.toUpperCase() == 'USER';

  factory SessionMessageModel.fromJson(Map<String, dynamic> json) {
    final aiResponsesList = <AiResponseModel>[];
    if (json['aiResponses'] != null) {
      for (final r in json['aiResponses'] as List) {
        aiResponsesList.add(
          AiResponseModel.fromJson(r as Map<String, dynamic>),
        );
      }
    }

    // Parse sender info for group chats
    MessageSenderModel? sender;
    if (json['sender'] != null) {
      sender = MessageSenderModel.fromJson(
        json['sender'] as Map<String, dynamic>,
      );
    }

    return SessionMessageModel(
      id: json['id'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      content: json['content'] as String? ?? '',
      tokensUsed: json['tokensUsed'] as int? ?? 0,
      aiResponses: aiResponsesList,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      sender: sender,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role,
    'content': content,
    'tokensUsed': tokensUsed,
    'aiResponses': aiResponses.map((r) => r.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'sender': sender?.toJson(),
  };

  String toJsonString() => jsonEncode(toJson());
}

/// Model for session info in history response
class SessionInfoModel {
  final String sessionId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  SessionInfoModel({
    required this.sessionId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SessionInfoModel.fromJson(Map<String, dynamic> json) {
    return SessionInfoModel(
      sessionId: json['sessionId'] as String? ?? '',
      title: json['title'] as String? ?? 'New Chat',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
}

/// Response model for GET /api/chat/history/:sessionId
class SessionHistoryResponseModel {
  final bool success;
  final SessionInfoModel? session;
  final int messageCount;
  final List<SessionMessageModel> messages;
  final String? error;

  SessionHistoryResponseModel({
    required this.success,
    this.session,
    this.messageCount = 0,
    this.messages = const [],
    this.error,
  });

  factory SessionHistoryResponseModel.fromJson(Map<String, dynamic> json) {
    final messagesList = <SessionMessageModel>[];
    if (json['messages'] != null) {
      for (final m in json['messages'] as List) {
        messagesList.add(
          SessionMessageModel.fromJson(m as Map<String, dynamic>),
        );
      }
    }

    return SessionHistoryResponseModel(
      success: json['success'] as bool? ?? false,
      session: json['session'] != null
          ? SessionInfoModel.fromJson(json['session'] as Map<String, dynamic>)
          : null,
      messageCount: json['messageCount'] as int? ?? 0,
      messages: messagesList,
      error: json['error'] as String? ?? json['message'] as String?,
    );
  }
}
