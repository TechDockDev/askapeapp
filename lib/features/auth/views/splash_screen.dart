import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/controllers/dio_controller.dart';
import '../../../core/theme/app_theme.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    // Small delay for splash screen effect
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    // Check if token exists
    final dioController = DioController();
    await dioController.init();
    final token = await dioController.getToken();

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      // Token exists - go to search/home
      print('✅ Token found, navigating to search');
      context.go('/search');
    } else {
      // No token - go to login
      print('🔐 No token, navigating to login');
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark ? AppTheme.darkGradient : AppTheme.lightGradient,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // App Icon
              Icon(
                Icons.auto_awesome,
                size: 80,
                color: isDark ? Colors.white : Colors.black87,
              ),
              const SizedBox(height: 24),
              // App Name
              Text(
                'Ask-Ape',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your intelligent search companion',
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
              const SizedBox(height: 48),
              // Loading indicator
              CircularProgressIndicator(
                color: AppTheme.primaryColor,
                strokeWidth: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
