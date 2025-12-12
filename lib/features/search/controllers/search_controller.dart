import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';
import '../models/search_model.dart';
import '../providers/models_provider.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/services/local_storage_service.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../history/providers/sessions_provider.dart';
import '../../history/providers/session_messages_provider.dart';
import '../../history/models/session_model.dart';
import '../../history/models/session_history_model.dart';
import '../../../core/controllers/dio_controller.dart';
import '../models/typing_user_model.dart';

// Re-export the models providers for convenience
export '../providers/models_provider.dart';

// Provider for History with persistence
final historyProvider =
    StateNotifierProvider<HistoryNotifier, List<Map<String, dynamic>>>((ref) {
      return HistoryNotifier();
    });

class HistoryNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final LocalStorageService _localStorage = LocalStorageService();

  HistoryNotifier() : super([]) {
    _loadFromStorage();
  }

  /// Load history from local storage on init
  Future<void> _loadFromStorage() async {
    final history = await _localStorage.loadGuestHistory();
    state = history;
  }

  /// Add a new history item
  void addHistoryItem(Map<String, dynamic> item) {
    state = [item, ...state];
    _localStorage.saveGuestHistory(state);
  }

  /// Delete a history item by id
  Future<void> deleteHistoryItem(String id) async {
    state = state.where((item) => item['id'] != id).toList();
    await _localStorage.deleteGuestConversation(id);
  }

  /// Clear all history
  Future<void> clearAll() async {
    state = [];
    await _localStorage.clearAllGuestData();
  }

  /// Refresh from storage
  Future<void> refresh() async {
    await _loadFromStorage();
  }
}

// Provider for Current Conversation ID
final currentConversationIdProvider = StateProvider<String?>((ref) => null);

// Provider for Socket Service
final socketServiceProvider = Provider<SocketService>((ref) {
  final service = SocketService();
  ref.onDispose(() => service.dispose());
  return service;
});

// Provider to track connection status
final isConnectedProvider = StreamProvider<bool>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.connectionStatusStream;
});

// Provider for connection state (more detailed)
final connectionStateProvider = StreamProvider<ConnectionState>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.connectionStateStream;
});

// Provider for socket errors
final socketErrorProvider = StreamProvider<SocketException?>((ref) {
  final socketService = ref.watch(socketServiceProvider);
  return socketService.errorStream;
});

// Provider for typing users in current session (for group chats)
final typingUsersProvider =
    StateNotifierProvider<TypingUsersNotifier, List<TypingUser>>((ref) {
      return TypingUsersNotifier(ref);
    });

/// Notifier that manages typing users state based on socket events
class TypingUsersNotifier extends StateNotifier<List<TypingUser>> {
  final Ref _ref;
  StreamSubscription? _typingStartedSub;
  StreamSubscription? _typingStoppedSub;

  TypingUsersNotifier(this._ref) : super([]) {
    _setupListeners();
  }

  void _setupListeners() {
    final socketService = _ref.read(socketServiceProvider);

    _typingStartedSub = socketService.typingStartedStream.listen((data) {
      final sessionId = data['sessionId'] as String?;
      final currentSessionId = _ref.read(currentConversationIdProvider);

      // Only process if the typing event is for the current session
      if (sessionId != null && sessionId == currentSessionId) {
        final userData = data['user'] as Map<String, dynamic>?;
        if (userData != null) {
          final typingUser = TypingUser.fromJson(userData);
          // Check if user is already in the list
          if (!state.any((u) => u.id == typingUser.id)) {
            state = [...state, typingUser];
          }
        }
      }
    });

    _typingStoppedSub = socketService.typingStoppedStream.listen((data) {
      final sessionId = data['sessionId'] as String?;
      final currentSessionId = _ref.read(currentConversationIdProvider);

      if (sessionId != null && sessionId == currentSessionId) {
        final userId =
            data['userId'] as String? ??
            (data['user'] as Map<String, dynamic>?)?['id'] as String?;
        if (userId != null) {
          state = state.where((u) => u.id != userId).toList();
        }
      }
    });
  }

  /// Clear all typing users (e.g., when changing conversations)
  void clear() {
    state = [];
  }

