import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/admin/admin_home_screen.dart';
import '../../screens/student/student_home_screen.dart';
import '../../screens/lecturer/lecturer_home_screen.dart';
import '../../screens/common/platform_restriction_screen.dart';
import 'url_sync.dart';

class AppRoutes {
  static const String root = '/';
  static const String login = '/login';
  static const String adminDashboard = '/admin/dashboard';
  static const String adminUsers = '/admin/users';
  static const String adminConsultations = '/admin/consultations';
  static const String adminCases = '/admin/cases';
  static const String adminFeedback = '/admin/feedback';
  static const String adminAnalytics = '/admin/analytics';
  static const String platformRestriction = '/platform-restriction';

  static const List<String> adminTabRoutes = [
    adminDashboard,
    adminUsers,
    adminConsultations,
    adminCases,
    adminFeedback,
    adminAnalytics,
  ];

  static int indexForAdminRoute(String path) {
    switch (path) {
      case adminUsers:
        return 1;
      case adminConsultations:
        return 2;
      case adminCases:
        return 3;
      case adminFeedback:
        return 4;
      case adminAnalytics:
        return 5;
      case adminDashboard:
      default:
        return 0;
    }
  }

  static String routeForAdminIndex(int index) {
    if (index >= 0 && index < adminTabRoutes.length) {
      return adminTabRoutes[index];
    }
    return adminDashboard;
  }
}

class AppRouter {
  static GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final rawName = settings.name ?? AppRoutes.root;
    // Strip query parameters or trailing slashes for route matching
    final uri = Uri.parse(rawName);
    final path = uri.path.isEmpty ? AppRoutes.root : (uri.path == '/' ? '/' : uri.path.replaceAll(RegExp(r'/+$'), ''));

    debugPrint('[AppRouter] Generating route for path: "$path" (raw: "$rawName")');

    return MaterialPageRoute(
      settings: RouteSettings(name: path),
      builder: (context) {
        final authProvider = Provider.of<AuthProvider>(context);
        final isAuthenticated = authProvider.isAuthenticated;
        final role = authProvider.currentRole;

        // 1. Loading state during auth initialization
        if (authProvider.status == AuthStatus.initial) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (authProvider.status == AuthStatus.initial) {
              authProvider.initializeAuth();
            }
          });
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (authProvider.status == AuthStatus.loading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 2. Unauthenticated User Logic
        if (!isAuthenticated) {
          if (path.startsWith('/admin')) {
            // Protected route accessed without session -> Redirect to /login
            WidgetsBinding.instance.addPostFrameCallback((_) {
              syncBrowserUrl(AppRoutes.login);
            });
            return const LoginScreen();
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            syncBrowserUrl(AppRoutes.login);
          });
          return const LoginScreen();
        }

        // 3. Authenticated Admin on Web
        if (kIsWeb) {
          if (role != UserRole.admin) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              syncBrowserUrl(AppRoutes.platformRestriction);
            });
            return PlatformRestrictionScreen(role: role);
          }

          // If Admin visits /login or root /, redirect to /admin/dashboard
          if (path == AppRoutes.login || path == AppRoutes.root) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              syncBrowserUrl(AppRoutes.adminDashboard);
            });
            return const AdminHomeScreen(initialIndex: 0);
          }

          // Matched Admin sub-routes
          if (path.startsWith('/admin')) {
            final tabIndex = AppRoutes.indexForAdminRoute(path);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              syncBrowserUrl(AppRoutes.routeForAdminIndex(tabIndex));
            });
            return AdminHomeScreen(initialIndex: tabIndex);
          }

          // Fallback to Dashboard
          WidgetsBinding.instance.addPostFrameCallback((_) {
            syncBrowserUrl(AppRoutes.adminDashboard);
          });
          return const AdminHomeScreen(initialIndex: 0);
        }

        // 4. Mobile (Android/iOS) Platform Handling
        switch (role) {
          case UserRole.student:
            return const StudentHomeScreen();
          case UserRole.lecturer:
            return const LecturerHomeScreen();
          case UserRole.admin:
            return const PlatformRestrictionScreen(role: UserRole.admin);
          default:
            return const LoginScreen();
        }
      },
    );
  }

  /// Programmatic navigation to login
  static void navigateToLogin(BuildContext context) {
    syncBrowserUrl(AppRoutes.login);
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  /// Programmatic navigation to admin dashboard
  static void navigateToAdminDashboard(BuildContext context) {
    syncBrowserUrl(AppRoutes.adminDashboard);
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.adminDashboard,
      (route) => false,
    );
  }
}
