import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../common/chat_screen.dart';
import 'record_attendance_dialog.dart';

class LecturerConsultationsScreen extends StatefulWidget {
  final int? initialConsultationId;
  const LecturerConsultationsScreen({super.key, this.initialConsultationId});

  @override
  State<LecturerConsultationsScreen> createState() => _LecturerConsultationsScreenState();
}

class _LecturerConsultationsScreenState extends State<LecturerConsultationsScreen> {
  String _selectedFilter = 'ALL';
  int? _highlightedConsultationId;

  @override
  void initState() {
    super.initState();
    _highlightedConsultationId = widget.initialConsultationId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadConsultations());
  }

  void _loadConsultations() {
    Provider.of<ConsultationProvider>(context, listen: false)
        .fetchLecturerConsultations(status: _selectedFilter);
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'APPROVED': return AppColors.success;
      case 'PENDING': return AppColors.warning;
      case 'COMPLETED': return AppColors.info;
      case 'REJECTED':
      case 'CANCELLED':
      case 'NO_SHOW': return AppColors.error;
      default: return AppColors.textSecondary;
    }
  }

  void _showApproveDialog(ConsultationModel c) {
    if (c.isPastSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot approve a consultation whose scheduled date has already passed.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final venueController = TextEditingController(text: c.meetingLinkOrVenue ?? '');
    bool isApproving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Approve Consultation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Approve consultation with ${c.studentName ?? "Student"}?',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                '"${c.title}"',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      c.mode == 'ONLINE' ? Icons.videocam : Icons.location_on,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${c.mode}  •  ${c.consultationDate}  •  ${c.formattedTimeRange}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: venueController,
                decoration: InputDecoration(
                  labelText: c.mode == 'ONLINE' ? 'Meeting Link (Google Meet / Zoom)' : 'Venue / Office Location',
                  hintText: c.mode == 'ONLINE' ? 'https://meet.google.com/...' : 'e.g. Block B, Room 302',
                  helperText: c.mode == 'ONLINE'
                      ? 'Provide link for online consultation'
                      : 'Physical meeting room (optional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isApproving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: isApproving
                  ? null
                  : () async {
                      setDialogState(() => isApproving = true);
                      final provider = Provider.of<ConsultationProvider>(context, listen: false);
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await provider.updateConsultationStatus(
                        c.id,
                        status: 'APPROVED',
                        meetingLinkOrVenue: venueController.text.trim().isNotEmpty
                            ? venueController.text.trim()
                            : null,
                      );
                      if (!mounted || !ctx.mounted) return;
                      Navigator.pop(ctx);
                      messenger.showSnackBar(SnackBar(
                        content: Text(ok ? 'Consultation approved!' : (provider.errorMessage ?? 'Failed to approve')),
                        backgroundColor: ok ? AppColors.success : AppColors.error,
                      ));
                    },
              icon: isApproving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check, size: 18),
              label: Text(isApproving ? 'Approving...' : 'Approve'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRejectDialog(ConsultationModel c) {
    if (c.isPastSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot reject a consultation whose scheduled date has already passed.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Consultation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reject "${c.title}" from ${c.studentName}?',
                style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Rejection Reason (required)',
                hintText: 'e.g. Time slot conflict, topic is out of my scope...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Please provide a rejection reason'), backgroundColor: AppColors.error),
                );
                return;
              }
              Navigator.pop(ctx);
              final provider = Provider.of<ConsultationProvider>(context, listen: false);
              final ok = await provider.updateConsultationStatus(
                c.id,
                status: 'REJECTED',
                rejectionReason: reason,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? 'Consultation rejected' : provider.errorMessage ?? 'Failed'),
                  backgroundColor: ok ? AppColors.warning : AppColors.error,
                ));
              }
            },
            icon: const Icon(Icons.close),
            label: const Text('Reject'),
          ),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ConsultationProvider>(context);
    final list = provider.lecturerConsultations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Consultation Requests'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadConsultations),
        ],
      ),
      body: Column(
        children: [
          // Filter row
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
                      label: Text(status == 'ALL' ? 'All' : status[0] + status.substring(1).toLowerCase()),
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

          // Consultation list
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inbox, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text('No "$_selectedFilter" consultations.',
                                style: const TextStyle(color: AppColors.textSecondary)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        itemBuilder: (ctx, idx) {
                          final c = list[idx];
                          final statusColor = _getStatusColor(c.status);
                          final isHighlighted = _highlightedConsultationId != null && c.id == _highlightedConsultationId;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: isHighlighted
                                  ? const BorderSide(color: Color(0xFF2563EB), width: 2.0)
                                  : BorderSide.none,
                            ),
                            color: isHighlighted ? const Color(0xFFEFF6FF) : null,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Header row
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(c.title,
                                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(c.status,
                                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),

                                  // Student info row
                                  Row(
                                    children: [
                                      const Icon(Icons.person, size: 14, color: AppColors.roleStudent),
                                      const SizedBox(width: 4),
                                      Text(c.studentName ?? 'Student',
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.roleStudent)),
                                      if (c.studentIdNumber != null) ...[
                                        const SizedBox(width: 8),
                                        Text('• ${c.studentIdNumber}',
                                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                      ],
                                    ],
                                  ),
                                  if (c.categoryName != null) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.category_outlined, size: 13, color: AppColors.textMuted),
                                        const SizedBox(width: 4),
                                        Text(c.categoryName!,
                                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 10),

                                  // Description
                                  Text(c.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                                  const SizedBox(height: 10),
                                  const Divider(height: 1),
                                  const SizedBox(height: 8),

                                  // Schedule row
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 6),
                                      Text(c.consultationDate,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                      const SizedBox(width: 14),
                                      const Icon(Icons.access_time, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 6),
                                      Text(c.formattedTimeRange,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(c.mode,
                                            style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),

                                  // Meeting Link / Venue row if set
                                  if (c.meetingLinkOrVenue != null && c.meetingLinkOrVenue!.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppColors.cardBorder),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            c.mode == 'ONLINE' ? Icons.videocam_outlined : Icons.room_outlined,
                                            size: 15,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              c.meetingLinkOrVenue!,
                                              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  // Actions row for PENDING
                                  if (c.status == 'PENDING') ...[
                                    if (c.isPastSession) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.grey.shade300),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.history_toggle_off, size: 16, color: Colors.grey.shade600),
                                            const SizedBox(width: 8),
                                            const Expanded(
                                              child: Text(
                                                'Scheduled date has passed — Request expired',
                                                style: TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic, fontWeight: FontWeight.w500),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: AppColors.error,
                                                side: const BorderSide(color: AppColors.error),
                                              ),
                                              onPressed: () => _showRejectDialog(c),
                                              icon: const Icon(Icons.close, size: 16),
                                              label: const Text('Reject'),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                                              onPressed: () => _showApproveDialog(c),
                                              icon: const Icon(Icons.check, size: 16),
                                              label: const Text('Approve'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],

                                  // Action row for APPROVED
                                  if (c.status == 'APPROVED') ...[
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        if (c.studentUserId != null && c.studentUserId! > 0) ...[
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: AppColors.primary,
                                              side: const BorderSide(color: AppColors.primary),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                            ),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => ChatScreen(
                                                    otherUserId: c.studentUserId!,
                                                    otherUserName: c.studentName ?? 'Student',
                                                    otherUserRole: 'STUDENT',
                                                    consultationId: c.id,
                                                    contextTitle: c.title,
                                                  ),
                                                ),
                                              );
                                            },
                                            icon: const Icon(Icons.chat_bubble_outline, size: 15),
                                            label: const Text('Chat', style: TextStyle(fontSize: 12)),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.primary,
                                              foregroundColor: Colors.white,
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                            ),
                                            onPressed: () {
                                              showDialog<bool>(
                                                context: context,
                                                builder: (_) => RecordAttendanceDialog(consultation: c),
                                              ).then((updated) {
                                                if (updated == true && mounted) {
                                                  Provider.of<ConsultationProvider>(context, listen: false)
                                                      .fetchLecturerConsultations(status: _selectedFilter, silent: true);
                                                }
                                              });
                                            },
                                            icon: const Icon(Icons.fact_check, size: 16),
                                            label: const Text('Record Attendance & Notes', style: TextStyle(fontSize: 12)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  // Rejection reason
                                  if (c.rejectionReason != null && c.rejectionReason!.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.errorLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text('Rejection Reason: ${c.rejectionReason}',
                                          style: const TextStyle(color: AppColors.error, fontSize: 12)),
                                    ),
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
