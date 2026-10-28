import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';

class PlatformRestrictionScreen extends StatelessWidget {
  final UserRole role;

  const PlatformRestrictionScreen({
    super.key,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    final isAdminOnMobile = !kIsWeb && role == UserRole.admin;
    final isStudent = role == UserRole.student;
    
    final roleTitle = isAdminOnMobile
        ? 'Administrator'
        : (isStudent ? 'Student' : 'Lecturer');

    final roleColor = isAdminOnMobile
        ? AppColors.roleAdmin
        : (isStudent ? AppColors.roleStudent : AppColors.roleLecturer);

    final iconData = isAdminOnMobile
        ? Icons.desktop_windows_rounded
        : Icons.phone_android_rounded;

    final portalTitle = isAdminOnMobile
        ? 'Administrator Web Portal Only'
        : '$roleTitle Mobile Portal';

    final bodyText = isAdminOnMobile
        ? 'The Administrator Portal is designed exclusively for the Web browser interface.\n\nPlease log in via a Web browser to access administration, system metrics, and case reports.'
        : 'The $roleTitle consultation and case management interface is designed exclusively for the Android mobile application.\n\nThe Web portal is reserved for Administrator analytics and system management.';

    final instructionText = isAdminOnMobile
        ? 'Please open the web portal at http://localhost:3000 in your browser to access the Administrator Dashboard.'
        : 'Please launch the Intelligent Consultation app on your Android device to access your $roleTitle dashboard.';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: roleColor.withValues(alpha: 0.3), width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Icon Badge
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: roleColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            iconData,
                            size: 54,
                            color: roleColor,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Title
                        Text(
                          portalTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Message Body
                        Text(
                          'Signed in as $roleTitle (${user?.fullName ?? user?.email ?? ''})',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          bodyText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Info card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline, color: AppColors.primary, size: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  instructionText,
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Sign Out button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.logout, size: 18),
                            label: const Text('Sign Out / Switch Account'),
                            onPressed: () => authProvider.logout(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
