import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/case_provider.dart';
import 'student_profile_screen.dart';
import 'recommendations_screen.dart';
import 'student_consultations_screen.dart';
import 'student_cases_screen.dart';
import '../common/conversations_screen.dart';
import '../common/waiting_list_screen.dart';
import '../common/attendance_history_screen.dart';
import '../common/my_reviews_screen.dart';
import '../common/notifications_screen.dart';
import '../../providers/notification_provider.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<CaseProvider>(context, listen: false).fetchCases();
      Provider.of<ConsultationProvider>(context, listen: false).fetchStudentConsultations();
      Provider.of<NotificationProvider>(context, listen: false).fetchUnreadCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    final List<Widget> pages = [
      _buildDashboardHome(context, user?.fullName ?? 'Student'),
      const RecommendationsScreen(),
      const StudentConsultationsScreen(),
      const StudentCasesScreen(),
      const StudentProfileScreen(),
    ];

    return Scaffold(
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Match',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Bookings',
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

  Widget _buildDashboardHome(BuildContext context, String userName) {
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final caseProvider = Provider.of<CaseProvider>(context);

    final upcoming = consultationProvider.studentConsultations
        .where((c) => c.status == 'APPROVED' || c.status == 'PENDING')
        .length;
    final activeCases = caseProvider.cases
        .where((c) => c.status == 'OPEN' || c.status == 'IN_PROGRESS')
        .length;
    final completed = consultationProvider.studentConsultations
        .where((c) => c.status == 'COMPLETED')
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.school, color: AppColors.roleStudent),
            const SizedBox(width: 8),
            Text('Hello, $userName'),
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
            // Hero card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.roleStudent, Color(0xFF0369A1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Need Academic Guidance?',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Get matched with expert lecturers based on your consultation topic and schedule availability.',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => setState(() => _currentIndex = 1),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.roleStudent,
                        ),
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Smart Lecturer Match'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _currentIndex = 3),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                        ),
                        icon: const Icon(Icons.folder_shared),
                        label: const Text('My Cases'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Quick Stats
            const Text('Your Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildStatCard('Upcoming', upcoming.toString(), Icons.event_available_outlined, AppColors.success),
                const SizedBox(width: 12),
                _buildStatCard('Active Cases', activeCases.toString(), Icons.folder_shared_outlined, AppColors.roleLecturer),
                const SizedBox(width: 12),
                _buildStatCard('Completed', completed.toString(), Icons.check_circle_outline, AppColors.info),
              ],
            ),
            const SizedBox(height: 24),

            // Quick-access cards
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: const Icon(Icons.auto_awesome, color: AppColors.primary),
                ),
                title: const Text('Smart Lecturer Match', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Weighted scoring: Expertise (50%) + Availability (30%) + Rating (20%).'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 1),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.15),
                  child: const Icon(Icons.folder_shared, color: AppColors.roleLecturer),
                ),
                title: const Text('My Academic Cases & Progress', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Review continuous follow-up notes and action items set by your lecturer.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 3),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.warning.withValues(alpha: 0.15),
                  child: const Icon(Icons.queue, color: AppColors.warning),
                ),
                title: const Text('My Waiting List & Queue', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Check queue position and claim opened consultation slots.'),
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
                  backgroundColor: AppColors.success.withValues(alpha: 0.15),
                  child: const Icon(Icons.fact_check, color: AppColors.success),
                ),
                title: const Text('My Attendance History', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('View attended consultations and compliance record.'),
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
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Icon(Icons.edit_note, color: AppColors.primary),
                ),
                title: const Text('Keep Your Profile Updated', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Ensure your degree and interests are up to date for better recommendations.'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => setState(() => _currentIndex = 4),
              ),
            ),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFFEF3C7),
                  child: const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                ),
                title: const Text('My Reviews & Ratings', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('View ratings you have submitted for completed sessions.'),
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
              Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
