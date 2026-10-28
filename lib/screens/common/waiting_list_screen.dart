import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/attendance_waitlist_models.dart';
import '../../models/user_model.dart';
import '../../providers/attendance_waitlist_provider.dart';
import '../../providers/auth_provider.dart';

class WaitingListScreen extends StatefulWidget {
  const WaitingListScreen({super.key});

  @override
  State<WaitingListScreen> createState() => _WaitingListScreenState();
}

class _WaitingListScreenState extends State<WaitingListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<AttendanceWaitlistProvider>(context, listen: false).fetchWaitingList();
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'OFFERED': return AppColors.success;
      case 'WAITING': return AppColors.warning;
      case 'ACCEPTED': return AppColors.primary;
      case 'REMOVED': return AppColors.textSecondary;
      case 'EXPIRED': return AppColors.error;
      default: return AppColors.textMuted;
    }
  }

  void _acceptSlot(WaitingListModel item) async {
    final provider = Provider.of<AttendanceWaitlistProvider>(context, listen: false);
    final consultId = await provider.acceptOfferedSlot(item.id);

    if (mounted) {
      if (consultId != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Slot confirmed! Your consultation has been booked successfully.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage ?? 'Failed to accept slot'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _cancelWaitlist(WaitingListModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Waiting List?'),
        content: const Text('Are you sure you want to cancel your waiting list position?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Position')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave Queue'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final provider = Provider.of<AttendanceWaitlistProvider>(context, listen: false);
      final ok = await provider.cancelWaitingList(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Removed from waiting list.' : 'Failed to cancel waiting list'),
            backgroundColor: ok ? AppColors.info : AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isStudent = authProvider.currentUser?.role == UserRole.student;
    final provider = Provider.of<AttendanceWaitlistProvider>(context);
    final items = provider.waitingList;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Waiting List & Queue'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => provider.fetchWaitingList(),
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.queue_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
                      const SizedBox(height: 16),
                      const Text('No waiting list entries.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          isStudent
                              ? 'When a lecturer slot is fully booked, you can join the queue to be notified when a slot opens up.'
                              : 'No students currently on the waiting list for your consultation slots.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (ctx, idx) {
                    final item = items[idx];
                    final statusColor = _getStatusColor(item.status);
                    final isOffered = item.status == 'OFFERED';
                    final isWaiting = item.status == 'WAITING';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isOffered ? AppColors.success : (isWaiting ? AppColors.warning : AppColors.cardBorder),
                          width: isOffered ? 1.5 : 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Row: Queue Position + Status Badge
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isWaiting || isOffered) ? AppColors.primary : AppColors.cardBorder,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Queue Position #${item.queuePosition}',
                                    style: TextStyle(
                                      color: (isWaiting || isOffered) ? Colors.white : AppColors.textSecondary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.status,
                                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                                  ),
                                ),
                                const Spacer(),
                                if (item.categoryName != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.categoryName!,
                                      style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Lecturer / Student Info
                            if (isStudent && item.lecturerName != null)
                              Row(
                                children: [
                                  const Icon(Icons.psychology, size: 16, color: AppColors.roleLecturer),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${item.lecturerTitle ?? ""} ${item.lecturerName}',
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.roleLecturer),
                                  ),
                                ],
                              ),
                            if (!isStudent && item.studentName != null)
                              Row(
                                children: [
                                  const Icon(Icons.person, size: 16, color: AppColors.roleStudent),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${item.studentName} (${item.studentIdNumber ?? ""})',
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.roleStudent),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 6),

                            // Requested Date & Time
                            Row(
                              children: [
                                const Icon(Icons.event, size: 14, color: AppColors.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  '${item.preferredDate} • ${item.preferredTimeStart.substring(0, 5)} - ${item.preferredTimeEnd.substring(0, 5)}',
                                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Reason
                            Text(
                              item.reason,
                              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
                            ),

                            // Offered Alert Box (if slot is offered)
                            if (isOffered && isStudent) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.successLight,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.notifications_active, color: AppColors.success, size: 20),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Slot Available!', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.success, fontSize: 13)),
                                          Text('A slot has opened up for your requested date. Tap below to confirm your booking.',
                                              style: TextStyle(fontSize: 11, color: Color(0xFF065F46))),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Action Buttons
                            if (isStudent && (isWaiting || isOffered)) ...[
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  if (isOffered)
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () => _acceptSlot(item),
                                        icon: const Icon(Icons.check_circle, size: 16),
                                        label: const Text('Accept & Book Slot'),
                                      ),
                                    ),
                                  if (isOffered) const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
                                    onPressed: () => _cancelWaitlist(item),
                                    icon: const Icon(Icons.close, size: 16),
                                    label: const Text('Leave Queue'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
