import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for persisting guest user data locally
/// Data is cleared when user logs in via Google
class LocalStorageService {
  static final LocalStorageService _instance = LocalStorageService._internal();
  factory LocalStorageService() => _instance;
  LocalStorageService._internal();

  static const String _historyKey = 'guest_history';
  static const String _conversationsKey = 'guest_conversations';

  SharedPreferences? _prefs;

  /// Initialize SharedPreferences
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Ensure prefs are initialized
  Future<SharedPreferences> get _preferences async {
    if (_prefs == null) {
      await init();
    }
    return _prefs!;
  }

  // ==================== HISTORY ====================

  /// Save guest history list
  Future<void> saveGuestHistory(List<Map<String, dynamic>> history) async {
    final prefs = await _preferences;
    final jsonString = jsonEncode(history);
    await prefs.setString(_historyKey, jsonString);
  }

  /// Load guest history list
  Future<List<Map<String, dynamic>>> loadGuestHistory() async {
    final prefs = await _preferences;
    final jsonString = prefs.getString(_historyKey);
    
    if (jsonString == null || jsonString.isEmpty) {
      return [];
    }
    
    try {
      final List<dynamic> decoded = jsonDecode(jsonString);
      return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('Error loading guest history: $e');
      return [];
    }
  }

  // ==================== CONVERSATIONS ====================

  /// Save a guest conversation's messages
  Future<void> saveGuestConversation(
    String conversationId,
    List<Map<String, dynamic>> messages,
  ) async {
    final prefs = await _preferences;
    
    // Get existing conversations map
    final conversationsJson = prefs.getString(_conversationsKey) ?? '{}';
    final Map<String, dynamic> conversations = jsonDecode(conversationsJson);
    
    // Add/update this conversation
    conversations[conversationId] = messages;
    
    // Save back
    await prefs.setString(_conversationsKey, jsonEncode(conversations));
  }

  /// Load a guest conversation's messages
  Future<List<Map<String, dynamic>>> loadGuestConversation(
    String conversationId,
  ) async {
    final prefs = await _preferences;
    final conversationsJson = prefs.getString(_conversationsKey) ?? '{}';
    
    try {
      final Map<String, dynamic> conversations = jsonDecode(conversationsJson);
      
      if (conversations.containsKey(conversationId)) {
        final List<dynamic> messages = conversations[conversationId];
        return messages.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) {
      print('Error loading guest conversation: $e');
    }
    
    return [];
  }

  /// Delete a guest conversation
  Future<void> deleteGuestConversation(String conversationId) async {
    final prefs = await _preferences;
    
    // Remove from conversations
    final conversationsJson = prefs.getString(_conversationsKey) ?? '{}';
    final Map<String, dynamic> conversations = jsonDecode(conversationsJson);
    conversations.remove(conversationId);
    await prefs.setString(_conversationsKey, jsonEncode(conversations));
    
    // Remove from history
    final history = await loadGuestHistory();
    history.removeWhere((item) => item['id'] == conversationId);
    await saveGuestHistory(history);
  }

  // ==================== CLEAR ALL ====================

  /// Clear all guest data (called when user logs in via Google)
  Future<void> clearAllGuestData() async {
    final prefs = await _preferences;
    await prefs.remove(_historyKey);
    await prefs.remove(_conversationsKey);
    print('LocalStorageService: Cleared all guest data');
  }

  /// Check if there's any guest data
  Future<bool> hasGuestData() async {
    final prefs = await _preferences;
    return prefs.containsKey(_historyKey) || prefs.containsKey(_conversationsKey);
  }
}
