import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../models/auth_response_model.dart';
import '../../../core/controllers/dio_controller.dart';
import '../../../core/services/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Auth state class
class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? error;

  const AuthState({this.user, this.isLoading = false, this.error});

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  bool get isLoggedIn => user != null;
  bool get isGuest => user == null;
}

// Provider for auth state
final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

// Provider to check if user is guest
final isGuestProvider = Provider<bool>((ref) {
  return ref.watch(authControllerProvider).isGuest;
});

// Provider to check if user is logged in
final isLoggedInProvider = Provider<bool>((ref) {
  return ref.watch(authControllerProvider).isLoggedIn;
});

class AuthController extends Notifier<AuthState> {
  final DioController _dioController = DioController();
  final LocalStorageService _localStorage = LocalStorageService();
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  static const String _userKey = 'user_data';
  static const String _isGuestKey = 'is_guest';

  // Web Client ID from Firebase Console (OAuth 2.0 Client ID)
  // Get this from: https://console.cloud.google.com/apis/credentials
  // Or Firebase Console > Project Settings > Your apps > Web app
  static const String _webClientId =
      '745415698584-f1a8oq2vjdv6lcabh5gmuto42jklq7od.apps.googleusercontent.com';

  bool _googleSignInInitialized = false;

  @override
  AuthState build() {
    // Initialize auth from stored data
    _initializeAuth();
    return const AuthState();
  }

  Future<void> _initializeGoogleSignIn() async {
    if (_googleSignInInitialized) return;

    await GoogleSignIn.instance.initialize(serverClientId: _webClientId);
    _googleSignInInitialized = true;
  }

  Future<void> _initializeAuth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userData = prefs.getString(_userKey);
      final token = await _dioController.getToken();

      if (userData != null && userData.isNotEmpty && token != null) {
        final user = UserModel.fromJsonString(userData);
        state = state.copyWith(user: user);
      }
    } catch (e) {
      print('AuthController init error: $e');
    }
  }

  /// Login with Google using Firebase + Backend API
  /// Flow: GoogleSignIn → Firebase Auth → Get ID Token → POST /auth/google → Store JWT
  Future<void> loginWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      // Step 1: Initialize GoogleSignIn
      await _initializeGoogleSignIn();

      // Step 2: Google Sign-In
      print('📱 Starting Google Sign-In...');
      final GoogleSignInAccount? googleUser = await GoogleSignIn.instance
          .authenticate();

      if (googleUser == null) {
        // User cancelled
        state = state.copyWith(isLoading: false, error: 'Sign in cancelled');
        return;
      }

      print('✅ Google Sign-In successful: ${googleUser.email}');

      // Step 2: Get authentication details
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Step 3: Sign in to Firebase
      print('🔥 Signing in to Firebase...');
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.idToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _firebaseAuth
          .signInWithCredential(credential);

      // Step 4: Get Firebase ID token
      final String? firebaseIdToken = await userCredential.user?.getIdToken();

      if (firebaseIdToken == null) {
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to get Firebase token',
        );
        return;
      }

      print('✅ Firebase ID token obtained');

      // Step 5: Send to backend
      print('📡 Sending to backend /auth/google...');
      final response = await _dioController.postGoogleAuth(
        idToken: firebaseIdToken,
      );

      // Step 6: Parse response
      final authResponse = AuthResponseModel.fromJson(
        response.data as Map<String, dynamic>,
      );

      if (!authResponse.isValid) {
        state = state.copyWith(
          isLoading: false,
          error: authResponse.error ?? 'Authentication failed',
        );
        return;
      }

      print('✅ Backend auth successful: ${authResponse.user?.email}');

      // Step 7: Store token and user data
      await _dioController.setToken(authResponse.token!);
      await _dioController.setUserId(
        authResponse.user!.id,
      ); // Store userId for sessions API
      await _storeUserData(authResponse.user!);

      // Clear guest data
      await _localStorage.clearAllGuestData();

      // Step 8: Update state
      state = state.copyWith(isLoading: false, user: authResponse.user);

      print('🎉 Login complete!');
    } catch (e) {
      print('❌ Login error: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString().contains('Exception')
            ? 'Login failed. Please try again.'
            : e.toString(),
      );
    }
  }

  /// Continue as guest - allows access without login
  Future<void> continueAsGuest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_isGuestKey, true);
      await prefs.remove(_userKey);
      await _dioController.clearToken();
      await _dioController.clearUserId(); // Clear userId
    } catch (e) {
      print('Error setting guest state: $e');
    }
    state = state.copyWith(clearUser: true, clearError: true);
  }

  /// Logout current user - clears ALL local data
  Future<void> logout() async {
    try {
      // Sign out from Google
      await GoogleSignIn.instance.signOut();
      // Sign out from Firebase
      await _firebaseAuth.signOut();

      // Clear all stored credentials
      await _dioController.clearToken();
      await _dioController.clearUserId();

      // Clear all SharedPreferences data
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
      await prefs.remove(_isGuestKey);

      // Clear cached sessions
      await prefs.remove('cached_sessions');

      // Clear all cached session messages
      final keys = prefs.getKeys();
      for (final key in keys) {
        if (key.startsWith('session_messages_')) {
          await prefs.remove(key);
        }
      }

      // Clear local history
      await _localStorage.clearAllGuestData();

      print('🗑️ All local data cleared on logout');
    } catch (e) {
      print('Logout error: $e');
    }
    state = state.copyWith(clearUser: true, clearError: true);
  }

  /// Store user data to preferences
  Future<void> _storeUserData(UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, user.toJsonString());
      await prefs.setBool(_isGuestKey, false);
    } catch (e) {
      print('Error storing user data: $e');
    }
  }

  /// Get current user from state
  UserModel? get currentUser => state.user;

  /// Check if user is in guest mode
  bool get isGuest => state.isGuest;
}
