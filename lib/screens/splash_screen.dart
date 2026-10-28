import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/api_constants.dart';
import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isCheckingBackend = true;
  String? _backendStatus;
  bool _isBackendConnected = false;

  @override
  void initState() {
    super.initState();
    _checkBackendAndInitAuth();
  }

  Future<void> _checkBackendAndInitAuth() async {
    setState(() {
      _isCheckingBackend = true;
      _backendStatus = 'Connecting to backend API...';
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final apiClient = authProvider.apiClient;

    try {
      final response = await apiClient.get(ApiConstants.health);
      setState(() {
        _isBackendConnected = true;
        _backendStatus = 'Backend connected (${response['status']})';
      });
    } catch (e) {
      setState(() {
        _isBackendConnected = false;
        _backendStatus = 'Backend not reached: ${e.toString()}';
      });
    }

    await authProvider.initializeAuth();
    if (mounted) {
      setState(() {
        _isCheckingBackend = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // System Icon & Branding
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 2),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        size: 64,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Intelligent Consultation &\nCase Management System',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Stage 1: Multi-role Academic Consultation Platform',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Backend Status Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isBackendConnected ? AppColors.success : AppColors.warning,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isBackendConnected ? Icons.check_circle : Icons.info_outline,
                            color: _isBackendConnected ? AppColors.success : AppColors.warning,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'API Service: ${ApiConstants.baseUrl}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _backendStatus ?? 'Initializing...',
                                  style: TextStyle(
                                    color: _isBackendConnected ? AppColors.success : AppColors.warning,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_isCheckingBackend)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Current Authentication State Summary
                    if (authProvider.isAuthenticated) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Signed in as: ${authProvider.currentUser?.fullName}',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Role: ${authProvider.currentRole.displayName}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => authProvider.logout(),
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                              child: const Text('Sign Out'),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: _isCheckingBackend
                            ? null
                            : () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (_) => const _LoginBridge()),
                                );
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Go to Login', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                    ],

                    const SizedBox(height: 24),
                    TextButton.icon(
                      onPressed: _checkBackendAndInitAuth,
                      icon: const Icon(Icons.refresh, color: Colors.white70, size: 18),
                      label: const Text('Re-test Connection', style: TextStyle(color: Colors.white70)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin wrapper that just renders the login screen.
/// Used by SplashScreen's "Go to Login" button so we don't break
/// the AuthGate routing when AuthGate is the real home.
class _LoginBridge extends StatelessWidget {
  const _LoginBridge();

  @override
  Widget build(BuildContext context) => const LoginScreen();
}
