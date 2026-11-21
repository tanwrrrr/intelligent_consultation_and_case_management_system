import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/date_time_helper.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/case_models.dart';
import '../../providers/case_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/app_dropdown.dart';
import 'chat_screen.dart';

class CaseDetailScreen extends StatefulWidget {
  final int caseId;
  final bool isLecturer;

  const CaseDetailScreen({
    super.key,
    required this.caseId,
    this.isLecturer = false,
  });

  @override
  State<CaseDetailScreen> createState() => _CaseDetailScreenState();
}

class _CaseDetailScreenState extends State<CaseDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Provider.of<CaseProvider>(context, listen: false).fetchCaseDetail(widget.caseId);
      NotificationProvider.instance?.fetchUnreadCount();
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'OPEN': return AppColors.info;
      case 'IN_PROGRESS': return AppColors.warning;
      case 'RESOLVED': return AppColors.success;
      case 'CLOSED': return AppColors.textSecondary;
      default: return AppColors.textMuted;
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority) {
      case 'CRITICAL': return AppColors.error;
      case 'HIGH': return const Color(0xFFEA580C);
      case 'MEDIUM': return AppColors.warning;
      case 'LOW': return AppColors.success;
      default: return AppColors.textSecondary;
    }
  }

  void _showAddFollowupDialog(CaseModel caseModel) {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final notesController = TextEditingController();
    final actionController = TextEditingController();
    double progress = (caseModel.progressPercentage).toDouble();
    bool isSubmitting = false;
    String? localError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.roleLecturer.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.add_comment, color: AppColors.roleLecturer),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Add Follow-Up Record',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  if (localError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              localError!,
                              style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Title
                  TextFormField(
                    controller: titleController,
                    decoration: InputDecoration(
                      labelText: 'Follow-up Title *',
                      hintText: 'e.g. FYP Methodology Review, Progress Check',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    validator: (v) {
                      final val = v?.trim() ?? '';
                      if (val.isEmpty) return 'Title is required';
                      if (val.length < 3) return 'Title must be at least 3 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Notes
                  TextFormField(
                    controller: notesController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: 'Progress Notes *',
                      hintText: 'Summarise what was discussed, reviewed, and recommendations provided...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    validator: (v) {
                      final val = v?.trim() ?? '';
                      if (val.isEmpty) return 'Progress notes are required';
                      if (val.length < 5) return 'Notes must be at least 5 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Action Items
                  TextFormField(
                    controller: actionController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Action Items (optional)',
                      hintText: '1. Complete Chapter 3\n2. Integrate API module\n3. Schedule next review',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Progress Slider
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Overall Progress: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${progress.round()}%',
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: progress,
                    min: 0,
                    max: 100,
                    divisions: 20,
                    activeColor: AppColors.primary,
                    label: '${progress.round()}%',
                    onChanged: (val) => setSheet(() => progress = val),
                  ),
                  const SizedBox(height: 14),

                  // Submit button
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (formKey.currentState?.validate() != true) return;
                            setSheet(() {
                              isSubmitting = true;
                              localError = null;
                            });

                            final title = titleController.text.trim();
                            final notes = notesController.text.trim();
                            final actions = actionController.text.trim();

                            final caseProvider = Provider.of<CaseProvider>(context, listen: false);
                            final messenger = ScaffoldMessenger.of(context);
                            final ok = await caseProvider.addFollowup(
                              widget.caseId,
                              title: title,
                              notes: notes,
                              actionItems: actions.isNotEmpty ? actions : null,
                              progressPercentage: progress.round(),
                            );

                            if (!mounted || !ctx.mounted) return;

                            if (ok) {
                              Navigator.pop(ctx);
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Follow-up record added successfully!'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            } else {
                              setSheet(() {
                                isSubmitting = false;
                                localError = caseProvider.errorMessage ?? 'Failed to add follow-up record';
                              });
                            }
                          },
                    icon: isSubmitting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check, size: 18),
                    label: Text(isSubmitting ? 'Saving...' : 'Save Follow-Up'),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  void _showUpdateStatusDialog(CaseModel caseModel) {
    String selectedStatus = caseModel.status == 'OPEN' ? 'IN_PROGRESS' : caseModel.status;
    final summaryController = TextEditingController(text: caseModel.resolutionSummary ?? '');
    double progress = caseModel.progressPercentage.toDouble();
    final needsSummary = ['RESOLVED', 'CLOSED'];
    bool isSubmitting = false;
    String? localError;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) {
        // Prevent barrier dismiss while submitting by popping ourselves if needed
        return PopScope(
          canPop: !isSubmitting,
          child: Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Update Case Status',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 16),
                      if (localError != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.error),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppColors.error, size: 16),
                              const SizedBox(width: 8),
                              Expanded(child: Text(localError!, style: const TextStyle(color: AppColors.error, fontSize: 12))),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text('New Status:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 8),
                      AppDropdown<String>(
                        value: selectedStatus,
                        items: const [
                          AppDropdownItem(value: 'IN_PROGRESS', label: '🔵 IN PROGRESS'),
                          AppDropdownItem(value: 'RESOLVED', label: '🟢 RESOLVED'),
                          AppDropdownItem(value: 'CLOSED', label: '⚪ CLOSED'),
                        ],
                        onChanged: isSubmitting
                            ? (val) {}
                            : (val) {
                                setDialog(() {
                                  selectedStatus = val;
                                  if (needsSummary.contains(selectedStatus)) {
                                    progress = 100.0;
                                  }
                                  localError = null;
                                });
                              },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Progress %:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${progress.round()}%',
                              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF2563EB), fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: progress,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        label: '${progress.round()}%',
                        onChanged: isSubmitting
                            ? null
                            : (val) => setDialog(() => progress = val),
                      ),
                      if (needsSummary.contains(selectedStatus)) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: summaryController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Resolution Summary (required)',
                            hintText: 'Summarise the final outcome and resolution of this case...',
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    if (needsSummary.contains(selectedStatus) && summaryController.text.trim().isEmpty) {
                                      setDialog(() {
                                        localError = 'Resolution summary is required when closing or resolving a case.';
                                      });
                                      return;
                                    }

                                    setDialog(() {
                                      isSubmitting = true;
                                      localError = null;
                                    });

                                    final caseProvider = Provider.of<CaseProvider>(context, listen: false);
                                    final ok = await caseProvider.updateCaseStatus(
                                      widget.caseId,
                                      status: selectedStatus,
                                      resolutionSummary: summaryController.text.trim().isNotEmpty ? summaryController.text.trim() : null,
                                      progressPercentage: progress.round(),
                                    );

                                    if (!mounted || !ctx.mounted) return;

                                    if (ok) {
                                      Navigator.pop(ctx);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Case status updated successfully!'),
                                          backgroundColor: AppColors.success,
                                        ),
                                      );
                                    } else {
                                      setDialog(() {
                                        isSubmitting = false;
                                        localError = caseProvider.errorMessage ?? 'Failed to update case status. Please try again.';
                                      });
                                    }
                                  },
                            child: isSubmitting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Update Status'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final caseProvider = Provider.of<CaseProvider>(context);
    final caseModel = caseProvider.selectedCase;
    final followups = caseProvider.followups;

    if (caseProvider.isLoading && caseModel == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Case Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (caseModel == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Case Details')),
        body: const Center(child: Text('Case not found')),
      );
    }

    final statusColor = _getStatusColor(caseModel.status);
    final priorityColor = _getPriorityColor(caseModel.priority);

    return Scaffold(
      appBar: AppBar(
        title: Text(caseModel.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (widget.isLecturer && caseModel.status != 'CLOSED')
            TextButton.icon(
              onPressed: () => _showUpdateStatusDialog(caseModel),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Update Status'),
            ),
        ],
      ),
      floatingActionButton: widget.isLecturer && caseModel.status != 'CLOSED'
          ? FloatingActionButton.extended(
              onPressed: () => _showAddFollowupDialog(caseModel),
              icon: const Icon(Icons.add_comment),
              label: const Text('Add Follow-Up'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => caseProvider.fetchCaseDetail(widget.caseId),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Case Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status + Priority row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              caseModel.status.replaceAll('_', ' '),
                              style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: priorityColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.flag, size: 13, color: priorityColor),
                                const SizedBox(width: 4),
                                Text(
                                  caseModel.priority,
                                  style: TextStyle(color: priorityColor, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (caseModel.categoryName != null)
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  caseModel.categoryName!,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(caseModel.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(
                        caseModel.description,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
                      ),
                      const SizedBox(height: 16),

                      // People involved
                      if (!widget.isLecturer && caseModel.lecturerName != null)
                        _infoRow(
                          Icons.psychology,
                          NameFormatter.formatLecturerName(
                            title: caseModel.lecturerTitle,
                            fullName: caseModel.lecturerName,
                          ),
                          AppColors.roleLecturer,
                        ),
                      if (widget.isLecturer && caseModel.studentName != null)
                        _infoRow(Icons.person, '${caseModel.studentName} (${caseModel.studentIdNumber ?? ''})', AppColors.roleStudent),
                      if (widget.isLecturer && caseModel.program != null)
                        _infoRow(Icons.school, caseModel.program!, AppColors.textSecondary),

                      const SizedBox(height: 16),

                      // Progress bar
                      Row(
                        children: [
                          const Text('Overall Progress: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(
                            '${caseModel.progressPercentage}%',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 15),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: caseModel.progressPercentage / 100.0,
                          minHeight: 10,
                          backgroundColor: AppColors.cardBorder,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            caseModel.progressPercentage >= 80 ? AppColors.success : AppColors.primary,
                          ),
                        ),
                      ),

                      // Resolution summary
                      if (caseModel.resolutionSummary != null && caseModel.resolutionSummary!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.successLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.check_circle_outline, color: AppColors.success, size: 16),
                                  SizedBox(width: 6),
                                  Text('Resolution Summary', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.success, fontSize: 13)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                caseModel.resolutionSummary!,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF065F46), height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Direct Chat & Document Sharing Action Button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            final targetUserId = widget.isLecturer ? caseModel.studentUserId : caseModel.lecturerUserId;
                            if (targetUserId == null || targetUserId <= 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Cannot initiate chat: participant account not found.'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  otherUserId: targetUserId,
                                  otherUserName: widget.isLecturer ? (caseModel.studentName ?? 'Student') : (caseModel.lecturerName ?? 'Lecturer'),
                                  otherUserRole: widget.isLecturer ? 'STUDENT' : 'LECTURER',
                                  otherUserTitle: widget.isLecturer ? null : caseModel.lecturerTitle,
                                  otherUserDepartment: caseModel.department,
                                  caseId: caseModel.id,
                                  contextTitle: caseModel.title,
                                  caseStatus: caseModel.status,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.forum_outlined, size: 18),
                          label: const Text('Chat & Share Case Documents'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Follow-up Timeline
              Row(
                children: [
                  const Text('Follow-Up Timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${followups.length} record${followups.length != 1 ? 's' : ''}',
                      style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (followups.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        Icon(Icons.timeline, size: 48, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        const Text('No follow-up records yet.', style: TextStyle(color: AppColors.textSecondary)),
                        if (widget.isLecturer) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Tap the "Add Follow-Up" button to record the first session.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                _buildFollowupTimeline(followups),

              // Bottom padding for FAB
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowupTimeline(List<FollowUpModel> followups) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: followups.length,
      separatorBuilder: (context, index) => const SizedBox.shrink(),
      itemBuilder: (ctx, idx) {
        final fu = followups[idx];
        final isLast = idx == followups.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Timeline line + dot
              SizedBox(
                width: 48,
                child: Column(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isLast ? AppColors.primary : AppColors.primaryLight,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            color: isLast ? Colors.white : AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: AppColors.cardBorder,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // Follow-up content card
              Expanded(
                child: Container(
                  margin: EdgeInsets.only(bottom: isLast ? 0 : 16),
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isLast ? AppColors.primary.withValues(alpha: 0.3) : AppColors.cardBorder,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title + progress badge
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(fu.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${fu.progressPercentage}%',
                                  style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          if (fu.createdAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              AppDateTimeHelper.formatLocalDate(fu.createdAt),
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                          const SizedBox(height: 10),

                          // Notes
                          Text(
                            fu.notes,
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5),
                          ),

                          // Action Items
                          if (fu.actionItems != null && fu.actionItems!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.warningLight,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.task_alt, size: 14, color: AppColors.warning),
                                      SizedBox(width: 6),
                                      Text('Action Items', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.warning, fontSize: 12)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    fu.actionItems!,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
