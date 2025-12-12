import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

/// Singleton Dio controller for all API calls
/// Automatically injects Bearer token from SharedPreferences
class DioController {
  static final DioController _instance = DioController._internal();
  factory DioController() => _instance;
  DioController._internal();

  static const String _tokenKey = 'auth_token';

  late final Dio _dio;
  bool _initialized = false;

  /// Initialize Dio with base configuration
  Future<void> init() async {
    if (_initialized) return;

    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add logging interceptor for debug
    _dio.interceptors.add(
      LogInterceptor(
        request: true,
        requestHeader: true,
        requestBody: true,
        responseHeader: false,
        responseBody: true,
        error: true,
        logPrint: (log) => print('📡 DIO: $log'),
      ),
    );

    // Add auth token interceptor
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _getStoredToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          print('❌ API Error: ${error.message}');
          handler.next(error);
        },
      ),
    );

    _initialized = true;
  }

  /// Get stored auth token
  Future<String?> _getStoredToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Store auth token
  Future<void> setToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  /// Clear auth token
  Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// Get current token (for checking auth state)
  Future<String?> getToken() async {
    return await _getStoredToken();
  }

  // ==================== USER ID MANAGEMENT ====================

  static const String _userIdKey = 'user_id';

  /// Store user ID (from login response)
  Future<void> setUserId(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userIdKey, userId);
  }

  /// Get stored user ID
  Future<String?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userIdKey);
  }

  /// Clear user ID (on logout)
  Future<void> clearUserId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
  }

  // ==================== AUTH API ====================

  /// POST /auth/google - Authenticate with Google ID token
  /// Returns: { success: bool, user: {...}, token: String }
  Future<Response> postGoogleAuth({
    required String idToken,
    String? guestId,
  }) async {
    await init();

    final body = <String, dynamic>{'idToken': idToken};
    if (guestId != null && guestId.isNotEmpty) {
      body['guestId'] = guestId;
    }

    return await _dio.post('/auth/google', data: body);
  }

  // ==================== SESSIONS/HISTORY API ====================

  /// GET /api/chat/sessions - Get all chat sessions
  /// Returns: { success: bool, count: int, sessions: [...] }
  Future<Response> getSessions() async {
    await init();
    final userId = await getUserId();
    return await _dio.get(
      '/api/chat/sessions',
      queryParameters: {if (userId != null) 'userId': userId},
    );
  }

  /// DELETE /api/chat/sessions/:sessionId - Delete a session
  Future<Response> deleteSession(String sessionId) async {
    await init();
    return await _dio.delete('/api/chat/sessions/$sessionId');
  }

  /// DELETE /api/chat/sessions - Delete all sessions
  Future<Response> deleteAllSessions() async {
    await init();
    return await _dio.delete('/api/chat/sessions');
  }

  /// GET /api/chat/history/:sessionId - Get messages in a session
  /// Returns: { success: bool, session: {...}, messageCount: int, messages: [...] }
  Future<Response> getSessionHistory(String sessionId) async {
    await init();
    final userId = await getUserId();
    return await _dio.get(
      '/api/chat/history/$sessionId',
      queryParameters: {if (userId != null) 'userId': userId},
    );
  }

  /// POST /sessions/:sessionId/participants - Join a group session
  /// Body: { userId: String }
  /// Returns: { success: bool, session: {...} }
  Future<Response> joinGroup(String sessionId) async {
    await init();
    final userId = await getUserId();
    if (userId == null) {
      throw Exception('User not authenticated');
    }
    print('🔗 Joining group: sessionId=$sessionId, userId=$userId');
    return await _dio.post(
      '/api/chat/sessions/$sessionId/participants',
      data: {'userId': userId},
    );
  }

  // ==================== GENERIC METHODS ====================

  /// Generic GET request
  Future<Response> get(String path, {Map<String, dynamic>? queryParams}) async {
    await init();
    return await _dio.get(path, queryParameters: queryParams);
  }

  /// Generic POST request
  Future<Response> post(String path, {dynamic data}) async {
    await init();
    return await _dio.post(path, data: data);
  }

  /// Generic PUT request
  Future<Response> put(String path, {dynamic data}) async {
    await init();
    return await _dio.put(path, data: data);
  }

  /// Generic DELETE request
  Future<Response> delete(String path) async {
    await init();
    return await _dio.delete(path);
  }
}