  @override
  void dispose() {
    _typingStartedSub?.cancel();
    _typingStoppedSub?.cancel();
    super.dispose();
  }
}

final searchControllerProvider =
    StateNotifierProvider<SearchController, AsyncValue<List<ChatMessage>>>((
      ref,
    ) {
      return SearchController(ref);
    });

class SearchController extends StateNotifier<AsyncValue<List<ChatMessage>>> {
  final Ref _ref;
  late final SocketService _socketService;
  StreamSubscription? _messageResponseSub;
  StreamSubscription? _messageSavedSub;
  StreamSubscription? _sessionHistorySub;
  StreamSubscription? _allResponsesCompleteSub;
  StreamSubscription? _errorSub;
  StreamSubscription? _modelErrorSub;
  StreamSubscription? _messageChunkSub;
  StreamSubscription? _connectionStateSub;
  StreamSubscription?
  _newMessageSub; // For group chat messages from other users
  StreamSubscription?
  _streamingStartedSub; // For creating placeholders for incoming group messages

  // Track message IDs that we created (to distinguish from other users' messages)
  final Set<String> _ownMessageIds = {};

  SearchController(this._ref) : super(const AsyncValue.data([])) {
    _socketService = _ref.read(socketServiceProvider);
    // LAZY CONNECTION: Don't connect on init, only when needed
    // _initializeSocket(); // Removed - now connects on demand
    _setupListeners();
  }

  @override
  void dispose() {
    // Cancel all subscriptions to prevent memory leaks
    _messageResponseSub?.cancel();
    _messageSavedSub?.cancel();
    _sessionHistorySub?.cancel();
    _allResponsesCompleteSub?.cancel();
    _errorSub?.cancel();
    _modelErrorSub?.cancel();
    _messageChunkSub?.cancel();
    _connectionStateSub?.cancel();
    _newMessageSub?.cancel();
    _streamingStartedSub?.cancel();
    // Leave session and disconnect on disposal
    _socketService.leaveSession();
    super.dispose();
  }

  final _uuid = const Uuid();
  final Map<String, List<ChatMessage>> _conversations = {};
  String? _currentConversationId;
  String? _lastError;

  String? get lastError => _lastError;
  String? get currentConversationId => _currentConversationId;

  /// Ensure socket is connected before performing actions
  Future<void> _ensureConnected() async {
    if (!_socketService.isConnected && !_socketService.isPaused) {
      try {
        await _socketService.connect();
      } catch (e) {
        if (e is SocketException) {
          _lastError = e.userMessage;
          _socketService.debugLog('Connection error: ${e.userMessage}');
        }
      }
    }
  }

  void _setupListeners() {
    _messageResponseSub = _socketService.messageResponseStream.listen((data) {
      _handleAiResponse(data);
    });

    // Listen for streaming chunks
    _messageChunkSub = _socketService.messageChunkStream.listen((data) {
      _handleStreamingChunk(data);
    });

    _messageSavedSub = _socketService.messageSavedStream.listen((data) {
      _socketService.debugLog('Message saved on server: ${data['id']}');
    });

    _sessionHistorySub = _socketService.sessionHistoryStream.listen((messages) {
      _handleSessionHistory(messages);
    });

    _allResponsesCompleteSub = _socketService.allResponsesCompleteStream.listen(
      (data) {
        _socketService.debugLog('All responses complete');
        _markResponsesComplete();
      },
    );

    _errorSub = _socketService.errorStream.listen((error) {
      _lastError = error.userMessage;
      _socketService.debugLog('Socket error: ${error.message}');
      _handleConnectionError(error);
    });

    _modelErrorSub = _socketService.modelErrorStream.listen((data) {
      final modelId = data['modelId'] as String? ?? 'unknown';
      final error = data['error'] as String? ?? 'Unknown error';
      _socketService.debugLog('Model $modelId error: $error');
      _handleModelError(data);
    });

    _connectionStateSub = _socketService.connectionStateStream.listen((state) {
      _socketService.debugLog('Connection state: $state');
      if (state == ConnectionState.connected &&
          _currentConversationId != null) {
        // Rejoin session on reconnection
        _socketService.joinSession(_currentConversationId!);
      }
    });

    // Listen for new messages from other users in group chats
    _newMessageSub = _socketService.newMessageStream.listen((data) {
      _handleNewGroupMessage(data);
    });

    // Listen for streaming started to create placeholders for group messages
    _streamingStartedSub = _socketService.streamingStartedStream.listen((data) {
      _handleStreamingStarted(data);
    });
  }

