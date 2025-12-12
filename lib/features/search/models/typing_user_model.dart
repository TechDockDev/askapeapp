/// Model representing a user who is currently typing in a group chat
class TypingUser {
  final String id;
  final String name;
  final String? avatar;

  const TypingUser({required this.id, required this.name, this.avatar});

  factory TypingUser.fromJson(Map<String, dynamic> json) {
    return TypingUser(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown',
      avatar: json['avatar'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar};

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TypingUser && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

