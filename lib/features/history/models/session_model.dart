import 'dart:convert';

/// Model for a single chat session (history item)
class SessionModel {
  final String sessionId;
  final String title;
  final int messageCount;
  final int participantsCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  SessionModel({
    required this.sessionId,
    required this.title,
    this.messageCount = 0,
    this.participantsCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SessionModel.fromJson(Map<String, dynamic> json) {
    return SessionModel(
      sessionId: json['sessionId'] as String? ?? '',
      title: json['title'] as String? ?? 'New Chat',
      messageCount: json['messageCount'] as int? ?? 0,
      participantsCount: json['participantsCount'] as int? ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'title': title,
      'messageCount': messageCount,
      'participantsCount': participantsCount,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  String toJsonString() => jsonEncode(toJson());

  factory SessionModel.fromJsonString(String jsonString) {
    return SessionModel.fromJson(jsonDecode(jsonString));
  }

  SessionModel copyWith({
    String? sessionId,
    String? title,
    int? messageCount,
    int? participantsCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SessionModel(
      sessionId: sessionId ?? this.sessionId,
      title: title ?? this.title,
      messageCount: messageCount ?? this.messageCount,
      participantsCount: participantsCount ?? this.participantsCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Response model for GET /api/chat/sessions
class SessionsResponseModel {
  final bool success;
  final int count;
  final List<SessionModel> sessions;
  final String? error;

  SessionsResponseModel({
    required this.success,
    required this.count,
    required this.sessions,
    this.error,
  });

  factory SessionsResponseModel.fromJson(Map<String, dynamic> json) {
    final sessionsList = <SessionModel>[];
    if (json['sessions'] != null) {
      for (final s in json['sessions'] as List) {
        sessionsList.add(SessionModel.fromJson(s as Map<String, dynamic>));
      }
    }

    return SessionsResponseModel(
      success: json['success'] as bool? ?? false,
      count: json['count'] as int? ?? 0,
      sessions: sessionsList,
      error: json['error'] as String? ?? json['message'] as String?,
    );
  }
}
