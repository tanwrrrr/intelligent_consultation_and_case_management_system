import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/attendance_waitlist_models.dart';
import '../../models/user_model.dart';
import '../../providers/attendance_waitlist_provider.dart';
import '../../providers/consultation_provider.dart';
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
        Provider.of<ConsultationProvider>(context, listen: false)
            .fetchStudentConsultations(silent: true);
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
            content: Text(ok ? 'Removed from waiting list.' : (provider.errorMessage ?? 'Failed to cancel waiting list')),
            backgroundColor: ok ? AppColors.info : AppColors.error,
          ),
        );
      }
    }
  }

  void _declineOffer(WaitingListModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline Offered Slot?'),
        content: const Text('Are you sure you want to decline this slot offer? It will be offered to the next student in the queue.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Offer')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Decline Offer'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final provider = Provider.of<AttendanceWaitlistProvider>(context, listen: false);
      final ok = await provider.declineOfferedSlot(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Offer declined.' : (provider.errorMessage ?? 'Failed to decline offer')),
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
                    final isExpired = item.status == 'EXPIRED';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isOffered
                              ? AppColors.success
                              : (isWaiting
                                  ? AppColors.warning
                                  : (isExpired ? AppColors.error.withValues(alpha: 0.3) : AppColors.cardBorder)),
                          width: isOffered ? 1.5 : 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Row 1: Queue Position Badge + Status Badge ──────────
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isWaiting
                                        ? AppColors.primary
                                        : (isOffered ? AppColors.success : AppColors.cardBorder),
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
                              ],
                            ),
                            const SizedBox(height: 10),

                            // ── Row 2: Full Consultation Category (Wrapping) ────────
                            if (item.categoryName != null && item.categoryName!.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.categoryName!,
                                  softWrap: true,
                                  style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // ── Row 3: Lecturer / Student Info ──────────────────────
                            if (isStudent && item.lecturerName != null)
                              Row(
                                children: [
                                  const Icon(Icons.psychology, size: 16, color: AppColors.roleLecturer),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      NameFormatter.formatLecturerName(title: item.lecturerTitle ?? '', fullName: item.lecturerName ?? ''),
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.roleLecturer),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            if (!isStudent && item.studentName != null)
                              Row(
                                children: [
                                  const Icon(Icons.person, size: 16, color: AppColors.roleStudent),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${item.studentName} (${item.studentIdNumber ?? ""})',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.roleStudent),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 6),

                            // ── Row 4: Requested Date & Time ────────────────────────
                            Row(
                              children: [
                                const Icon(Icons.event, size: 14, color: AppColors.textSecondary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${item.preferredDate} • ${item.preferredTimeStart.length >= 5 ? item.preferredTimeStart.substring(0, 5) : item.preferredTimeStart} - ${item.preferredTimeEnd.length >= 5 ? item.preferredTimeEnd.substring(0, 5) : item.preferredTimeEnd}',
                                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // ── Row 5: Reason / Notes ───────────────────────────────
                            Text(
                              item.reason,
                              softWrap: true,
                              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
                            ),

                            // ── Footer Actions ──────────────────────────────────────
                            if (isExpired) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.history, size: 14, color: AppColors.textSecondary),
                                    SizedBox(width: 6),
                                    Text(
                                      'This consultation time has passed.',
                                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontStyle: FontStyle.italic),
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (isOffered && isStudent) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.successLight,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.notifications_active, color: AppColors.success, size: 18),
                                        SizedBox(width: 8),
                                        Text('A slot is now available!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.success)),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                                            onPressed: () => _acceptSlot(item),
                                            icon: const Icon(Icons.check, size: 16),
                                            label: const Text('Accept Slot'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () => _declineOffer(item),
                                          child: const Text('Decline'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (isWaiting && isStudent) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: const BorderSide(color: AppColors.error),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  ),
                                  onPressed: () => _cancelWaitlist(item),
                                  child: const Text('Leave Queue', style: TextStyle(fontSize: 12)),
                                ),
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