  /// Handle incoming messages from other users in group chats
  /// Backend sends: {id, role, content, userId, sender: {name, avatar}, createdAt}
  void _handleNewGroupMessage(Map<String, dynamic> data) {
    _socketService.debugLog('Handling new group message: $data');

    // Extract message data from backend structure
    final messageId = data['id'] as String? ?? _uuid.v4();
    final messageText = data['content'] as String? ?? '';
    final senderId = data['userId'] as String?;
    final sessionId = data['sessionId'] as String?;

    // Extract sender info from nested sender object
    final sender = data['sender'] as Map<String, dynamic>?;
    final senderName = sender?['name'] as String? ?? 'User';
    final senderAvatar = sender?['avatar'] as String?;

    // Only process if it belongs to current conversation (if sessionId provided)
    if (sessionId != null && sessionId != _currentConversationId) {
      _socketService.debugLog('Message not for current session, ignoring');
      return;
    }

    // Skip if this is from the current user (we already show our own messages)
    final currentUserId = _ref.read(authControllerProvider).user?.id;
    if (senderId != null && senderId == currentUserId) {
      _socketService.debugLog('Message from current user, ignoring');
      return;
    }

    // Check if this is a group chat (only show sender name/avatar in group chats)
    final sessionsState = _ref.read(sessionsProvider);
    final currentSession = sessionsState.sessions
        .where((s) => s.sessionId == _currentConversationId)
        .firstOrNull;
    final isGroupChat =
        currentSession != null && currentSession.participantsCount > 1;

    // Create a new user message from the group participant
    // Only include sender info for group chats
    final newMessage = ChatMessage(
      id: messageId,
      text: messageText,
      isUser: true, // It's a user message (from another participant)
      timestamp: DateTime.now(),
      senderName: isGroupChat ? senderName : null,
      senderAvatar: isGroupChat ? senderAvatar : null,
    );

    // Add to current messages
    final currentMessages = state.value ?? [];
    final updatedMessages = [...currentMessages, newMessage];
    state = AsyncValue.data(updatedMessages);

    // Update conversations cache
    if (_currentConversationId != null) {
      _conversations[_currentConversationId!] = updatedMessages;
    }

    _socketService.debugLog(
      'Added new group message from $senderName: $messageText',
    );
  }

  /// Handle streaming_started event to create AI placeholder for group messages
  /// This is called when another user in the group sends a message and AI starts responding
  void _handleStreamingStarted(Map<String, dynamic> data) {
    final sessionId = data['sessionId'] as String?;
    final messageId = data['messageId'] as String?;
    final models = data['models'] as List<dynamic>? ?? [];

    _socketService.debugLog(
      'Handling streaming_started: sessionId=$sessionId, messageId=$messageId, models=${models.length}',
    );

    // Only process if it belongs to current conversation
    if (sessionId != _currentConversationId) {
      _socketService.debugLog('Streaming not for current session, ignoring');
      return;
    }

    // Skip if this is for our own message (we already have a placeholder)
    if (messageId != null && _ownMessageIds.contains(messageId)) {
      _socketService.debugLog('Streaming for our own message, ignoring');
      return;
    }

    // Check if we already have a pending AI message (placeholder)
    final currentMessages = state.value ?? [];
    if (currentMessages.isNotEmpty && !currentMessages.last.isUser) {
      // Check if this is an empty placeholder that matches the messageId
      final lastMsg = currentMessages.last;
      // If the last message already has a matching structure, skip
      if (lastMsg.aiResponses.any((r) => r.content.isEmpty)) {
        _socketService.debugLog('Already have empty AI placeholder, using it');
        return;
      }
    }

    // Create a new AI placeholder message for this group message
    final aiResponses = models.map((m) {
      final modelMap = m as Map<String, dynamic>;
      return AiResponse(
        modelId: modelMap['id'] as String? ?? 'unknown',
        modelName: modelMap['name'] as String? ?? 'AI',
        content: '', // Will be filled by streaming chunks
        sources: [],
      );
    }).toList();

    if (aiResponses.isEmpty) {
      _socketService.debugLog('No models in streaming_started, ignoring');
      return;
    }

    final aiMessage = ChatMessage(
      id: messageId ?? _uuid.v4(),
      text: '',
      isUser: false,
      aiResponses: aiResponses,
      timestamp: DateTime.now(),
    );

    // Add the AI placeholder to messages
    final updatedMessages = [...currentMessages, aiMessage];
    state = AsyncValue.data(updatedMessages);

    // Update conversations cache
    if (_currentConversationId != null) {
      _conversations[_currentConversationId!] = updatedMessages;
    }

    _socketService.debugLog(
      'Created AI placeholder for group message with ${aiResponses.length} models',
    );
  }

