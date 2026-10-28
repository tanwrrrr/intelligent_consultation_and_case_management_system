import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/feedback_provider.dart';
import 'submit_feedback_dialog.dart';

class StudentConsultationsScreen extends StatefulWidget {
  const StudentConsultationsScreen({super.key});

  @override
  State<StudentConsultationsScreen> createState() => _StudentConsultationsScreenState();
}

class _StudentConsultationsScreenState extends State<StudentConsultationsScreen> {
  String _selectedFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConsultations();
    });
  }

  void _loadConsultations() {
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    consultationProvider.fetchStudentConsultations(status: _selectedFilter);
  }

  void _showCancelDialog(ConsultationModel consultation) {
    final reasonController = TextEditingController();
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('Cancel Consultation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to cancel "${consultation.title}" with ${consultation.lecturerName}?',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason for cancellation',
                  hintText: 'e.g. Schedule conflict, resolved the issue earlier...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Keep Booking'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () async {
                final reason = reasonController.text.trim();
                if (reason.isEmpty) return;
                Navigator.pop(dialogCtx);
                final success = await consultationProvider.cancelConsultation(
                  consultation.id,
                  cancellationReason: reason,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(success ? 'Consultation cancelled' : 'Failed to cancel'),
                      backgroundColor: success ? AppColors.success : AppColors.error,
                    ),
                  );
                }
              },
              child: const Text('Confirm Cancel'),
            ),
          ],
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'APPROVED':
        return AppColors.success;
      case 'PENDING':
        return AppColors.warning;
      case 'COMPLETED':
        return AppColors.info;
      case 'REJECTED':
      case 'CANCELLED':
      case 'NO_SHOW':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final list = consultationProvider.studentConsultations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Consultation Bookings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadConsultations,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['ALL', 'PENDING', 'APPROVED', 'COMPLETED', 'REJECTED', 'CANCELLED'].map((status) {
                  final isSelected = _selectedFilter == status;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status == 'ALL' ? 'All Bookings' : status),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedFilter = status);
                          _loadConsultations();
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // Consultations List
          Expanded(
            child: consultationProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.event_busy, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text(
                              'No consultations found under "$_selectedFilter".',
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        itemBuilder: (context, idx) {
                          final c = list[idx];
                          final statusColor = _getStatusColor(c.status);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Top row: Title and Status Badge
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          c.title,
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          c.status,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),

                                  // Lecturer & Category
                                  Row(
                                    children: [
                                      const Icon(Icons.person, size: 14, color: AppColors.roleLecturer),
                                      const SizedBox(width: 4),
                                      Text(
                                        c.lecturerName ?? 'Lecturer',
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.roleLecturer),
                                      ),
                                      if (c.categoryName != null) ...[
                                        const SizedBox(width: 8),
                                        Text('•', style: TextStyle(color: Colors.grey.shade400)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            c.categoryName!,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Description
                                  Text(
                                    c.description,
                                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                  ),
                                  const SizedBox(height: 12),
                                  const Divider(height: 1),
                                  const SizedBox(height: 10),

                                  // Schedule & Venue details
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 6),
                                      Text(
                                        c.consultationDate,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(width: 14),
                                      const Icon(Icons.access_time, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 6),
                                      Text(
                                        c.formattedTimeRange,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          c.mode,
                                          style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),

                                  if (c.meetingLinkOrVenue != null && c.meetingLinkOrVenue!.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(c.mode == 'ONLINE' ? Icons.videocam : Icons.room, size: 14, color: AppColors.textMuted),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            c.meetingLinkOrVenue!,
                                            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  // Rejection / Cancellation Reason Banner
                                  if (c.rejectionReason != null && c.rejectionReason!.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.errorLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Rejection Reason: ${c.rejectionReason}',
                                        style: const TextStyle(color: AppColors.error, fontSize: 12),
                                      ),
                                    ),
                                  ],

                                  if (c.cancellationReason != null && c.cancellationReason!.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'Cancellation Reason: ${c.cancellationReason}',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                      ),
                                    ),
                                  ],

                                  // Cancel Action (Only for PENDING / APPROVED)
                                  if (c.status == 'PENDING' || c.status == 'APPROVED') ...[
                                    const SizedBox(height: 12),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.error,
                                          side: const BorderSide(color: AppColors.error),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        ),
                                        onPressed: () => _showCancelDialog(c),
                                        icon: const Icon(Icons.cancel_outlined, size: 16),
                                        label: const Text('Cancel Booking', style: TextStyle(fontSize: 12)),
                                      ),
                                    ),
                                  ],

                                  // Rate Session (Only for COMPLETED)
                                  if (c.status == 'COMPLETED') ...[
                                    const SizedBox(height: 12),
                                    Builder(builder: (ctx) {
                                      final feedbackProv = Provider.of<FeedbackProvider>(ctx, listen: false);
                                      final hasFeedback = feedbackProv.consultationFeedbackCache.containsKey(c.id) &&
                                          feedbackProv.consultationFeedbackCache[c.id] != null;
                                      return hasFeedback
                                          ? Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: AppColors.successLight,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.check_circle, size: 14, color: AppColors.success),
                                                  SizedBox(width: 6),
                                                  Text('Review Submitted', style: TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.bold)),
                                                ],
                                              ),
                                            )
                                          : ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFFF59E0B),
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                              ),
                                              onPressed: () async {
                                                await feedbackProv.fetchConsultationFeedback(c.id);
                                                if (context.mounted) {
                                                  showDialog(
                                                    context: context,
                                                    builder: (_) => SubmitFeedbackDialog(consultation: c),
                                                  );
                                                }
                                              },
                                              icon: const Icon(Icons.star_rounded, size: 16),
                                              label: const Text('Rate This Session', style: TextStyle(fontSize: 12)),
                                            );
                                    }),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
