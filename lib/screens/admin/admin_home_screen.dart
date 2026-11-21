import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/admin_realtime_provider.dart';
import '../../core/routes/app_router.dart';
import '../../core/routes/url_sync.dart';
import 'components/admin_sidebar.dart';
import 'components/admin_top_bar.dart';
import 'admin_dashboard_screen.dart';
import 'admin_users_screen.dart';
import 'admin_consultations_screen.dart';
import 'admin_cases_screen.dart';
import 'admin_feedback_screen.dart';
import 'admin_analytics_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  final int initialIndex;
  const AdminHomeScreen({super.key, this.initialIndex = 0});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late int _currentIndex;
  bool _isCollapsed = false;

  final List<String> _pageTitles = [
    'Dashboard',
    'User Management',
    'Consultation Management',
    'Case Monitoring',
    'Feedback & Ratings',
    'Analytics & Reports',
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;

    // Listen to browser Back/Forward (popstate)
    setupBrowserPopStateListener((path) {
      if (mounted) {
        final newIndex = AppRoutes.indexForAdminRoute(path);
        if (newIndex != _currentIndex) {
          setState(() {
            _currentIndex = newIndex;
          });
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Sync URL on initial mount
      syncBrowserUrl(AppRoutes.routeForAdminIndex(_currentIndex));

      final authProv = Provider.of<AuthProvider>(context, listen: false);
      final notifProv = Provider.of<NotificationProvider>(context, listen: false);
      final analyticsProv = Provider.of<AnalyticsProvider>(context, listen: false);
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      final profileProv = Provider.of<ProfileProvider>(context, listen: false);
      final realtimeProv = Provider.of<AdminRealtimeProvider>(context, listen: false);

      // Cleanly stop SSE and reset providers when session ends or user logs out
      authProv.onSessionTerminated = () {
        debugPrint('[AdminHomeScreen] onSessionTerminated triggered - stopping SSE and resetting subscriptions');
        realtimeProv.stopListening();
        analyticsProv.clearError();
      };

      // 1. Initial snapshot fetch
      notifProv.fetchUnreadCount();
      notifProv.fetchNotifications();
      analyticsProv.fetchAll();
      adminProv.fetchConsultations();
      adminProv.fetchCases();
      adminProv.fetchFeedback();
      profileProv.fetchAdminUsers();

      // 2. Start Real-time SSE synchronization
      realtimeProv.bindProviders(
        adminProvider: adminProv,
        analyticsProvider: analyticsProv,
        profileProvider: profileProv,
        notificationProvider: notifProv,
      );
      realtimeProv.startListening();
    });
  }

  void _onNavigate(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
    });
    // Synchronize browser address bar with selected page
    syncBrowserUrl(AppRoutes.routeForAdminIndex(index));
  }

  void _toggleSidebar() {
    setState(() {
      _isCollapsed = !_isCollapsed;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // Modern Crisp Slate-50 background
      body: Row(
        children: [
          // Left Collapsible Sidebar Navigation
          AdminSidebar(
            selectedIndex: _currentIndex,
            onItemSelected: _onNavigate,
            isCollapsed: _isCollapsed,
            onToggleCollapse: _toggleSidebar,
          ),

          // Main Area: Top Bar + Content View
          Expanded(
            child: Column(
              children: [
                // Top Header Bar
                AdminTopBar(
                  title: _pageTitles[_currentIndex],
                  onNavigate: _onNavigate,
                ),

                // Main Page Content Stack
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: [
                      AdminDashboardScreen(onNavigate: _onNavigate),
                      const AdminUsersScreen(),
                      const AdminConsultationsScreen(),
                      const AdminCasesScreen(),
                      const AdminFeedbackScreen(),
                      const AdminAnalyticsScreen(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
