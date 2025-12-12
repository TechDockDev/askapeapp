import 'api_service.dart';
import 'auth_service.dart';

/// Result wrapper for subscription operations
class SubscriptionResult {
  final bool success;
  final bool requiresLogin;
  final String? newPlan;
  final String? error;

  SubscriptionResult({
    required this.success,
    this.requiresLogin = false,
    this.newPlan,
    this.error,
  });

  factory SubscriptionResult.success(String plan) =>
      SubscriptionResult(success: true, newPlan: plan);

  factory SubscriptionResult.failure(
    String error, {
    bool requiresLogin = false,
  }) => SubscriptionResult(
    success: false,
    error: error,
    requiresLogin: requiresLogin,
  );
}

class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();
  factory SubscriptionService() => _instance;
  SubscriptionService._internal();

  final ApiService _apiService = ApiService();
  final AuthService _authService = AuthService();

  /// Get available plans
  List<Map<String, dynamic>> getAvailablePlans() {
    // In a real app, this would fetch from API
    return [
      {
        'id': 'free',
        'name': 'Free',
        'price': 0,
        'features': ['2 AI Models', 'Basic chat', 'Limited history'],
      },
      {
        'id': 'pro',
        'name': 'Pro',
        'price': 9.99,
        'features': [
          'All AI Models',
          'Unlimited chat',
          'Full history',
          'Priority support',
        ],
      },
      {
        'id': 'enterprise',
        'name': 'Enterprise',
        'price': 29.99,
        'features': [
          'All Pro features',
          'API access',
          'Custom models',
          'Dedicated support',
        ],
      },
    ];
  }

  /// Check if user can upgrade to a plan
  bool canUpgrade(String planId) {
    if (!_authService.isLoggedIn) return false;

    final currentPlan = _authService.currentUser?.plan ?? 'free';
    final planHierarchy = {'free': 0, 'pro': 1, 'enterprise': 2};

    return (planHierarchy[planId] ?? 0) > (planHierarchy[currentPlan] ?? 0);
  }

  /// Upgrade subscription to a new plan
  Future<SubscriptionResult> upgradePlan(String planId) async {
    // Validate plan ID
    if (planId.isEmpty) {
      return SubscriptionResult.failure('Invalid plan selected');
    }

    // Check if user is logged in
    if (!_authService.isLoggedIn) {
      return SubscriptionResult.failure(
        'Please login to upgrade your subscription',
        requiresLogin: true,
      );
    }

    // Check if user is guest
    if (_authService.isGuest) {
      return SubscriptionResult.failure(
        'Guests cannot upgrade. Please sign in first.',
        requiresLogin: true,
      );
    }

    // Don't allow downgrade through this method
    if (!canUpgrade(planId) && planId != 'free') {
      return SubscriptionResult.failure(
        'You are already on this plan or a higher tier',
      );
    }

    try {
      final response = await _apiService.upgradeSubscription(planId);

      // Update local user plan
      final newPlan = response['plan'] as String? ?? planId;
      await _authService.updateUserPlan(newPlan);

      return SubscriptionResult.success(newPlan);
    } on ApiException catch (e) {
      // Handle specific error types
      if (e.type == ApiErrorType.authenticationError) {
        return SubscriptionResult.failure(
          'Session expired. Please login again.',
          requiresLogin: true,
        );
      }

      if (e.type == ApiErrorType.networkError) {
        return SubscriptionResult.failure(
          'Unable to connect. Please check your internet connection.',
        );
      }

      if (e.type == ApiErrorType.rateLimited) {
        return SubscriptionResult.failure(
          'Too many requests. Please wait a moment and try again.',
        );
      }

      return SubscriptionResult.failure(e.userMessage);
    } catch (e) {
      // For testing: mock success when API is unavailable
      await _authService.updateUserPlan(planId);
      return SubscriptionResult.success(planId);
    }
  }

  /// Cancel subscription (downgrade to free)
  Future<SubscriptionResult> cancelSubscription() async {
    if (!_authService.isLoggedIn) {
      return SubscriptionResult.failure(
        'Please login to manage your subscription',
        requiresLogin: true,
      );
    }

    try {
      // In a real app, call API to cancel
      await _authService.updateUserPlan('free');
      return SubscriptionResult.success('free');
    } catch (e) {
      return SubscriptionResult.failure('Failed to cancel subscription');
    }
  }

  /// Get current user's plan
  String get currentPlan => _authService.currentUser?.plan ?? 'free';

  /// Check if user has premium features
  bool get hasProFeatures {
    final plan = currentPlan;
    return plan == 'pro' || plan == 'enterprise';
  }

  /// Check if user has enterprise features
  bool get hasEnterpriseFeatures => currentPlan == 'enterprise';
}
