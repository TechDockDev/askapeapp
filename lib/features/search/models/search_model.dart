/// Model representing an AI model from the API
class SearchModel {
  final String id;
  final String name;
  final String displayName;
  final String description;
  final String provider;
  final int maxTokens;
  final bool isDefault;
  final String icon;

  SearchModel({
    required this.id,
    required this.name,
    this.displayName = '',
    this.description = '',
    this.provider = '',
    this.maxTokens = 4096,
    this.isDefault = false,
    this.icon = 'smart_toy',
  });

  factory SearchModel.fromJson(Map<String, dynamic> json) {
    return SearchModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      displayName:
          json['displayName'] as String? ?? json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      provider: json['provider'] as String? ?? '',
      maxTokens: json['maxTokens'] as int? ?? 4096,
      isDefault: json['isDefault'] as bool? ?? false,
      icon: json['icon'] as String? ?? 'smart_toy',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'displayName': displayName,
      'description': description,
      'provider': provider,
      'maxTokens': maxTokens,
      'isDefault': isDefault,
      'icon': icon,
    };
  }

  SearchModel copyWith({
    String? id,
    String? name,
    String? displayName,
    String? description,
    String? provider,
    int? maxTokens,
    bool? isDefault,
    String? icon,
  }) {
    return SearchModel(
      id: id ?? this.id,
      name: name ?? this.name,
      displayName: displayName ?? this.displayName,
      description: description ?? this.description,
      provider: provider ?? this.provider,
      maxTokens: maxTokens ?? this.maxTokens,
      isDefault: isDefault ?? this.isDefault,
      icon: icon ?? this.icon,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class AiResponse {
  final String modelId;
  final String modelName;
  final String content;
  final List<String> sources;

  AiResponse({
    required this.modelId,
    required this.modelName,
    required this.content,
    this.sources = const [],
  });

  AiResponse copyWith({
    String? modelId,
    String? modelName,
    String? content,
    List<String>? sources,
  }) {
    return AiResponse(
      modelId: modelId ?? this.modelId,
      modelName: modelName ?? this.modelName,
      content: content ?? this.content,
      sources: sources ?? this.sources,
    );
  }
}

class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final List<AiResponse> aiResponses; // Empty if isUser is true
  final DateTime timestamp;
  final String? senderName; // For group chats - name of the sender
  final String? senderAvatar; // For group chats - avatar URL of the sender

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    this.aiResponses = const [],
    required this.timestamp,
    this.senderName,
    this.senderAvatar,
  });

  ChatMessage copyWith({
    String? id,
    String? text,
    bool? isUser,
    List<AiResponse>? aiResponses,
    DateTime? timestamp,
    String? senderName,
    String? senderAvatar,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      isUser: isUser ?? this.isUser,
      aiResponses: aiResponses ?? this.aiResponses,
      timestamp: timestamp ?? this.timestamp,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
    );
  }
}
