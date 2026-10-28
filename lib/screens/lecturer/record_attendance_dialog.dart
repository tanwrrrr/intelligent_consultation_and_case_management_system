import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/attendance_waitlist_provider.dart';
import '../../providers/consultation_provider.dart';

class RecordAttendanceDialog extends StatefulWidget {
  final ConsultationModel consultation;

  const RecordAttendanceDialog({super.key, required this.consultation});

  @override
  State<RecordAttendanceDialog> createState() => _RecordAttendanceDialogState();
}

class _RecordAttendanceDialogState extends State<RecordAttendanceDialog> {
  String _selectedStatus = 'ATTENDED'; // ATTENDED, STUDENT_NO_SHOW, LECTURER_NO_SHOW, CANCELLED
  final _remarksController = TextEditingController();

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final provider = Provider.of<AttendanceWaitlistProvider>(context, listen: false);
    final consultProvider = Provider.of<ConsultationProvider>(context, listen: false);

    final ok = await provider.recordAttendance(
      consultationId: widget.consultation.id,
      status: _selectedStatus,
      remarks: _remarksController.text.trim(),
    );

    if (mounted) {
      if (ok) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context, true);
        await consultProvider.fetchLecturerConsultations();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Attendance marked as ${_selectedStatus.replaceAll('_', ' ')}!'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage ?? 'Failed to record attendance'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AttendanceWaitlistProvider>(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 480),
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
                    child: const Icon(Icons.fact_check, color: AppColors.roleLecturer),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Record Attendance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Track student presence and session notes', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const Divider(height: 20),

              // Consultation Summary Info
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.consultation.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text('Student: ${widget.consultation.studentName ?? "Student"} (${widget.consultation.studentIdNumber ?? ""})',
                        style: const TextStyle(fontSize: 12, color: AppColors.roleStudent, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${widget.consultation.consultationDate} • ${widget.consultation.startTime.substring(0, 5)} - ${widget.consultation.endTime.substring(0, 5)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Attendance Status Radio Options
              const Text('Attendance Outcome:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),

              _buildStatusTile('ATTENDED', 'Attended (Present)', Icons.check_circle_outline, AppColors.success),
              _buildStatusTile('STUDENT_NO_SHOW', 'Student Absent (No-Show)', Icons.person_off_outlined, AppColors.error),
              _buildStatusTile('CANCELLED', 'Session Cancelled', Icons.cancel_outlined, AppColors.textSecondary),

              const SizedBox(height: 14),

              // Remarks input
              TextField(
                controller: _remarksController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Session Notes / Remarks (Optional)',
                  hintText: 'e.g. Student arrived on time, reviewed chapter 2 structure, advised on database normalization.',
                ),
              ),
              const SizedBox(height: 20),

              // Submit Button
              ElevatedButton.icon(
                onPressed: provider.isLoading ? null : _submit,
                icon: const Icon(Icons.save),
                label: provider.isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save Attendance Record'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusTile(String value, String label, IconData icon, Color color) {
    final isSelected = _selectedStatus == value;
    return InkWell(
      onTap: () => setState(() => _selectedStatus = value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : AppColors.cardBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isSelected ? color : AppColors.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? color : AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
            if (isSelected) Icon(Icons.check, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}