  void _handleConnectionError(SocketException error) {
    // Update UI to show connection error
    final currentMessages = state.value ?? [];
    if (currentMessages.isNotEmpty && !currentMessages.last.isUser) {
      // Add error message to pending AI responses
      final lastMsg = currentMessages.last;
      final hasIncompleteResponses = lastMsg.aiResponses.any(
        (r) =>
            r.content.isEmpty ||
            (!r.content.contains('.') && r.content.length < 50),
      );

      if (hasIncompleteResponses) {
        final updatedResponses = lastMsg.aiResponses.map((r) {
          if (r.content.isEmpty) {
            return r.copyWith(content: '⚠️ ${error.userMessage}');
          }
          return r;
        }).toList();

        final updatedMsg = lastMsg.copyWith(aiResponses: updatedResponses);
        final updatedMessages = [...currentMessages];
        updatedMessages[updatedMessages.length - 1] = updatedMsg;
        state = AsyncValue.data(updatedMessages);
      }
    }
  }

  void _markResponsesComplete() {
    // Mark all in-progress responses as complete
    final currentMessages = state.value ?? [];
    if (currentMessages.isNotEmpty && !currentMessages.last.isUser) {
      // Responses are complete - no action needed for now
      // Could add a "complete" flag if needed
    }
  }

  // Handle streaming chunks for real-time UI updates
  void _handleStreamingChunk(Map<String, dynamic> data) {
    final modelId = data['modelId'] as String? ?? 'unknown';
    final fullContent = data['fullContent'] as String? ?? '';

    final currentMessages = state.value ?? [];
    if (currentMessages.isEmpty || currentMessages.last.isUser) return;

    final lastMsg = currentMessages.last;
    final updatedResponses = lastMsg.aiResponses.map((r) {
      if (r.modelId == modelId) {
        return r.copyWith(content: fullContent);
      }
      return r;
    }).toList();

    final updatedMsg = lastMsg.copyWith(aiResponses: updatedResponses);
    final updatedMessages = [...currentMessages];
    updatedMessages[updatedMessages.length - 1] = updatedMsg;
    state = AsyncValue.data(updatedMessages);
  }

  void _handleAiResponse(Map<String, dynamic> data) {
    final modelId = data['modelId'] as String? ?? 'unknown';
    final content = data['content'] as String? ?? '';
    final messageId = data['id'] as String? ?? _uuid.v4();

    final currentMessages = state.value ?? [];

    // Find the model info
    final selectedModels = _ref.read(selectedModelsProvider);
    final modelInfo = selectedModels.firstWhere(
      (m) =>
          m.id == modelId ||
          m.name.toLowerCase().contains(modelId.toLowerCase()),
      orElse: () => SearchModel(id: modelId, name: modelId, icon: 'smart_toy'),
    );

    final newResponse = AiResponse(
      modelId: modelId,
      modelName: modelInfo.name,
      content: content,
      sources: [],
    );

    // Check if there's an existing AI message to update
    if (currentMessages.isNotEmpty && !currentMessages.last.isUser) {
      final lastMsg = currentMessages.last;
      final updatedResponses = [...lastMsg.aiResponses];
      final existingIdx = updatedResponses.indexWhere(
        (r) => r.modelId == modelId,
      );

      if (existingIdx >= 0) {
        updatedResponses[existingIdx] = newResponse;
      } else {
        updatedResponses.add(newResponse);
      }

      final updatedMsg = lastMsg.copyWith(aiResponses: updatedResponses);
      final updatedMessages = [...currentMessages];
      updatedMessages[updatedMessages.length - 1] = updatedMsg;
      state = AsyncValue.data(updatedMessages);

      if (_currentConversationId != null) {
        _conversations[_currentConversationId!] = updatedMessages;
      }
    } else {
      // Create new AI message
      final aiMessage = ChatMessage(
        id: messageId,
        text: '',
        isUser: false,
        aiResponses: [newResponse],
        timestamp: DateTime.now(),
      );

      final updatedMessages = [...currentMessages, aiMessage];
      state = AsyncValue.data(updatedMessages);

      if (_currentConversationId != null) {
        _conversations[_currentConversationId!] = updatedMessages;
      }
    }
  }

