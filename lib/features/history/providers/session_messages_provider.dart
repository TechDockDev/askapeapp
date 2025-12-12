import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/session_history_model.dart';
import '../../../core/controllers/dio_controller.dart';

/// State for session messages
class SessionMessagesState {
  final String? sessionId;
  final SessionInfoModel? sessionInfo;
  final List<SessionMessageModel> messages;
  final bool isLoading;
  final String? error;

  const SessionMessagesState({
    this.sessionId,
    this.sessionInfo,
    this.messages = const [],
    this.isLoading = false,
    this.error,
  });

  SessionMessagesState copyWith({
    String? sessionId,
    SessionInfoModel? sessionInfo,
    List<SessionMessageModel>? messages,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearSession = false,
  }) {
    return SessionMessagesState(
      sessionId: clearSession ? null : (sessionId ?? this.sessionId),
      sessionInfo: clearSession ? null : (sessionInfo ?? this.sessionInfo),
      messages: clearSession ? [] : (messages ?? this.messages),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Provider for session messages
final sessionMessagesProvider =
    NotifierProvider<SessionMessagesNotifier, SessionMessagesState>(
      SessionMessagesNotifier.new,
    );

class SessionMessagesNotifier extends Notifier<SessionMessagesState> {
  final DioController _dioController = DioController();
  
  // Cache settings
  static const String _cacheKeyPrefix = 'session_messages_';
  static const int _maxCachedMessages = 10;

  @override
  SessionMessagesState build() {
    return const SessionMessagesState();
  }

  /// Load session messages
  /// For authenticated users: fetch from API
  /// For guests: load from local cache
  Future<void> loadSessionMessages(String sessionId) async {
    state = state.copyWith(sessionId: sessionId, isLoading: true, clearError: true);

    // Check if user has a valid token
    final token = await _dioController.getToken();
    
    if (token != null && token.isNotEmpty) {
      // Authenticated user - fetch from API
      await _fetchFromApi(sessionId);
    } else {
      // Guest user - load from local cache
      await _loadFromCache(sessionId);
    }
  }

  /// Fetch messages from API
  Future<void> _fetchFromApi(String sessionId) async {
    try {
      final response = await _dioController.getSessionHistory(sessionId);
      final data = SessionHistoryResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (data.success) {
        // Cache messages locally
        await _cacheMessages(sessionId, data.messages);
        
        state = state.copyWith(
          isLoading: false,
          sessionInfo: data.session,
          messages: data.messages,
        );
        print('✅ Loaded ${data.messageCount} messages from API');
      } else {
        state = state.copyWith(
          isLoading: false,
          error: data.error ?? 'Failed to load messages',
        );
      }
    } catch (e) {
      print('❌ Error fetching messages: $e');
      // Try to load from cache on error
      await _loadFromCache(sessionId);
      if (state.messages.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to load messages',
        );
      }
    }
  }

  /// Load messages from local cache
  Future<void> _loadFromCache(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString('$_cacheKeyPrefix$sessionId');
      
      if (cachedData != null && cachedData.isNotEmpty) {
        final List<dynamic> jsonList = jsonDecode(cachedData);
        final messages = jsonList
            .map((j) => SessionMessageModel.fromJson(j as Map<String, dynamic>))
            .toList();
        
        state = state.copyWith(
          isLoading: false,
          messages: messages,
        );
        print('📦 Loaded ${messages.length} messages from cache');
      } else {
        state = state.copyWith(isLoading: false, messages: []);
      }
    } catch (e) {
      print('❌ Error loading cached messages: $e');
      state = state.copyWith(isLoading: false, messages: []);
    }
  }

  /// Cache messages locally
  Future<void> _cacheMessages(String sessionId, List<SessionMessageModel> messages) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Cache only last N messages
      final toCache = messages.length > _maxCachedMessages
          ? messages.sublist(messages.length - _maxCachedMessages)
          : messages;
      final jsonList = toCache.map((m) => m.toJson()).toList();
      await prefs.setString('$_cacheKeyPrefix$sessionId', jsonEncode(jsonList));
      print('💾 Cached ${toCache.length} messages for session $sessionId');
    } catch (e) {
      print('❌ Error caching messages: $e');
    }
  }

  /// Add a message to current session (for real-time updates)
  void addMessage(SessionMessageModel message) {
    final updatedMessages = [...state.messages, message];
    state = state.copyWith(messages: updatedMessages);
    
    // Update cache if we have a sessionId
    if (state.sessionId != null) {
      _cacheMessages(state.sessionId!, updatedMessages);
    }
  }

  /// Update last message (for streaming AI responses)
  void updateLastMessage(SessionMessageModel updatedMessage) {
    if (state.messages.isEmpty) return;
    
    final messages = [...state.messages];
    messages[messages.length - 1] = updatedMessage;
    state = state.copyWith(messages: messages);
  }

  /// Clear current session
  void clearSession() {
    state = state.copyWith(clearSession: true);
  }

  /// Clear cache for a specific session
  Future<void> clearCache(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cacheKeyPrefix$sessionId');
    } catch (e) {
      print('❌ Error clearing cache: $e');
    }
  }
}
