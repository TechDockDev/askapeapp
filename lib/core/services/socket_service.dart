import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../constants/app_constants.dart';

/// Connection state enum for tracking socket status
enum ConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

/// Socket error types for categorized error handling
enum SocketErrorType {
  connectionFailed,
  connectionTimeout,
  disconnected,
  serverError,
  networkError,
  authenticationError,
  unknown,
}

/// Custom exception for socket errors
class SocketException implements Exception {
  final SocketErrorType type;
  final String message;
  final dynamic originalError;

  SocketException({
    required this.type,
    required this.message,
    this.originalError,
  });

  @override
  String toString() => 'SocketException[$type]: $message';

  /// User-friendly error message
  String get userMessage {
    switch (type) {
      case SocketErrorType.connectionFailed:
        return 'Unable to connect to server. Please check your internet connection.';
      case SocketErrorType.connectionTimeout:
        return 'Connection timed out. Please try again.';
      case SocketErrorType.disconnected:
        return 'Disconnected from server. Reconnecting...';
      case SocketErrorType.serverError:
        return 'Server error occurred. Please try again later.';
      case SocketErrorType.networkError:
        return 'Network error. Please check your connection.';
      case SocketErrorType.authenticationError:
        return 'Authentication failed. Please login again.';
      case SocketErrorType.unknown:
        return 'An unexpected error occurred. Please try again.';
    }
  }
}

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  IO.Socket? _socket;
  ConnectionState _connectionState = ConnectionState.disconnected;
  String? _currentSessionId;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  static const Duration _reconnectDelay = Duration(seconds: 2);
  static const Duration _connectionTimeout = Duration(seconds: 10);

  // Stream controllers for different events
  final _messageResponseController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _messageChunkController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _messageSavedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _sessionHistoryController = StreamController<List<dynamic>>.broadcast();
  final _allResponsesCompleteController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _errorController = StreamController<SocketException>.broadcast();
  final _modelErrorController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _connectionStateController =
      StreamController<ConnectionState>.broadcast();

  // Typing indicator controllers
  final _typingStartedController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _typingStoppedController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Group chat new message controller (for messages from other participants)
  final _newMessageController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Streaming started controller (for creating placeholders for group messages)
  final _streamingStartedController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Getters for streams
  Stream<Map<String, dynamic>> get messageResponseStream =>
      _messageResponseController.stream;
  Stream<Map<String, dynamic>> get messageChunkStream =>
      _messageChunkController.stream;
  Stream<Map<String, dynamic>> get messageSavedStream =>
      _messageSavedController.stream;
  Stream<List<dynamic>> get sessionHistoryStream =>
      _sessionHistoryController.stream;
  Stream<Map<String, dynamic>> get allResponsesCompleteStream =>
      _allResponsesCompleteController.stream;
  Stream<SocketException> get errorStream => _errorController.stream;
  Stream<Map<String, dynamic>> get modelErrorStream =>
      _modelErrorController.stream;
  Stream<ConnectionState> get connectionStateStream =>
      _connectionStateController.stream;

  // Typing indicator streams
  Stream<Map<String, dynamic>> get typingStartedStream =>
      _typingStartedController.stream;
  Stream<Map<String, dynamic>> get typingStoppedStream =>
      _typingStoppedController.stream;

  // Group chat new message stream (for messages from other participants)
  Stream<Map<String, dynamic>> get newMessageStream =>
      _newMessageController.stream;

  // Streaming started stream (for creating placeholders for group messages)
  Stream<Map<String, dynamic>> get streamingStartedStream =>
      _streamingStartedController.stream;

  // Legacy getter for compatibility
  Stream<bool> get connectionStatusStream => _connectionStateController.stream
      .map((state) => state == ConnectionState.connected);

  bool get isConnected => _connectionState == ConnectionState.connected;
  ConnectionState get connectionState => _connectionState;
  String? get currentSessionId => _currentSessionId;

  void _updateConnectionState(ConnectionState state) {
    _connectionState = state;
    _connectionStateController.add(state);
  }

  /// Connect to the socket server with error handling
  /// For Android emulator: use 10.0.2.2
  /// For physical device: use your computer's IP address
  /// For iOS simulator: use localhost
  Future<void> connect({String? serverUrl}) async {
    if (_socket != null && isConnected) {
      debugLog('Socket already connected');
      return;
    }

    _updateConnectionState(ConnectionState.connecting);
    _reconnectAttempts = 0;

    final url = serverUrl ?? AppConstants.apiBaseUrl;

    try {
      _socket = IO.io(
        url,
        IO.OptionBuilder()
            .setTransports(['websocket'])
            .disableAutoConnect()
            .enableReconnection()
            .setReconnectionDelay(2000)
            .setReconnectionAttempts(5)
            .setTimeout(10000)
            .build(),
      );

      _setupEventListeners();

      // Connect with timeout
      final completer = Completer<void>();
      Timer? timeoutTimer;

      _socket!.onConnect((_) {
        timeoutTimer?.cancel();
        if (!completer.isCompleted) {
          completer.complete();
        }
      });

      _socket!.onConnectError((error) {
        timeoutTimer?.cancel();
        if (!completer.isCompleted) {
          completer.completeError(
            SocketException(
              type: SocketErrorType.connectionFailed,
              message: 'Failed to connect: $error',
              originalError: error,
            ),
          );
        }
      });

      timeoutTimer = Timer(_connectionTimeout, () {
        if (!completer.isCompleted) {
          completer.completeError(
            SocketException(
              type: SocketErrorType.connectionTimeout,
              message:
                  'Connection timeout after ${_connectionTimeout.inSeconds}s',
            ),
          );
        }
      });

      _socket!.connect();
      await completer.future;
    } catch (e) {
      _handleError(e);
      rethrow;
    }
  }

  void _setupEventListeners() {
    _socket!.onConnect((_) {
      debugLog('Socket connected: ${_socket!.id}');
      _updateConnectionState(ConnectionState.connected);
      _reconnectAttempts = 0;
      _startHeartbeat();
    });

    _socket!.onDisconnect((_) {
      debugLog('Socket disconnected');
      _updateConnectionState(ConnectionState.disconnected);
      _stopHeartbeat();
      _scheduleReconnect();
    });

    _socket!.onConnectError((error) {
      debugLog('Socket connection error: $error');
      _handleError(
        SocketException(
          type: SocketErrorType.connectionFailed,
          message: 'Connection error: $error',
          originalError: error,
        ),
      );
    });

    _socket!.onError((error) {
      debugLog('Socket error: $error');
      _handleError(
        SocketException(
          type: SocketErrorType.serverError,
          message: 'Socket error: $error',
          originalError: error,
        ),
      );
    });

    // Listen for events (using snake_case as per API docs)

    // Session events
    _socket!.on('session_joined', (data) {
      debugLog('Received session_joined: $data');
      // Session joined successfully, history will follow
    });

    _socket!.on('session_history', (data) {
      debugLog('Received session_history');
      if (data is List) {
        _safeAddToController(
          _sessionHistoryController,
          List<dynamic>.from(data),
        );
      } else {
        debugLog('Invalid session_history data: $data');
      }
    });

    // Message acknowledgment
    _socket!.on('message_saved', (data) {
      debugLog('Received message_saved: $data');
      _safeAddToController(_messageSavedController, _parseData(data));
    });

    // DEBUG: Log ALL socket events to identify what backend sends for group messages
    _socket!.onAny((event, data) {
      debugLog('🔷 SOCKET EVENT: $event | Data: $data');
    });

    // Try multiple event names for group chat messages
    _socket!.on('user_message', (data) {
      debugLog('Received user_message: $data');
      _safeAddToController(_newMessageController, _parseData(data));
    });

    _socket!.on('group_message', (data) {
      debugLog('Received group_message: $data');
      _safeAddToController(_newMessageController, _parseData(data));
    });

    _socket!.on('chat_message', (data) {
      debugLog('Received chat_message: $data');
      _safeAddToController(_newMessageController, _parseData(data));
    });

    _socket!.on('receive_message', (data) {
      debugLog('Received receive_message: $data');
      _safeAddToController(_newMessageController, _parseData(data));
    });

    // Streaming events
    _socket!.on('streaming_started', (data) {
      debugLog('Streaming started: $data');
      // Forward to controller for creating placeholders for group messages
      _safeAddToController(_streamingStartedController, _parseData(data));
    });

    _socket!.on('model_streaming_start', (data) {
      debugLog('Model streaming start: $data');
      // A specific model has started generating
    });

    _socket!.on('message_chunk', (data) {
      _safeAddToController(_messageChunkController, _parseData(data));
    });

    // Model completion events
    _socket!.on('model_streaming_complete', (data) {
      debugLog('Received model_streaming_complete');
      // This is the final response from a model
      _safeAddToController(_messageResponseController, _parseData(data));
    });

    _socket!.on('all_responses_complete', (data) {
      debugLog('All responses complete');
      _safeAddToController(
        _allResponsesCompleteController,
        _parseData(data ?? {}),
      );
    });

    // Error events
    _socket!.on('error', (data) {
      debugLog('Server error: $data');
      final errorData = _parseData(data);
      _handleError(
        SocketException(
          type: SocketErrorType.serverError,
          message: errorData['message']?.toString() ?? 'Unknown server error',
          originalError: data,
        ),
      );
    });

    _socket!.on('model_error', (data) {
      debugLog('Model error: $data');
      _safeAddToController(_modelErrorController, _parseData(data));
    });

    // Handle reconnection events
    _socket!.on('reconnect', (_) {
      debugLog('Socket reconnected');
      _updateConnectionState(ConnectionState.connected);
      // Rejoin session if we were in one
      if (_currentSessionId != null) {
        joinSession(_currentSessionId!);
      }
    });

    _socket!.on('reconnect_attempt', (attempt) {
      debugLog('Reconnection attempt: $attempt');
      _updateConnectionState(ConnectionState.reconnecting);
    });

    _socket!.on('reconnect_failed', (_) {
      debugLog('Reconnection failed');
      _handleError(
        SocketException(
          type: SocketErrorType.connectionFailed,
          message: 'Failed to reconnect after multiple attempts',
        ),
      );
    });

    // Typing indicator events (group chats)
    _socket!.on('typing_started', (data) {
      debugLog('Typing started: $data');
      _safeAddToController(_typingStartedController, _parseData(data));
    });

    _socket!.on('typing_stopped', (data) {
      debugLog('Typing stopped: $data');
      _safeAddToController(_typingStoppedController, _parseData(data));
    });

    // Group chat new message event (when another user sends a message)
    _socket!.on('new_message', (data) {
      debugLog('New message received: $data');
      _safeAddToController(_newMessageController, _parseData(data));
    });
  }

  /// Safely parse data to Map
  Map<String, dynamic> _parseData(dynamic data) {
    if (data == null) return {};
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'data': data};
  }

  /// Safely add data to a stream controller
  void _safeAddToController<T>(StreamController<T> controller, T data) {
    if (!controller.isClosed) {
      controller.add(data);
    }
  }

  /// Handle errors centrally
  void _handleError(dynamic error) {
    SocketException socketError;

    if (error is SocketException) {
      socketError = error;
    } else if (error is SocketException) {
      socketError = SocketException(
        type: SocketErrorType.networkError,
        message: error.toString(),
        originalError: error,
      );
    } else {
      socketError = SocketException(
        type: SocketErrorType.unknown,
        message: error?.toString() ?? 'Unknown error',
        originalError: error,
      );
    }

    _updateConnectionState(ConnectionState.error);
    if (!_errorController.isClosed) {
      _errorController.add(socketError);
    }
  }

  /// Schedule reconnection with exponential backoff
  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      debugLog('Max reconnection attempts reached');
      _handleError(
        SocketException(
          type: SocketErrorType.connectionFailed,
          message: 'Unable to reconnect after $_maxReconnectAttempts attempts',
        ),
      );
      return;
    }

    _reconnectTimer?.cancel();
    final delay =
        _reconnectDelay * (1 << _reconnectAttempts); // Exponential backoff
    debugLog(
      'Scheduling reconnect in ${delay.inSeconds}s (attempt ${_reconnectAttempts + 1})',
    );

    _reconnectTimer = Timer(delay, () {
      _reconnectAttempts++;
      _updateConnectionState(ConnectionState.reconnecting);
      connect();
    });
  }

  /// Start heartbeat to detect connection issues
  void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_socket != null && isConnected) {
        _socket!.emit('ping');
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Join a session with error handling
  void joinSession(String sessionId, {String? userId}) {
    if (_socket == null || !isConnected) {
      debugLog('Socket not connected, cannot join session');
      _handleError(
        SocketException(
          type: SocketErrorType.disconnected,
          message: 'Not connected to server',
        ),
      );
      return;
    }
    _currentSessionId = sessionId;
    final payload = {
      'sessionId': sessionId,
      if (userId != null) 'userId': userId,
    };
    _socket!.emit('join_session', payload);
    debugLog('Joining session: $sessionId (userId: $userId)');
  }

  /// Send a message with validation and error handling
  void sendMessage({
    required String sessionId,
    required String message,
    required List<String> modelIds,
    String? userId,
  }) {
    // Validate inputs
    if (message.trim().isEmpty) {
      _handleError(
        SocketException(
          type: SocketErrorType.unknown,
          message: 'Message cannot be empty',
        ),
      );
      return;
    }

    if (modelIds.isEmpty) {
      _handleError(
        SocketException(
          type: SocketErrorType.unknown,
          message: 'At least one model must be selected',
        ),
      );
      return;
    }

    if (_socket == null || !isConnected) {
      debugLog('Socket not connected, cannot send message');
      _handleError(
        SocketException(
          type: SocketErrorType.disconnected,
          message: 'Not connected to server',
        ),
      );
      return;
    }

    final payload = {
      'sessionId': sessionId,
      'message': message,
      'modelIds': modelIds,
      if (userId != null) 'userId': userId,
    };

    debugLog('Sending message: $payload');
    _socket!.emit('message', payload);
  }

  /// Emit typing started event for group chats
  void emitTypingStarted(
    String sessionId, {
    String? userId,
    String? userName,
    String? userAvatar,
  }) {
    if (_socket == null || !isConnected) {
      debugLog('Socket not connected, cannot emit typing_started');
      return;
    }
    final payload = {
      'sessionId': sessionId,
      'user': {
        'id': userId ?? '',
        'name': userName ?? 'User',
        'avatar': userAvatar,
      },
    };
    debugLog('Emitting typing_started: $payload');
    _socket!.emit('typing_started', payload);
  }

  /// Emit typing stopped event for group chats
  void emitTypingStopped(String sessionId, {String? userId}) {
    if (_socket == null || !isConnected) {
      debugLog('Socket not connected, cannot emit typing_stopped');
      return;
    }
    final payload = {'sessionId': sessionId, 'userId': userId ?? ''};
    debugLog('Emitting typing_stopped: $payload');
    _socket!.emit('typing_stopped', payload);
  }

  // ==========================================================================
  // LIFECYCLE MANAGEMENT METHODS
  // ==========================================================================

  bool _isPaused = false;

  /// Check if connection is paused
  bool get isPaused => _isPaused;

  /// Leave current session and optionally disconnect
  /// Called when user navigates away from a chat
  void leaveSession({bool disconnect = true}) {
    if (_currentSessionId != null) {
      debugLog('Leaving session: $_currentSessionId');
      // Emit leave event if socket is connected
      if (_socket != null && isConnected) {
        _socket!.emit('leave_session', {'sessionId': _currentSessionId});
      }
      _currentSessionId = null;
    }

    if (disconnect) {
      this.disconnect();
    }
  }

  /// Pause the connection (for app background/screen off)
  /// Keeps the socket instance but disconnects from server
  void pauseConnection() {
    if (_isPaused) return;

    _isPaused = true;
    _stopHeartbeat();
    _reconnectTimer?.cancel();

    if (_socket != null && isConnected) {
      debugLog('Pausing connection (app backgrounded)');
      _socket?.disconnect();
      _updateConnectionState(ConnectionState.disconnected);
    }
  }

  /// Resume the connection (for app foreground)
  /// Reconnects to server and rejoins session if provided
  Future<void> resumeConnection(String? sessionId, {String? userId}) async {
    if (!_isPaused) return;

    _isPaused = false;
    debugLog('Resuming connection (app foregrounded)');

    try {
      await connect();

      // Rejoin session if provided
      if (sessionId != null && isConnected) {
        joinSession(sessionId, userId: userId);
      }
    } catch (e) {
      debugLog('Error resuming connection: $e');
    }
  }

  /// Ensure socket is connected before performing an action
  /// Returns true if connected (or successfully connected)
  Future<bool> ensureConnected() async {
    if (isConnected) return true;
    if (_isPaused) {
      debugLog('Cannot connect while paused');
      return false;
    }

    try {
      await connect();
      return isConnected;
    } catch (e) {
      debugLog('Failed to ensure connection: $e');
      return false;
    }
  }

  /// Connect if needed and join a session
  /// Lazy connection pattern for on-demand socket usage
  Future<void> connectAndJoinSession(String sessionId, {String? userId}) async {
    if (!isConnected && !_isPaused) {
      await connect();
    }

    if (isConnected) {
      joinSession(sessionId, userId: userId);
    }
  }

  // ==========================================================================
  // DISCONNECT AND CLEANUP
  // ==========================================================================

  /// Disconnect and cleanup
  void disconnect() {
    _stopHeartbeat();
    _reconnectTimer?.cancel();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _updateConnectionState(ConnectionState.disconnected);
    _currentSessionId = null;
  }

  /// Full cleanup - close all streams
  void dispose() {
    disconnect();
    _messageResponseController.close();
    _messageChunkController.close();
    _messageSavedController.close();
    _sessionHistoryController.close();
    _allResponsesCompleteController.close();
    _errorController.close();
    _modelErrorController.close();
    _connectionStateController.close();
    _typingStartedController.close();
    _typingStoppedController.close();
    _newMessageController.close();
    _streamingStartedController.close();
  }

  /// Debug logging (can be replaced with proper logging framework)
  void debugLog(String message) {
    // In production, use a proper logging framework
    print('SocketService: $message');
  }
}