  void _handleSessionHistory(List<dynamic> messages) {
    // If we already have messages in state, don't overwrite with history
    // This happens when we send a message and session_history arrives after
    final currentMessages = state.value ?? [];
    if (currentMessages.isNotEmpty) {
      print(
        'DEBUG: Ignoring session_history - already have ${currentMessages.length} messages',
      );
      return;
    }

    final chatMessages = messages.map((m) {
      final data = Map<String, dynamic>.from(m);
      if (data['role'] == 'USER') {
        // Parse sender info for group chats
        final senderData = data['sender'] as Map<String, dynamic>?;
        return ChatMessage(
          id: data['id'] ?? _uuid.v4(),
          text: data['content'] ?? '',
          isUser: true,
          timestamp:
              DateTime.tryParse(data['createdAt'] ?? '') ?? DateTime.now(),
          senderName: senderData?['name'] as String?,
          senderAvatar: senderData?['avatar'] as String?,
        );
      } else {
        // AI message - parse aiResponses array from backend
        final aiResponsesData = data['aiResponses'] as List<dynamic>? ?? [];
        final List<AiResponse> aiResponses;

        if (aiResponsesData.isNotEmpty) {
          // Parse aiResponses array from backend format
          aiResponses = aiResponsesData.map((r) {
            final responseData = Map<String, dynamic>.from(r);
            return AiResponse(
              modelId: responseData['modelId'] ?? 'unknown',
              modelName: responseData['modelId'] ?? 'AI',
              content: responseData['content'] ?? '',
              sources: [],
            );
          }).toList();
        } else {
          // Fallback: single response format
          aiResponses = [
            AiResponse(
              modelId: data['modelId'] ?? 'unknown',
              modelName: data['modelId'] ?? 'AI',
              content: data['content'] ?? '',
              sources: [],
            ),
          ];
        }

        return ChatMessage(
          id: data['id'] ?? _uuid.v4(),
          text: '',
          isUser: false,
          aiResponses: aiResponses,
          timestamp:
              DateTime.tryParse(data['createdAt'] ?? '') ?? DateTime.now(),
        );
      }
    }).toList();

    print(
      'DEBUG: Setting state with ${chatMessages.length} messages from history',
    );
    state = AsyncValue.data(chatMessages);
    if (_currentConversationId != null) {
      _conversations[_currentConversationId!] = chatMessages;
    }
  }

  void _handleModelError(Map<String, dynamic> data) {
    final modelId = data['modelId'] as String? ?? 'unknown';
    final error = data['error'] as String? ?? 'Unknown error';

    final currentMessages = state.value ?? [];
    if (currentMessages.isNotEmpty && !currentMessages.last.isUser) {
      final lastMsg = currentMessages.last;
      final updatedResponses = lastMsg.aiResponses.map((r) {
        if (r.modelId == modelId && r.content.isEmpty) {
          return r.copyWith(content: '⚠️ Error: $error');
        }
        return r;
      }).toList();

      final updatedMsg = lastMsg.copyWith(aiResponses: updatedResponses);
      final updatedMessages = [...currentMessages];
      updatedMessages[updatedMessages.length - 1] = updatedMsg;
      state = AsyncValue.data(updatedMessages);
    }
  }

  void startNewChat() {
    _currentConversationId = null;
    _ref.read(currentConversationIdProvider.notifier).state = null;
    // Clear selection in sessions list
    _ref.read(sessionsProvider.notifier).clearSelection();
    state = const AsyncValue.data([]);
  }

