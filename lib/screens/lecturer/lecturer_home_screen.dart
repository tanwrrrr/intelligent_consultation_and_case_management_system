import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/case_provider.dart';
import '../../providers/profile_provider.dart';
import 'lecturer_profile_screen.dart';
import 'lecturer_consultations_screen.dart';
import 'lecturer_slots_screen.dart';
import 'lecturer_cases_screen.dart';
import '../common/conversations_screen.dart';
import '../common/waiting_list_screen.dart';
import '../common/attendance_history_screen.dart';
import '../common/my_reviews_screen.dart';
import '../common/notifications_screen.dart';
import '../../providers/notification_provider.dart';

class LecturerHomeScreen extends StatefulWidget {
  const LecturerHomeScreen({super.key});

  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ConsultationProvider>(context, listen: false).fetchLecturerConsultations();
      Provider.of<ConsultationProvider>(context, listen: false).fetchMySlots();
      Provider.of<CaseProvider>(context, listen: false).fetchCases();
      Provider.of<NotificationProvider>(context, listen: false).fetchUnreadCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final user = authProvider.currentUser;

    // Use the lecturer profile title + name when available, fall back to user model
    final lecturerProfile = profileProvider.lecturerProfile;
    final displayName = NameFormatter.formatShortLecturerName(
      title: lecturerProfile?.title,
      fullName: lecturerProfile?.fullName ?? user?.fullName ?? 'Lecturer',
    );

    final List<Widget> pages = [
      _buildLecturerDashboard(context, displayName),
      const LecturerConsultationsScreen(),
      const LecturerSlotsScreen(),
      const LecturerCasesScreen(),
      const LecturerProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.pending_actions_outlined),
            selectedIcon: Icon(Icons.pending_actions),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available),
            label: 'Availability',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_shared_outlined),
            selectedIcon: Icon(Icons.folder_shared),
            label: 'Cases',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildLecturerDashboard(BuildContext context, String displayName) {
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final caseProvider = Provider.of<CaseProvider>(context);

    final pendingCount = consultationProvider.lecturerConsultations
        .where((c) => c.status == 'PENDING')
        .length;
    final activeCasesCount = caseProvider.cases
        .where((c) => c.status == 'OPEN' || c.status == 'IN_PROGRESS')
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.psychology, color: AppColors.roleLecturer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Welcome, $displayName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Messages & Documents',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ConversationsScreen()),
              );
            },
          ),
          Consumer<NotificationProvider>(
            builder: (context, notifProv, _) {
              return IconButton(
                icon: Badge(
                  isLabelVisible: notifProv.unreadCount > 0,
                  label: Text('${notifProv.unreadCount}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                tooltip: 'Notifications & Alerts',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                  );
                },
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero header card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.roleLecturer, Color(0xFF5B21B6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Academic Consultation & Case Portal',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Manage available slots, review student requests, track multi-session cases, and record follow-ups.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => setState(() => _currentIndex = 2),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.roleLecturer,
                        ),
                        icon: const Icon(Icons.add_alarm),
                        label: const Text('Add Time Slot'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _currentIndex = 3),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        icon: const Icon(Icons.folder_shared),
                        label: const Text('Manage Cases'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Quick Stats Row
            const Text('Consultation Activity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildStatCard('Pending', pendingCount.toString(), Icons.pending_outlined, AppColors.warning),
                const SizedBox(width: 12),
                _buildStatCard('Active Cases', activeCasesCount.toString(), Icons.folder_shared_outlined, AppColors.info),
                const SizedBox(width: 12),
                _buildStatCard('My Slots', consultationProvider.mySlots.length.toString(), Icons.event_available_outlined, AppColors.success),
              ],
            ),
            const SizedBox(height: 24),

            // Quick-access cards
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.warning.withValues(alpha: 0.15),
                  child: const Icon(Icons.pending_actions, color: AppColors.warning),
                ),
                title: const Text('Pending Consultation Requests', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Review, approve, or reject student consultation requests.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 1),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.info.withValues(alpha: 0.15),
                  child: const Icon(Icons.folder_shared, color: AppColors.info),
                ),
                title: const Text('Case Management & Follow-ups', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Track multi-session student cases, progress notes, and action items.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 3),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.success.withValues(alpha: 0.15),
                  child: const Icon(Icons.fact_check, color: AppColors.success),
                ),
                title: const Text('Attendance Records & History', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('View student attendance rates, no-show counts, and session logs.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AttendanceHistoryScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.warning.withValues(alpha: 0.15),
                  child: const Icon(Icons.queue, color: AppColors.warning),
                ),
                title: const Text('Slot Waiting List Demand', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('See queued students waiting for full consultation slots.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WaitingListScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: const Icon(Icons.workspace_premium, color: AppColors.roleLecturer),
                ),
                title: const Text('Maintain Expertise Tags', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Add specializations for relevant student booking recommendations.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 4),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFFEF3C7),
                  child: const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                ),
                title: const Text('My Reviews & Ratings', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('See what students say about your consultation sessions.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyReviewsScreen())),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
