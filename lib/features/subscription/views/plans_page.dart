import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:animate_do/animate_do.dart';
import 'package:glassmorphism/glassmorphism.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/dummy_data.dart';
import '../../../core/services/subscription_service.dart';
import '../../auth/controllers/auth_controller.dart';

class PlansPage extends ConsumerStatefulWidget {
  const PlansPage({super.key});

  @override
  ConsumerState<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends ConsumerState<PlansPage> {
  bool _isYearly = false;
  final SubscriptionService _subscriptionService = SubscriptionService();

  void _handleSubscription(Map<String, dynamic> plan) async {
    if (plan['price'] == 0) return; // No action for free plan

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final planId = plan['id'] as String;

    // Check if user is logged in
    final isLoggedIn = ref.read(isLoggedInProvider);
    final isGuest = ref.read(isGuestProvider);

    if (!isLoggedIn || isGuest) {
      // Show login required dialog
      showDialog(
        context: context,
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1E1E2E).withOpacity(0.95)
                  : Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF7C3AED).withOpacity(0.3),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_outline,
                    color: Color(0xFF7C3AED),
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Login Required',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Please sign in to upgrade your subscription.',
                  style: TextStyle(
                    fontSize: 16,
                    color: isDark ? Colors.white70 : Colors.black54,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.go('/login');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text('Sign In'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }

    // Loading Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const CircularProgressIndicator(color: Color(0xFF7C3AED)),
        ),
      ),
    );

    // Call subscription API
    final result = await _subscriptionService.upgradePlan(planId);

    if (!mounted) return;
    Navigator.pop(context); // Close loading

