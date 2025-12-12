import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/session_model.dart';
import '../../../core/controllers/dio_controller.dart';
import '../../auth/controllers/auth_controller.dart';

// Sessions state class
class SessionsState {
  final List<SessionModel> sessions;
  final bool isLoading;
  final String? error;
  final String? selectedSessionId;

  const SessionsState({
    this.sessions = const [],
    this.isLoading = false,
    this.error,
    this.selectedSessionId,
  });

  SessionsState copyWith({
    List<SessionModel>? sessions,
    bool? isLoading,
    String? error,
    String? selectedSessionId,
    bool clearError = false,
    bool clearSelectedSession = false,
  }) {
    return SessionsState(
      sessions: sessions ?? this.sessions,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedSessionId: clearSelectedSession
          ? null
          : (selectedSessionId ?? this.selectedSessionId),
    );
  }
}

// Provider for sessions
final sessionsProvider = NotifierProvider<SessionsNotifier, SessionsState>(
  SessionsNotifier.new,
);

// Provider for selected session
final selectedSessionProvider = Provider<SessionModel?>((ref) {
  final state = ref.watch(sessionsProvider);
  if (state.selectedSessionId == null) return null;
  try {
    return state.sessions.firstWhere(
      (s) => s.sessionId == state.selectedSessionId,
    );
  } catch (_) {
    return null;
  }
});

class SessionsNotifier extends Notifier<SessionsState> {
  final DioController _dioController = DioController();

  // Cache settings
  static const String _cacheKey = 'cached_sessions';
  static const int _maxCachedSessions = 5;

  @override
  SessionsState build() {
    // Defer loading to avoid circular dependency
    // State must be returned BEFORE any async operations
    Future.microtask(() => _loadSessions());
    return const SessionsState(isLoading: true);
  }

  /// Load sessions - STALE-WHILE-REVALIDATE pattern
  /// Shows cached data instantly, fetches fresh data in background
  Future<void> _loadSessions() async {
    // Check if user has a valid token
    final token = await _dioController.getToken();

    if (token != null && token.isNotEmpty) {
      // Authenticated user - stale-while-revalidate
      await loadSessionsFromCache(); // Show cache instantly (if available)
      // DON'T await - let it run in background so UI doesn't wait
      _fetchAndUpdateInBackground(); // Fetch fresh in background (no await!)
    } else {
      // Guest user - load from local cache only
      await loadSessionsFromCache();
    }
  }

  /// Fetch from API in background and MERGE with local (not replace)
  Future<void> _fetchAndUpdateInBackground() async {
    try {
      final response = await _dioController.getSessions();
      final data = SessionsResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (data.success) {
        // MERGE: Keep local sessions that aren't in API yet
        final currentSessions = state.sessions;
        final apiSessionIds = data.sessions.map((s) => s.sessionId).toSet();

        // Find local-only sessions (created but not synced to API)
        final localOnlySessions = currentSessions
            .where((s) => !apiSessionIds.contains(s.sessionId))
            .toList();

        // Merge: API sessions + local-only sessions (sorted by updatedAt)
        final mergedSessions = [...data.sessions, ...localOnlySessions];
        mergedSessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

        // Cache and update state
        await _cacheSessionsLocally(
          mergedSessions.take(_maxCachedSessions).toList(),
        );
        state = state.copyWith(isLoading: false, sessions: mergedSessions);

        if (localOnlySessions.isNotEmpty) {
          print(
            '🔄 Merged ${data.count} API + ${localOnlySessions.length} local sessions',
          );
        } else {
          print('🔄 Updated ${data.count} sessions from API');
        }
      }
    } catch (e) {
      // Silent failure - cache data is already showing
      print('⚠️ Background sessions refresh failed: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  /// Fetch sessions from API (authenticated users only)
  Future<void> fetchSessionsFromApi() async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final response = await _dioController.getSessions();
      final data = SessionsResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (data.success) {
        // Cache the first 5 sessions locally
        await _cacheSessionsLocally(
          data.sessions.take(_maxCachedSessions).toList(),
        );

        state = state.copyWith(isLoading: false, sessions: data.sessions);
        print('✅ Loaded ${data.count} sessions from API');
      } else {
        state = state.copyWith(
          isLoading: false,
          error: data.error ?? 'Failed to load sessions',
        );
      }
    } catch (e) {
      print('❌ Error fetching sessions: $e');
      // Try to load from cache on error
      await loadSessionsFromCache();
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load sessions. Showing cached data.',
      );
    }
  }

  /// Load sessions from local cache (for guests or offline)
  Future<void> loadSessionsFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString(_cacheKey);

