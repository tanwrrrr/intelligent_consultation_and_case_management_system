import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/feedback_provider.dart';
import '../../widgets/cancel_consultation_dialog.dart';
import 'recommendations_screen.dart';
import 'submit_feedback_dialog.dart';

class StudentConsultationsScreen extends StatefulWidget {
  final int? initialConsultationId;
  const StudentConsultationsScreen({super.key, this.initialConsultationId});

  @override
  State<StudentConsultationsScreen> createState() => _StudentConsultationsScreenState();
}

class _StudentConsultationsScreenState extends State<StudentConsultationsScreen> {
  String _selectedFilter = 'ALL';
  int? _highlightedConsultationId;

  @override
  void initState() {
    super.initState();
    _highlightedConsultationId = widget.initialConsultationId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConsultations();
    });
  }

  void _loadConsultations({bool silent = false}) {
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    consultationProvider.fetchStudentConsultations(status: _selectedFilter, silent: silent);
  }

  void _showCancelDialog(ConsultationModel consultation) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => CancelConsultationDialog(consultation: consultation),
    );
    if (result == true) {
      _loadConsultations(silent: true);
    }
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
      case 'EXPIRED':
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
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.event_note_rounded, size: 48, color: AppColors.primary),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _selectedFilter == 'ALL'
                                    ? 'No consultations yet'
                                    : 'No consultations found under "$_selectedFilter"',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Book a consultation with your lecturer to get started.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                              ),
                              const SizedBox(height: 18),
                              ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const RecommendationsScreen()),
                                  );
                                },
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Book Consultation'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        itemBuilder: (context, idx) {
                          final c = list[idx];
                          final displayStatus = c.displayStatus;
                          final statusColor = _getStatusColor(displayStatus);
                          final isHighlighted = _highlightedConsultationId != null && c.id == _highlightedConsultationId;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            shape: isHighlighted
                                ? RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(color: Color(0xFF2563EB), width: 2),
                                  )
                                : null,
                            color: isHighlighted ? const Color(0xFFF0F9FF) : null,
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
                                          displayStatus,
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

                                  // Cancel Action (Only when valid under lifecycle rules)
                                  if (c.canCancel) ...[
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
                                    Consumer<FeedbackProvider>(
                                      builder: (ctx, feedbackProv, _) {
                                        final isSubmitted = c.hasFeedback || feedbackProv.isFeedbackSubmitted(c.id);
                                        return isSubmitted
                                            ? Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFECFDF5),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFFA7F3D0)),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF059669)),
                                                    const SizedBox(width: 6),
                                                    const Text(
                                                      'Review Submitted',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Color(0xFF059669),
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                    if (c.feedbackRating != null && c.feedbackRating! > 0) ...[
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        '★ ${c.feedbackRating!.toStringAsFixed(1)}',
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          color: Color(0xFFD97706),
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              )
                                            : ElevatedButton.icon(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(0xFFF59E0B),
                                                  foregroundColor: Colors.white,
                                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                ),
                                                onPressed: () {
                                                  showDialog(
                                                    context: context,
                                                    builder: (_) => SubmitFeedbackDialog(consultation: c),
                                                  );
                                                },
                                                icon: const Icon(Icons.star_rounded, size: 16),
                                                label: const Text('Rate This Session', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                              );
                                      },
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
