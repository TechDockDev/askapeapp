import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'api_service.dart';
import '../../features/auth/models/user_model.dart';

/// Result wrapper for auth operations
class AuthResult {
  final bool success;
  final UserModel? user;
  final String? error;
  final bool requiresLogin;

  AuthResult({
    required this.success,
    this.user,
    this.error,
    this.requiresLogin = false,
  });

  factory AuthResult.success(UserModel user) =>
      AuthResult(success: true, user: user);

  factory AuthResult.failure(String error, {bool requiresLogin = false}) =>
      AuthResult(success: false, error: error, requiresLogin: requiresLogin);
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final ApiService _apiService = ApiService();

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  static const String _isGuestKey = 'is_guest';

  UserModel? _currentUser;
  bool _isGuest = false;
  bool _initialized = false;

  UserModel? get currentUser => _currentUser;
  bool get isGuest => _isGuest;
  bool get isLoggedIn => _currentUser != null && !_isGuest;
  bool get isInitialized => _initialized;

  /// Initialize auth state from stored preferences
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      final isGuest = prefs.getBool(_isGuestKey) ?? false;

      if (token != null && token.isNotEmpty) {
        _apiService.setAuthToken(token);
        final userData = prefs.getString(_userKey);
        if (userData != null && userData.isNotEmpty) {
          try {
            _currentUser = UserModel.fromJsonString(userData);
          } catch (e) {
            // Invalid stored data, clear it
            await _clearStoredData();
          }
        }
      }

      _isGuest = isGuest;
      _initialized = true;
    } catch (e) {
      _initialized = true;
      // Log error but don't crash
      print('AuthService init error: $e');
    }
  }

  /// Sign in with Google
  /// Currently mock implementation - will be replaced with real Google Sign-In
  Future<AuthResult> signInWithGoogle() async {
    try {
      // Simulate network delay for realistic UX
      await Future.delayed(const Duration(milliseconds: 800));

      // MOCK MODE: Create user directly without backend
      // TODO: Replace with real google_sign_in when ready:
      // final GoogleSignIn googleSignIn = GoogleSignIn();
      // final GoogleSignInAccount? account = await googleSignIn.signIn();
      // if (account == null) return AuthResult.failure('Sign in cancelled');
      // final GoogleSignInAuthentication auth = await account.authentication;
      // final response = await _apiService.authWithGoogle(auth.idToken!);

      return await _createMockUser();
    } catch (e) {
      return AuthResult.failure('Sign in failed: ${e.toString()}');
    }
  }

  /// Create mock user for testing purposes
  Future<AuthResult> _createMockUser() async {
    final mockUser = UserModel(
      id: const Uuid().v4(),
      email: 'demo.user@gmail.com',
      name: 'Demo User',
      avatarUrl:
          'https://ui-avatars.com/api/?name=Demo+User&background=7C3AED&color=fff&size=200',
      plan: 'free',
    );

    _currentUser = mockUser;
    _isGuest = false;

    // Store in preferences for persistence
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_isGuestKey, false);
      await prefs.setString(_userKey, mockUser.toJsonString());
      await prefs.setString(
        _tokenKey,
        'mock_token_${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (e) {
      // Ignore storage errors for mock
    }

    return AuthResult.success(mockUser);
  }

  /// Sign in with email and password
  Future<AuthResult> signInWithEmail(String email, String password) async {
    try {
      final response = await _apiService.login(
        email: email,
        password: password,
      );

      final userData = response['user'];
      if (userData == null) {
        return AuthResult.failure('Invalid response from server');
      }

      final user = UserModel.fromJson(userData as Map<String, dynamic>);
      final token = response['token'] as String?;

      if (token == null || token.isEmpty) {
        return AuthResult.failure('No auth token received');
      }

      await _storeAuthData(user, token);

      _currentUser = user;
      _isGuest = false;

      return AuthResult.success(user);
    } on ApiException catch (e) {
      return AuthResult.failure(
        e.userMessage,
        requiresLogin: e.type == ApiErrorType.authenticationError,
      );
    } catch (e) {
      return AuthResult.failure('An unexpected error occurred');
    }
  }

  /// Sign up with email and password
  Future<AuthResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiService.signup(
        name: name,
        email: email,
        password: password,
      );

      final userData = response['user'];
      if (userData == null) {
        return AuthResult.failure('Invalid response from server');
      }

      final user = UserModel.fromJson(userData as Map<String, dynamic>);
      final token = response['token'] as String?;

      if (token == null || token.isEmpty) {
        return AuthResult.failure('No auth token received');
      }

      await _storeAuthData(user, token);

      _currentUser = user;
      _isGuest = false;

      return AuthResult.success(user);
    } on ApiException catch (e) {
      return AuthResult.failure(e.userMessage);
    } catch (e) {
      return AuthResult.failure('An unexpected error occurred');
    }
  }

  /// Continue as guest user
  Future<void> continueAsGuest() async {
    _isGuest = true;
    _currentUser = null;
    _apiService.setAuthToken(null);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_isGuestKey, true);
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
    } catch (e) {
      print('Error saving guest state: $e');
    }
  }

  /// Logout current user
  Future<void> logout() async {
    _currentUser = null;
    _isGuest = false;
    _apiService.setAuthToken(null);

    await _clearStoredData();
  }

  /// Clear all stored auth data
  Future<void> _clearStoredData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
      await prefs.remove(_isGuestKey);
    } catch (e) {
      print('Error clearing stored data: $e');
    }
  }

  /// Store auth data to preferences
  Future<void> _storeAuthData(UserModel user, String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, user.toJsonString());
      await prefs.setBool(_isGuestKey, false);

      _apiService.setAuthToken(token);
    } catch (e) {
      print('Error storing auth data: $e');
    }
  }

  /// Update user plan after subscription upgrade
  Future<void> updateUserPlan(String newPlan) async {
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(plan: newPlan);

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userKey, _currentUser!.toJsonString());
      } catch (e) {
        print('Error updating user plan: $e');
      }
    }
  }

  /// Check if current auth token is valid
  Future<bool> validateToken() async {
    if (_apiService.authToken == null) return false;

    // In a real app, you might want to call a /me or /validate endpoint
    // For now, just check if we have a token
    return _currentUser != null;
  }
}