      if (cachedData != null && cachedData.isNotEmpty) {
        final List<dynamic> jsonList = jsonDecode(cachedData);
        final sessions = jsonList
            .map((j) => SessionModel.fromJson(j as Map<String, dynamic>))
            .toList();

        state = state.copyWith(isLoading: false, sessions: sessions);
        print('📦 Loaded ${sessions.length} sessions from cache');
      } else {
        state = state.copyWith(isLoading: false, sessions: []);
      }
    } catch (e) {
      print('❌ Error loading cached sessions: $e');
      state = state.copyWith(isLoading: false, sessions: []);
    }
  }

  /// Cache sessions locally
  Future<void> _cacheSessionsLocally(List<SessionModel> sessions) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = sessions.map((s) => s.toJson()).toList();
      await prefs.setString(_cacheKey, jsonEncode(jsonList));
      print('💾 Cached ${sessions.length} sessions locally');
    } catch (e) {
      print('❌ Error caching sessions: $e');
    }
  }

  /// Refresh sessions
  Future<void> refresh() async {
    final authState = ref.read(authControllerProvider);

    if (authState.isLoggedIn) {
      await fetchSessionsFromApi();
    } else {
      await loadSessionsFromCache();
    }
  }

  /// Delete a session
  Future<bool> deleteSession(String sessionId) async {
    final authState = ref.read(authControllerProvider);

    // Optimistically remove from UI
    final updatedSessions = state.sessions
        .where((s) => s.sessionId != sessionId)
        .toList();
    state = state.copyWith(sessions: updatedSessions);

    if (authState.isLoggedIn) {
      try {
        await _dioController.deleteSession(sessionId);
        print('✅ Session deleted: $sessionId');

        // Update cache
        await _cacheSessionsLocally(
          updatedSessions.take(_maxCachedSessions).toList(),
        );
        return true;
      } catch (e) {
        print('❌ Error deleting session: $e');
        // Revert on error
        await refresh();
        return false;
      }
    } else {
      // Guest mode - just update cache
      await _cacheSessionsLocally(updatedSessions);
      return true;
    }
  }

  /// Delete all sessions
  Future<bool> deleteAllSessions() async {
    final authState = ref.read(authControllerProvider);

    state = state.copyWith(sessions: [], clearSelectedSession: true);

    if (authState.isLoggedIn) {
      try {
        await _dioController.deleteAllSessions();
        print('✅ All sessions deleted');
        await _clearCache();
        return true;
      } catch (e) {
        print('❌ Error deleting all sessions: $e');
        await refresh();
        return false;
      }
    } else {
      await _clearCache();
      return true;
    }
  }

  /// Clear local cache
  Future<void> _clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKey);
    } catch (e) {
      print('❌ Error clearing cache: $e');
    }
  }

  /// Select a session
  void selectSession(String? sessionId) {
    state = state.copyWith(selectedSessionId: sessionId);
  }

  /// Clear session selection (for new chat)
  void clearSelection() {
    state = state.copyWith(clearSelectedSession: true);
  }

  /// Add a new session (called when first message sent)
  /// Selects the new session since it's the current active chat
  void addSession(SessionModel session) {
    // Add at the beginning (most recent first)
    final updatedSessions = [session, ...state.sessions];
    state = state.copyWith(
      sessions: updatedSessions,
      // SELECT the new session - it's the current active chat
      selectedSessionId: session.sessionId,
    );

    // Update cache
    _cacheSessionsLocally(updatedSessions.take(_maxCachedSessions).toList());
  }

  /// Update session title
  void updateSessionTitle(String sessionId, String newTitle) {
    final updatedSessions = state.sessions.map((s) {
      if (s.sessionId == sessionId) {
        return s.copyWith(title: newTitle);
      }
      return s;
    }).toList();

    state = state.copyWith(sessions: updatedSessions);
    _cacheSessionsLocally(updatedSessions.take(_maxCachedSessions).toList());
  }

  /// Convert a session to a group (sets participantsCount to 1)
  /// Called when user clicks "Create Group" or "Make this a Group"
  void convertToGroup(String sessionId) {
    final updatedSessions = state.sessions.map((s) {
      if (s.sessionId == sessionId) {
        return s.copyWith(participantsCount: 1);
      }
      return s;
    }).toList();

    state = state.copyWith(sessions: updatedSessions);
    _cacheSessionsLocally(updatedSessions.take(_maxCachedSessions).toList());
    print('✅ Session $sessionId converted to group');
  }

  /// Join a group session by sessionId
  /// Calls API and adds the session to local list
  Future<bool> joinGroup(String sessionId) async {
    try {
      final response = await _dioController.joinGroup(sessionId);
      final data = response.data as Map<String, dynamic>;

      if (data['success'] == true) {
        print('✅ Joined group: $sessionId');

        // Refresh sessions from server to get updated list
        await refresh();

        // Select the joined session
        state = state.copyWith(selectedSessionId: sessionId);

        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error joining group: $e');
      return false;
    }
  }
}
