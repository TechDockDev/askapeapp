import 'package:dio/dio.dart';
import 'package:search_engine/core/constants/app_constants.dart';
import '../../features/search/models/search_model.dart';

/// Result wrapper for models operations
class ModelsResult {
  final bool success;
  final List<SearchModel> models;
  final String? error;

  ModelsResult({required this.success, this.models = const [], this.error});

  factory ModelsResult.success(List<SearchModel> models) =>
      ModelsResult(success: true, models: models);

  factory ModelsResult.failure(String error) =>
      ModelsResult(success: false, error: error);
}

class ModelsService {
  static final ModelsService _instance = ModelsService._internal();
  factory ModelsService() => _instance;

  ModelsService._internal() {
    _initDio();
  }

  static const String baseUrl = AppConstants.apiBaseUrl;

  late Dio _dio;
  List<SearchModel>? _cachedModels;
  DateTime? _lastFetch;
  static const Duration _cacheExpiry = Duration(minutes: 5);

  void _initDio() {
    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Add interceptors for logging and error handling
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          _log('REQUEST: ${options.method} ${options.uri}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          _log('RESPONSE: ${response.statusCode}');
          handler.next(response);
        },
        onError: (error, handler) {
          _log('ERROR: ${error.message}');
          handler.next(error);
        },
      ),
    );
  }

  void _log(String message) {
    // In production, use proper logging
    print('ModelsService: $message');
  }

  /// Check if cache is still valid
  bool get _isCacheValid {
    if (_cachedModels == null || _lastFetch == null) return false;
    return DateTime.now().difference(_lastFetch!) < _cacheExpiry;
  }

  /// Fetch models from API
  Future<ModelsResult> fetchModels({bool forceRefresh = false}) async {
    // Return cached models if valid and not forcing refresh
    if (!forceRefresh && _isCacheValid && _cachedModels != null) {
      return ModelsResult.success(_cachedModels!);
    }

    try {
      final response = await _dio.get('/api/models');

      if (response.statusCode == 200) {
        final data = response.data;

        if (data['success'] == true && data['data'] != null) {
          final modelsData = data['data']['models'] as List<dynamic>?;

          if (modelsData != null) {
            final models = modelsData
                .map((m) => SearchModel.fromJson(m as Map<String, dynamic>))
                .toList();

            // Update cache
            _cachedModels = models;
            _lastFetch = DateTime.now();

            return ModelsResult.success(models);
          }
        }

        return ModelsResult.failure('Invalid response format');
      }

      return ModelsResult.failure('Server error: ${response.statusCode}');
    } on DioException catch (e) {
      return _handleDioError(e);
    } catch (e) {
      return ModelsResult.failure('Unexpected error: $e');
    }
  }

  /// Get default models (those marked as isDefault)
  Future<List<SearchModel>> getDefaultModels() async {
    final result = await fetchModels();
    if (result.success) {
      return result.models.where((m) => m.isDefault).toList();
    }
    return [];
  }

  /// Get cached models or empty list
  List<SearchModel> getCachedModels() {
    return _cachedModels ?? [];
  }

  /// Handle Dio errors with user-friendly messages
  ModelsResult _handleDioError(DioException e) {
    String message;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        message = 'Connection timed out. Please try again.';
        break;
      case DioExceptionType.connectionError:
        message = 'Unable to connect. Please check your internet connection.';
        break;
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode ?? 0;
        if (statusCode >= 500) {
          message = 'Server error. Please try again later.';
        } else if (statusCode == 404) {
          message = 'Models endpoint not found.';
        } else {
          message = 'Request failed: ${e.response?.statusMessage}';
        }
        break;
      case DioExceptionType.cancel:
        message = 'Request was cancelled.';
        break;
      default:
        message = 'Network error: ${e.message}';
    }

    // Return cached models on network error
    if (_cachedModels != null && _cachedModels!.isNotEmpty) {
      _log('Returning cached models due to error');
      return ModelsResult.success(_cachedModels!);
    }

    return ModelsResult.failure(message);
  }

  /// Clear cached models
  void clearCache() {
    _cachedModels = null;
    _lastFetch = null;
  }
}
