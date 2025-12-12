import 'user_model.dart';

/// Response model for POST /auth/google API
class AuthResponseModel {
  final bool success;
  final UserModel? user;
  final String? token;
  final String? error;

  AuthResponseModel({
    required this.success,
    this.user,
    this.token,
    this.error,
  });

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    UserModel? user;
    if (json['user'] != null) {
      user = UserModel.fromJson(json['user'] as Map<String, dynamic>);
    }

    return AuthResponseModel(
      success: json['success'] as bool? ?? false,
      user: user,
      token: json['token'] as String?,
      error: json['error'] as String? ?? json['message'] as String?,
    );
  }

  /// Check if response is valid for login
  bool get isValid => success && user != null && token != null;
}
