import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/user_model.dart';
import '../../providers/attendance_waitlist_provider.dart';
import '../../providers/auth_provider.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() => _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<AttendanceWaitlistProvider>(context, listen: false).fetchAttendanceHistory();
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'ATTENDED': return AppColors.success;
      case 'STUDENT_NO_SHOW': return AppColors.error;
      case 'LECTURER_NO_SHOW': return AppColors.error;
      case 'CANCELLED': return AppColors.textSecondary;
      default: return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isStudent = authProvider.currentUser?.role == UserRole.student;
    final provider = Provider.of<AttendanceWaitlistProvider>(context);
    final history = provider.attendanceHistory;
    final stats = provider.attendanceStats;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Records'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => provider.fetchAttendanceHistory(),
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Attendance Scorecard
                  if (stats != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.successLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.fact_check, color: AppColors.success),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Attendance Scorecard', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                      Text('Presence & compliance record', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${stats.attendanceRate.toStringAsFixed(1)}%',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.success),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(height: 1),
                            const SizedBox(height: 14),

                            Row(
                              children: [
                                _buildMetric('Total Sessions', stats.totalRecorded.toString(), Icons.event_note, AppColors.primary),
                                const SizedBox(width: 12),
                                _buildMetric('Attended', stats.attendedCount.toString(), Icons.check_circle_outline, AppColors.success),
                                const SizedBox(width: 12),
                                _buildMetric('No-Show', stats.noShowCount.toString(), Icons.person_off_outlined, AppColors.error),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // History Title
                  Row(
                    children: [
                      const Text('Session Logs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const Spacer(),
                      Text(
                        '${history.length} Record${history.length != 1 ? 's' : ''}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (history.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            Icon(Icons.fact_check_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text('No attendance records logged yet.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 4),
                            const Text('Records will appear here once consultations take place.', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                    )
                  else
                    ...history.map((item) {
                      final statusColor = _getStatusColor(item.status);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.consultationTitle ?? 'Consultation Session',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.status.replaceAll('_', ' '),
                                      style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),

                              if (isStudent && item.lecturerName != null)
                                Text('Lecturer: ${NameFormatter.formatLecturerName(title: item.lecturerTitle ?? "", fullName: item.lecturerName!)}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.roleLecturer, fontWeight: FontWeight.w600)),
                              if (!isStudent && item.studentName != null)
                                Text('Student: ${item.studentName} (${item.studentIdNumber ?? ""})',
                                    style: const TextStyle(fontSize: 12, color: AppColors.roleStudent, fontWeight: FontWeight.w600)),

                              if (item.consultationDate != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${item.consultationDate} • ${(item.startTime != null && item.startTime!.length >= 5) ? item.startTime!.substring(0, 5) : (item.startTime ?? "")} - ${(item.endTime != null && item.endTime!.length >= 5) ? item.endTime!.substring(0, 5) : (item.endTime ?? "")}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],

                              if (item.remarks != null && item.remarks!.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.cardBorder),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.notes, size: 14, color: AppColors.textSecondary),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          item.remarks!,
                                          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, height: 1.4),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _buildMetric(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
            Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
