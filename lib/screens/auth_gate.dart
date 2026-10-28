import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';
import 'student/student_home_screen.dart';
import 'lecturer/lecturer_home_screen.dart';
import 'admin/admin_home_screen.dart';
import 'common/platform_restriction_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.status == AuthStatus.initial) {
        authProvider.initializeAuth();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    if (authProvider.status == AuthStatus.initial || (authProvider.status == AuthStatus.loading && !authProvider.isAuthenticated)) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!authProvider.isAuthenticated) {
      return const LoginScreen();
    }

    final role = authProvider.currentRole;

    // Platform + Role combined routing rules:
    // 1. Flutter Web:
    //    - ADMIN -> Admin Dashboard
    //    - STUDENT -> Platform message (redirects to Android app)
    //    - LECTURER -> Platform message (redirects to Android app)
    // 2. Android Mobile (or Desktop test mode):
    //    - STUDENT -> Student Dashboard
    //    - LECTURER -> Lecturer Dashboard
    //    - ADMIN -> Admin Dashboard
    if (kIsWeb) {
      switch (role) {
        case UserRole.admin:
          return const AdminHomeScreen();
        case UserRole.student:
          return const PlatformRestrictionScreen(role: UserRole.student);
        case UserRole.lecturer:
          return const PlatformRestrictionScreen(role: UserRole.lecturer);
        case UserRole.unknown:
          return const LoginScreen();
      }
    } else {
      switch (role) {
        case UserRole.student:
          return const StudentHomeScreen();
        case UserRole.lecturer:
          return const LecturerHomeScreen();
        case UserRole.admin:
          return const PlatformRestrictionScreen(role: UserRole.admin);
        case UserRole.unknown:
          return const LoginScreen();
      }
    }
  }
}