  Future<void> loadConversation(String conversationId) async {
    _currentConversationId = conversationId;
    _ref.read(currentConversationIdProvider.notifier).state = conversationId;

    // Get userId for socket
    final userId = await DioController().getUserId();

    // ALWAYS ensure socket is connected when loading a conversation
    // This enables real-time updates for both regular and group chats
    await _ensureConnected();
    _socketService.joinSession(conversationId, userId: userId);

    // Check if conversation is already in memory
    if (_conversations.containsKey(conversationId)) {
      // Conversation exists in memory - display it
      final messages = _conversations[conversationId]!;
      final fixedMessages = _markAllEmptyResponsesAsErrors(messages);
      _conversations[conversationId] = fixedMessages;
      state = AsyncValue.data(fixedMessages);

      // Still fetch in background for latest updates from web app
      _fetchAndUpdateInBackground(conversationId);
      return;
    }

    // Check if user is authenticated
    final token = await DioController().getToken();

    if (token != null && token.isNotEmpty) {
      // STALE-WHILE-REVALIDATE: Show cache immediately, fetch in background
      final cached = await _loadCachedConversation(conversationId);

      if (cached != null && cached.isNotEmpty) {
        // Show cached data instantly (no loading state!)
        _conversations[conversationId] = cached;
        state = AsyncValue.data(cached);
        print('📦 Showing cached data instantly');

        // Fetch fresh data in background
        _fetchAndUpdateInBackground(conversationId);
      } else {
        // No cache - must show loading and wait for API
        state = const AsyncValue.loading();
        await _fetchFromApiAndCache(conversationId);
      }
    } else {
      // Guest user - try cache first, socket already joined above
      final cached = await _loadCachedConversation(conversationId);
      if (cached != null && cached.isNotEmpty) {
        _conversations[conversationId] = cached;
        state = AsyncValue.data(cached);
        print('📦 Guest: Loaded from cache');
      } else {
        state = const AsyncValue.data([]);
        // Socket already joined above
      }
    }
  }

  /// Fetch from API in background and update UI silently
  Future<void> _fetchAndUpdateInBackground(String conversationId) async {
    try {
      final response = await DioController().getSessionHistory(conversationId);
      final data = SessionHistoryResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (data.success && data.messages.isNotEmpty) {
        final chatMessages = _convertApiMessagesToChatMessages(data.messages);

        // Check if data is different from current
        final currentMessages = _conversations[conversationId];
        if (_hasNewMessages(currentMessages, chatMessages)) {
          _conversations[conversationId] = chatMessages;
          state = AsyncValue.data(chatMessages);
          await _cacheConversation(conversationId, chatMessages);
          print('🔄 Updated with ${data.messageCount} fresh messages from API');
        } else {
          print('✅ Cache was up-to-date');
        }
      }
    } catch (e) {
      // Silent failure - don't show error since we have cached data
      print('⚠️ Background refresh failed: $e');
    }
  }

  /// Check if API response has new/different messages
  bool _hasNewMessages(List<ChatMessage>? current, List<ChatMessage> fresh) {
    if (current == null) return true;
    if (current.length != fresh.length) return true;
    // Compare last message IDs
    if (current.isEmpty || fresh.isEmpty) return true;
    return current.last.id != fresh.last.id;
  }

  /// Fetch from API and cache (blocking - used when no cache exists)
  Future<void> _fetchFromApiAndCache(String conversationId) async {
    try {
      final response = await DioController().getSessionHistory(conversationId);
      final data = SessionHistoryResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (data.success && data.messages.isNotEmpty) {
        final chatMessages = _convertApiMessagesToChatMessages(data.messages);
        _conversations[conversationId] = chatMessages;
        state = AsyncValue.data(chatMessages);
        await _cacheConversation(conversationId, chatMessages);
        print('✅ Loaded ${data.messageCount} messages from API');
      } else {
        state = const AsyncValue.data([]);
        final userId = await DioController().getUserId();
        _socketService.joinSession(conversationId, userId: userId);
      }
    } catch (e) {
      print('❌ Error loading from API: $e');
      state = const AsyncValue.data([]);
      final userId = await DioController().getUserId();
      _socketService.joinSession(conversationId, userId: userId);
    }
  }

