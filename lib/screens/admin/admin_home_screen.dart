import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/admin_realtime_provider.dart';
import 'components/admin_sidebar.dart';
import 'components/admin_top_bar.dart';
import 'admin_dashboard_screen.dart';
import 'admin_users_screen.dart';
import 'admin_consultations_screen.dart';
import 'admin_cases_screen.dart';
import 'admin_feedback_screen.dart';
import 'admin_analytics_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _currentIndex = 0;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notifProv = Provider.of<NotificationProvider>(context, listen: false);
      final analyticsProv = Provider.of<AnalyticsProvider>(context, listen: false);
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      final profileProv = Provider.of<ProfileProvider>(context, listen: false);
      final realtimeProv = Provider.of<AdminRealtimeProvider>(context, listen: false);

      // 1. Initial snapshot fetch
      notifProv.fetchUnreadCount();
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
    setState(() {
      _currentIndex = index;
    });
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
