import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../constants/app_constants.dart';

/// HTTP error types for categorized error handling
enum ApiErrorType {
  networkError,
  timeout,
  serverError,
  clientError,
  authenticationError,
  notFound,
  rateLimited,
  unknown,
}

/// Custom exception for API errors
class ApiException implements Exception {
  final ApiErrorType type;
  final String message;
  final int? statusCode;
  final String? body;
  final dynamic originalError;

  ApiException({
    required this.type,
    required this.message,
    this.statusCode,
    this.body,
    this.originalError,
  });

  @override
  String toString() => 'ApiException[$type]: $message (Status: $statusCode)';

  /// User-friendly error message
  String get userMessage {
    switch (type) {
      case ApiErrorType.networkError:
        return 'Unable to connect. Please check your internet connection.';
      case ApiErrorType.timeout:
        return 'Request timed out. Please try again.';
      case ApiErrorType.serverError:
        return 'Server error occurred. Please try again later.';
      case ApiErrorType.clientError:
        return message;
      case ApiErrorType.authenticationError:
        return 'Authentication failed. Please login again.';
      case ApiErrorType.notFound:
        return 'The requested resource was not found.';
      case ApiErrorType.rateLimited:
        return 'Too many requests. Please wait a moment.';
      case ApiErrorType.unknown:
        return 'An unexpected error occurred. Please try again.';
    }
  }

  /// Check if error is retryable
  bool get isRetryable {
    switch (type) {
      case ApiErrorType.networkError:
      case ApiErrorType.timeout:
      case ApiErrorType.serverError:
        return true;
      default:
        return false;
    }
  }
}

class ApiService {
  static String get baseUrl => AppConstants.apiBaseUrl;
  static const Duration defaultTimeout = Duration(seconds: 30);
  static const int maxRetries = 3;

  String? _authToken;

  // Singleton pattern
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  void setAuthToken(String? token) {
    _authToken = token;
  }

  String? get authToken => _authToken;
  bool get isAuthenticated => _authToken != null && _authToken!.isNotEmpty;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  /// Execute HTTP request with retry logic and error handling
  Future<Map<String, dynamic>> _executeRequest({
    required String method,
    required String endpoint,
    Map<String, dynamic>? body,
    int retryCount = 0,
  }) async {
    final url = Uri.parse('$baseUrl$endpoint');

    try {
      http.Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await http
              .get(url, headers: _headers)
              .timeout(defaultTimeout);
          break;
        case 'POST':
          response = await http
              .post(
                url,
                headers: _headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(defaultTimeout);
          break;
        case 'PUT':
          response = await http
              .put(
                url,
                headers: _headers,
                body: body != null ? jsonEncode(body) : null,
              )
              .timeout(defaultTimeout);
          break;
        case 'DELETE':
          response = await http
              .delete(url, headers: _headers)
              .timeout(defaultTimeout);
          break;
        default:
          throw ApiException(
            type: ApiErrorType.unknown,
            message: 'Unsupported HTTP method: $method',
          );
      }

      return _handleResponse(response);
    } on TimeoutException {
      final error = ApiException(
        type: ApiErrorType.timeout,
        message: 'Request timed out after ${defaultTimeout.inSeconds}s',
      );

      if (retryCount < maxRetries) {
        await Future.delayed(Duration(seconds: (retryCount + 1) * 2));
        return _executeRequest(
          method: method,
          endpoint: endpoint,
          body: body,
          retryCount: retryCount + 1,
        );
      }
      throw error;
    } on SocketException catch (e) {
      final error = ApiException(
        type: ApiErrorType.networkError,
        message: 'Network error: ${e.message}',
        originalError: e,
      );

      if (retryCount < maxRetries) {
        await Future.delayed(Duration(seconds: (retryCount + 1) * 2));
        return _executeRequest(
          method: method,
          endpoint: endpoint,
          body: body,
          retryCount: retryCount + 1,
        );
      }
      throw error;
    } on http.ClientException catch (e) {
      throw ApiException(
        type: ApiErrorType.networkError,
        message: 'Client error: ${e.message}',
        originalError: e,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        type: ApiErrorType.unknown,
        message: 'Unexpected error: $e',
        originalError: e,
      );
    }
  }

  /// Handle HTTP response and convert to appropriate result or error
  Map<String, dynamic> _handleResponse(http.Response response) {
    final statusCode = response.statusCode;
    final body = response.body;

    // Success responses
    if (statusCode >= 200 && statusCode < 300) {
      if (body.isEmpty) return {};
      try {
        return jsonDecode(body) as Map<String, dynamic>;
      } catch (e) {
        return {'data': body};
      }
    }

    // Error responses
    String errorMessage = 'Request failed';
    try {
      final errorBody = jsonDecode(body);
      if (errorBody is Map) {
        errorMessage =
            errorBody['message'] ??
            errorBody['error']?.toString() ??
            'Request failed';
      }
    } catch (_) {
      errorMessage = body.isNotEmpty ? body : 'Request failed';
    }

    ApiErrorType errorType;
    switch (statusCode) {
      case 400:
        errorType = ApiErrorType.clientError;
        break;
      case 401:
      case 403:
        errorType = ApiErrorType.authenticationError;
        _authToken = null; // Clear invalid token
        break;
      case 404:
        errorType = ApiErrorType.notFound;
        break;
      case 429:
        errorType = ApiErrorType.rateLimited;
        break;
      case >= 500:
        errorType = ApiErrorType.serverError;
        break;
      default:
        errorType = ApiErrorType.unknown;
    }

    throw ApiException(
      type: errorType,
      message: errorMessage,
      statusCode: statusCode,
      body: body,
    );
  }

  /// POST /auth/google - Authenticate with Google ID token
  Future<Map<String, dynamic>> authWithGoogle(String idToken) async {
    if (idToken.isEmpty) {
      throw ApiException(
        type: ApiErrorType.clientError,
        message: 'ID token cannot be empty',
      );
    }

    return _executeRequest(
      method: 'POST',
      endpoint: '/auth/google',
      body: {'idToken': idToken},
    );
  }

  /// POST /auth/signup - Register new user
  Future<Map<String, dynamic>> signup({
    required String name,
    required String email,
    required String password,
  }) async {
    if (email.isEmpty || password.isEmpty) {
      throw ApiException(
        type: ApiErrorType.clientError,
        message: 'Email and password are required',
      );
    }

    return _executeRequest(
      method: 'POST',
      endpoint: '/auth/signup',
      body: {'name': name, 'email': email, 'password': password},
    );
  }

  /// POST /auth/login - Login with credentials
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    if (email.isEmpty || password.isEmpty) {
      throw ApiException(
        type: ApiErrorType.clientError,
        message: 'Email and password are required',
      );
    }

    return _executeRequest(
      method: 'POST',
      endpoint: '/auth/login',
      body: {'email': email, 'password': password},
    );
  }

  /// POST /subscription/upgrade - Upgrade user subscription
  Future<Map<String, dynamic>> upgradeSubscription(String planId) async {
    if (!isAuthenticated) {
      throw ApiException(
        type: ApiErrorType.authenticationError,
        message: 'Authentication required',
        statusCode: 401,
      );
    }

    if (planId.isEmpty) {
      throw ApiException(
        type: ApiErrorType.clientError,
        message: 'Plan ID cannot be empty',
      );
    }

    return _executeRequest(
      method: 'POST',
      endpoint: '/subscription/upgrade',
      body: {'planId': planId},
    );
  }
}