    if (result.success) {
      // Success Dialog
      showDialog(
        context: context,
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1E1E2E).withOpacity(0.95)
                  : Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF7C3AED).withOpacity(0.3),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF7C3AED).withOpacity(0.2),
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF7C3AED),
                    size: 40,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Welcome to ${plan['name']}!',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Your subscription has been successfully activated. Enjoy your new powers!',
                  style: TextStyle(
                    fontSize: 16,
                    color: isDark ? Colors.white70 : Colors.black54,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text('Awesome'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      // Error Snackbar
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? 'Subscription upgrade failed'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = DummyData.plans;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Custom Premium Background for Plans Page
    final backgroundDecoration = BoxDecoration(
      gradient: isDark
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F0F23), // Deep Background
                Color(0xFF13132B),
                Color(0xFF1E1E3F), // Lighter hint
              ],
              stops: [0.0, 0.5, 1.0],
            )
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFF0F4F8), // Soft Blue-Grey
                Color(0xFFE2E8F0),
                Color(0xFFFFFFFF),
              ],
            ),
    );

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Choose Your Power',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black),
      ),
      body: Container(
        decoration: backgroundDecoration,
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 20),
              // Toggle for Monthly/Yearly
              GestureDetector(
                onTap: () => setState(() => _isYearly = !_isYearly),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.08)
                        : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withOpacity(0.1)
                          : Colors.black.withOpacity(0.05),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildToggleOption('Monthly', !_isYearly, isDark),
                      _buildToggleOption('Yearly (-20%)', _isYearly, isDark),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),
              Expanded(
                child: PageView.builder(
                  controller: PageController(
                    viewportFraction: 0.85,
                    initialPage: 1,
                  ),
                  itemCount: plans.length,
                  itemBuilder: (context, index) {
                    final plan = plans[index];
                    final isPro = plan['id'] == 'pro';
                    final isEnterprise = plan['id'] == 'enterprise';

                    return ZoomIn(
                      duration: const Duration(milliseconds: 600),
                      delay: Duration(milliseconds: index * 200),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: _buildPlanCard(
                          context,
                          plan,
                          isPro,
                          isEnterprise,
                          isDark,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToggleOption(String text, bool isSelected, bool isDark) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark
                  ? const Color(
                      0xFF7C3AED,
                    ) // Use primary color for toggle selection
                  : const Color(0xFF7C3AED))
            : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: const Color(0xFF7C3AED).withOpacity(0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : [],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isSelected
              ? Colors
                    .white // Always white when selected for contrast
              : (isDark ? Colors.white54 : Colors.black54),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildPlanCard(
    BuildContext context,
    Map<String, dynamic> plan,
    bool isPro,
    bool isEnterprise,
    bool isDark,
  ) {
    final isPremium = isPro || isEnterprise;

    // Enhanced Colors
    final primaryColor = isEnterprise
        ? const Color(0xFFFFD700) // Gold
        : (isPro
              ? const Color(0xFF8B5CF6)
              : const Color(
                  0xFF94A3B8,
                )); // Lighter Purple for Pro, Slate for Free

    // Refined Gradients
    final gradientColors = isEnterprise
        ? [
            const Color(
              0xFF1E1E2C,
            ).withOpacity(0.95), // Dark background for Gold contrast
            const Color(0xFF2D2D44).withOpacity(0.9),
          ]
        : (isPro
              ? [
                  const Color(0xFF7C3AED).withOpacity(0.9), // Deep rich purple
                  const Color(0xFF6366F1).withOpacity(0.8), // Indigo
                ]
              : [
                  isDark
                      ? const Color(0xFF1E293B).withOpacity(0.8) // Slate 800
                      : Colors.white,
                  isDark
                      ? const Color(0xFF0F172A).withOpacity(0.8) // Slate 900
                      : const Color(0xFFF8FAFC),
                ]);

    // Border Gradient
    final borderGradientColors = isEnterprise
        ? [const Color(0xFFFFD700), const Color(0xFFF59E0B)] // Gold -> Amber
        : (isPro
              ? [
                  const Color(0xFFC084FC),
                  const Color(0xFF818CF8),
                ] // Lavender -> Indigo
              : [
                  isDark ? Colors.white24 : Colors.black12,
                  isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                ]);

    // Text Color Override for Cards
    final cardTextColor = (isPremium || isDark) ? Colors.white : Colors.black87;
    final subTextColor = (isPremium || isDark)
        ? Colors.white70
        : Colors.black54;

    // Adjust price for Yearly
    final double basePrice = (plan['price'] as num).toDouble();
    final double displayPrice = _isYearly ? (basePrice * 12 * 0.8) : basePrice;
    final String priceString = displayPrice == 0
        ? 'Free'
        : '\$${displayPrice.toStringAsFixed(2)}';
    final String period = displayPrice == 0
        ? ''
        : (_isYearly ? '/year' : '/month');

    return Stack(
      children: [
        if (isPremium)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withOpacity(isEnterprise ? 0.3 : 0.5),
                    blurRadius: 30,
                    spreadRadius: -5,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
            ),
          ),
        GlassmorphicContainer(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 32,
          blur: 20,
          alignment: Alignment.center,
          border: 2,
          linearGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: borderGradientColors,
          ),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                // Badge
                if (isPremium)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isEnterprise
                          ? primaryColor.withOpacity(0.2)
                          : Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: primaryColor.withOpacity(0.6)),
                    ),
                    child: Text(
                      isEnterprise ? 'BEST VALUE' : 'MOST POPULAR',
                      style: TextStyle(
                        color: isEnterprise ? primaryColor : Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),

                Text(
                  plan['name'],
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: cardTextColor,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (displayPrice != 0)
                      Text(
                        '\$',
                        style: TextStyle(
                          fontSize: 24,
                          color: subTextColor,
                          height: 1.5,
                        ),
                      ),
                    Text(
                      priceString.replaceAll('\$', ''),
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: cardTextColor,
                      ),
                    ),
                  ],
                ),
                Text(period, style: TextStyle(color: subTextColor)),

                const SizedBox(height: 32),
                Divider(
                  color: (isPremium || isDark)
                      ? Colors.white12
                      : Colors.black12,
                ),
                const SizedBox(height: 32),

                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: List.generate(
                        (plan['features'] as List).length,
                        (i) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: primaryColor,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    plan['features'][i],
                                    style: TextStyle(
                                      color: cardTextColor.withOpacity(0.9),
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () => _handleSubscription(plan),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPremium
                          ? primaryColor
                          : (isDark
                                ? Colors.white.withOpacity(0.1)
                                : Colors.black.withOpacity(0.05)),
                      foregroundColor: (isEnterprise)
                          ? Colors
                                .black // Black text on Gold
                          : (isPro ? Colors.white : cardTextColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: isPremium ? 8 : 0,
                      shadowColor: primaryColor.withOpacity(0.4),
                    ),
                    child: Text(
                      isPremium ? 'Get Started' : 'Current Plan',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
