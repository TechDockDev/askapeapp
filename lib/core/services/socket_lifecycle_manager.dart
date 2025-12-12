import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'socket_service.dart';

/// Enterprise-level socket lifecycle manager
/// Handles app lifecycle events (pause/resume) and coordinates socket state
class SocketLifecycleManager with WidgetsBindingObserver {
  static final SocketLifecycleManager _instance = SocketLifecycleManager._internal();
  factory SocketLifecycleManager() => _instance;
  SocketLifecycleManager._internal();

  SocketService? _socketService;
  bool _isInitialized = false;
  bool _isPaused = false;
  bool _isGroupChatActive = false;
  String? _activeSessionId;

  /// Initialize the lifecycle manager
  void initialize(SocketService socketService) {
    if (_isInitialized) return;
    
    _socketService = socketService;
    WidgetsBinding.instance.addObserver(this);
    _isInitialized = true;
    debugPrint('📱 SocketLifecycleManager: Initialized');
  }

  /// Dispose the lifecycle manager
  void disposeManager() {
    if (!_isInitialized) return;
    
    WidgetsBinding.instance.removeObserver(this);
    _isInitialized = false;
    debugPrint('📱 SocketLifecycleManager: Disposed');
  }

  /// Mark current session as group chat (keeps connection persistent)
  void setGroupChatActive(bool isGroup, {String? sessionId}) {
    _isGroupChatActive = isGroup;
    _activeSessionId = sessionId;
    debugPrint('📱 SocketLifecycleManager: Group chat active=$isGroup, session=$sessionId');
  }

  /// Called when user enters a chat session
  void onEnterSession(String sessionId, {bool isGroup = false}) {
    _activeSessionId = sessionId;
    _isGroupChatActive = isGroup;
    debugPrint('📱 SocketLifecycleManager: Entered session $sessionId (group=$isGroup)');
  }

  /// Called when user leaves a chat session
  void onLeaveSession() {
    final previousSession = _activeSessionId;
    _activeSessionId = null;
    _isGroupChatActive = false;
    
    // Disconnect socket when leaving session
    if (_socketService?.isConnected == true) {
      _socketService?.leaveSession();
      debugPrint('📱 SocketLifecycleManager: Left session $previousSession, socket disconnected');
    }
  }

  /// Check if socket should stay connected
  bool get shouldMaintainConnection {
    return _isGroupChatActive && _activeSessionId != null;
  }

  /// Get current active session
  String? get activeSessionId => _activeSessionId;
  
  /// Check if in group chat
  bool get isGroupChatActive => _isGroupChatActive;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint('📱 SocketLifecycleManager: App state changed to $state');
    
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _handleAppPaused();
        break;
      case AppLifecycleState.resumed:
        _handleAppResumed();
        break;
      case AppLifecycleState.detached:
        _handleAppDetached();
        break;
    }
  }

  void _handleAppPaused() {
    if (_isPaused) return;
    _isPaused = true;
    
    // Disconnect socket when app goes to background
    if (_socketService?.isConnected == true) {
      _socketService?.pauseConnection();
      debugPrint('📱 SocketLifecycleManager: App paused, socket paused');
    }
  }

  void _handleAppResumed() {
    if (!_isPaused) return;
    _isPaused = false;
    
    // Only reconnect if we have an active group chat session
    if (_isGroupChatActive && _activeSessionId != null) {
      _socketService?.resumeConnection(_activeSessionId!);
      debugPrint('📱 SocketLifecycleManager: App resumed, reconnecting to group $_activeSessionId');
    } else {
      debugPrint('📱 SocketLifecycleManager: App resumed, no active session to reconnect');
    }
  }

  void _handleAppDetached() {
    // App is being terminated - cleanup
    _socketService?.disconnect();
    debugPrint('📱 SocketLifecycleManager: App detached, socket disconnected');
  }
}
