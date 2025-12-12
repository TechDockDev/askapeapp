import 'dart:convert';

class UserModel {
  final String id;
  final String email;
  final String? name;
  final String? avatar;
  final String? avatarUrl;
  final String plan; // 'free', 'pro', 'enterprise'
  final int totalTokensUsed;
  final bool hasPassword;
  final String? token;

  UserModel({
    required this.id,
    required this.email,
    this.name,
    this.avatar,
    this.avatarUrl,
    this.plan = 'free',
    this.totalTokensUsed = 0,
    this.hasPassword = false,
    this.token,
  });

  /// Get display photo URL (prefers avatarUrl, falls back to avatar)
  String? get photoUrl => avatarUrl ?? avatar;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      name: json['name'] as String?,
      avatar: json['avatar'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      plan: json['plan'] as String? ?? 'free',
      totalTokensUsed: json['totalTokensUsed'] as int? ?? 0,
      hasPassword: json['hasPassword'] as bool? ?? false,
      token: json['token'] as String?,
    );
  }

  factory UserModel.fromJsonString(String jsonString) {
    return UserModel.fromJson(jsonDecode(jsonString));
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'avatar': avatar,
      'avatarUrl': avatarUrl,
      'plan': plan,
      'totalTokensUsed': totalTokensUsed,
      'hasPassword': hasPassword,
      'token': token,
    };
  }

  String toJsonString() {
    return jsonEncode(toJson());
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? name,
    String? avatar,
    String? avatarUrl,
    String? plan,
    int? totalTokensUsed,
    bool? hasPassword,
    String? token,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      plan: plan ?? this.plan,
      totalTokensUsed: totalTokensUsed ?? this.totalTokensUsed,
      hasPassword: hasPassword ?? this.hasPassword,
      token: token ?? this.token,
    );
  }
}