  /// Cache conversation locally (last 10 messages)
  static const String _cacheKeyPrefix = 'chat_messages_';
  static const int _maxCachedMessages = 10;

  Future<void> _cacheConversation(
    String conversationId,
    List<ChatMessage> messages,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final toCache = messages.length > _maxCachedMessages
          ? messages.sublist(messages.length - _maxCachedMessages)
          : messages;

      final jsonList = toCache
          .map(
            (m) => {
              'id': m.id,
              'text': m.text,
              'isUser': m.isUser,
              'timestamp': m.timestamp.toIso8601String(),
              'aiResponses': m.aiResponses
                  .map(
                    (r) => {
                      'modelId': r.modelId,
                      'modelName': r.modelName,
                      'content': r.content,
                      'sources': r.sources,
                    },
                  )
                  .toList(),
            },
          )
          .toList();

      await prefs.setString(
        '$_cacheKeyPrefix$conversationId',
        jsonEncode(jsonList),
      );
      print('💾 Cached ${toCache.length} messages for session $conversationId');
    } catch (e) {
      print('❌ Error caching conversation: $e');
    }
  }

  Future<List<ChatMessage>?> _loadCachedConversation(
    String conversationId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString('$_cacheKeyPrefix$conversationId');

      if (cachedData == null || cachedData.isEmpty) return null;

      final List<dynamic> jsonList = jsonDecode(cachedData);
      return jsonList.map((j) {
        final json = j as Map<String, dynamic>;
        return ChatMessage(
          id: json['id'] as String,
          text: json['text'] as String,
          isUser: json['isUser'] as bool,
          timestamp: DateTime.parse(json['timestamp'] as String),
          aiResponses: (json['aiResponses'] as List).map((r) {
            final resp = r as Map<String, dynamic>;
            return AiResponse(
              modelId: resp['modelId'] as String,
              modelName: resp['modelName'] as String,
              content: resp['content'] as String,
              sources: List<String>.from(resp['sources'] as List? ?? []),
            );
          }).toList(),
        );
      }).toList();
    } catch (e) {
      print('❌ Error loading cached conversation: $e');
      return null;
    }
  }

  /// Convert API SessionMessageModel to ChatMessage format
  List<ChatMessage> _convertApiMessagesToChatMessages(
    List<SessionMessageModel> apiMessages,
  ) {
    final chatMessages = <ChatMessage>[];

    for (final msg in apiMessages) {
      if (msg.isUser) {
        // User message - include sender info for group chats
        chatMessages.add(
          ChatMessage(
            id: msg.id,
            text: msg.content,
            isUser: true,
            timestamp: msg.createdAt,
            senderName: msg.sender?.name,
            senderAvatar: msg.sender?.avatar,
          ),
        );
      } else {
        // AI message with responses
        chatMessages.add(
          ChatMessage(
            id: msg.id,
            text: '',
            isUser: false,
            timestamp: msg.createdAt,
            aiResponses: msg.aiResponses
                .map(
                  (r) => AiResponse(
                    modelId: r.modelId,
                    modelName: r.modelName,
                    content: r.content,
                    sources: r.sources,
                  ),
                )
                .toList(),
          ),
        );
      }
    }

    return chatMessages;
  }

  /// Mark all empty responses in a conversation as errors
  /// Used when loading old conversations that may have incomplete responses
  List<ChatMessage> _markAllEmptyResponsesAsErrors(List<ChatMessage> messages) {
    return messages.map((message) {
      if (message.isUser || message.aiResponses.isEmpty) return message;

      final hasEmptyResponses = message.aiResponses.any(
        (r) => r.content.isEmpty,
      );
      if (!hasEmptyResponses) return message;

      final updatedResponses = message.aiResponses.map((r) {
        if (r.content.isEmpty) {
          return r.copyWith(
            content: '⚠️ Error generating response. Please try again.',
          );
        }
        return r;
      }).toList();

      return message.copyWith(aiResponses: updatedResponses);
    }).toList();
  }

  Future<void> sendPrompt(String text, List<SearchModel> models) async {
    if (text.trim().isEmpty || models.isEmpty) return;

    // Get userId for socket (if authenticated)
    final userId = await DioController().getUserId();

    // If this is the first message, create a new conversation ID and add to history
    if (_currentConversationId == null) {
      _currentConversationId = _uuid.v4();
      _ref.read(currentConversationIdProvider.notifier).state =
          _currentConversationId;

      // Check if user is authenticated
      final authState = _ref.read(authControllerProvider);

      if (authState.isLoggedIn) {
        // Authenticated user: Add to sessionsProvider (syncs with API)
        // participantsCount = 1 to show in Recent, backend will update if it's a group
        final newSession = SessionModel(
          sessionId: _currentConversationId!,
          title: text.length > 50 ? '${text.substring(0, 47)}...' : text,
          messageCount: 1,
          participantsCount: 1, // Always 1 for new chats (Recent section)
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _ref.read(sessionsProvider.notifier).addSession(newSession);
      } else {
        // Guest user: Add to local historyProvider
        final newHistoryItem = {
          'id': _currentConversationId,
          'query': text,
          'model': models.map((m) => m.name).join(', '),
          'timestamp': DateTime.now().toIso8601String(),
        };
        _ref.read(historyProvider.notifier).addHistoryItem(newHistoryItem);
      }
    }

    // LAZY CONNECTION: Ensure socket is connected before sending
    await _ensureConnected();

    // Join session before sending message (ensures we're in the room)
    _socketService.joinSession(_currentConversationId!, userId: userId);

    final currentMessages = state.value ?? [];

    // 1. Add User Message immediately
    final userMessage = ChatMessage(
      id: _uuid.v4(),
      text: text,
      isUser: true,
      timestamp: DateTime.now(),
    );

    // 2. Create placeholder AI message with empty responses for each model
    final aiMessage = ChatMessage(
      id: _uuid.v4(),
      text: '',
      isUser: false,
      aiResponses: models
          .map(
            (m) => AiResponse(
              modelId: m.id,
              modelName: m.name,
              content: '', // Will be filled by WebSocket responses
              sources: [],
            ),
          )
          .toList(),
      timestamp: DateTime.now(),
    );

    // Track this message ID as our own (to avoid duplicate placeholders from streaming_started)
    _ownMessageIds.add(aiMessage.id);

    final updatedMessages = [...currentMessages, userMessage, aiMessage];
    print('DEBUG: Updating state with ${updatedMessages.length} messages');
    state = AsyncValue.data(updatedMessages);
    print('DEBUG: State updated - UI should rebuild now');
    _conversations[_currentConversationId!] = updatedMessages;

    // 3. Send message via WebSocket with userId (already defined at start of function)

    // 3. Send message via WebSocket with userId
    _socketService.sendMessage(
      sessionId: _currentConversationId!,
      message: text,
      modelIds: models.map((m) => m.id).toList(),
      userId: userId,
    );

    // 4. Set a timeout to mark empty responses as errors
    final messageId = aiMessage.id;
    final conversationId = _currentConversationId!;
    Future.delayed(const Duration(seconds: 30), () {
      _markEmptyResponsesAsError(conversationId, messageId);
    });
  }

  /// Mark any remaining empty responses as errors after timeout
  void _markEmptyResponsesAsError(String conversationId, String messageId) {
    if (_currentConversationId != conversationId) return;

    final currentMessages = state.value ?? [];
    if (currentMessages.isEmpty) return;

    final messageIndex = currentMessages.indexWhere((m) => m.id == messageId);
    if (messageIndex == -1) return;

    final message = currentMessages[messageIndex];
    if (message.isUser) return;

    // Check if any responses are still empty
    final hasEmptyResponses = message.aiResponses.any((r) => r.content.isEmpty);
    if (!hasEmptyResponses) return;

    // Mark empty responses as errors
    final updatedResponses = message.aiResponses.map((r) {
      if (r.content.isEmpty) {
        return r.copyWith(
          content: '⚠️ Error generating response. Please try again.',
        );
      }
      return r;
    }).toList();

    final updatedMessage = message.copyWith(aiResponses: updatedResponses);
    final updatedMessages = [...currentMessages];
    updatedMessages[messageIndex] = updatedMessage;

    state = AsyncValue.data(updatedMessages);
    _conversations[conversationId] = updatedMessages;
  }
}
