import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/consultation_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/feedback_provider.dart';

class SubmitFeedbackDialog extends StatefulWidget {
  final ConsultationModel consultation;

  const SubmitFeedbackDialog({super.key, required this.consultation});

  @override
  State<SubmitFeedbackDialog> createState() => _SubmitFeedbackDialogState();
}

class _SubmitFeedbackDialogState extends State<SubmitFeedbackDialog> {
  int _selectedRating = 5;
  final _commentsController = TextEditingController();

  final Map<int, String> _ratingLabels = {
    5: 'Exceptional Guidance (5/5)',
    4: 'Very Helpful & Clear (4/5)',
    3: 'Satisfactory (3/5)',
    2: 'Needs Improvement (2/5)',
    1: 'Poor / Incomplete (1/5)',
  };

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final feedbackProvider = Provider.of<FeedbackProvider>(context, listen: false);
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    final commentText = _commentsController.text.trim();

    // Proactively refresh Firebase ID token to prevent session expired 401
    await authProvider.refreshToken(forceRefresh: true);

    final ok = await feedbackProvider.submitFeedback(
      consultationId: widget.consultation.id,
      rating: _selectedRating,
      comments: commentText,
    );

    if (ok) {
      // Only mark local consultation as reviewed when backend submit actually succeeded
      consultationProvider.markConsultationFeedbackSubmitted(
        widget.consultation.id,
        _selectedRating.toDouble(),
        commentText.isNotEmpty ? commentText : null,
      );
    }

    if (mounted) {
      if (ok) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thank you! Your review has been submitted.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(feedbackProvider.errorMessage ?? 'Failed to submit review'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<FeedbackProvider>(context);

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
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.star_rounded, color: AppColors.warning, size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Rate & Review Session', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Help improve consultation quality for all students', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
                    Text(
                      'Lecturer: ${NameFormatter.formatLecturerName(title: widget.consultation.lecturerTitle, fullName: widget.consultation.lecturerName)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.roleLecturer, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text('${widget.consultation.consultationDate} • ${widget.consultation.startTime.substring(0, 5)} - ${widget.consultation.endTime.substring(0, 5)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Star Rating Row
              const Center(
                child: Text('How was your consultation experience?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starNum = index + 1;
                  final isFilled = starNum <= _selectedRating;
                  return IconButton(
                    iconSize: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    icon: Icon(
                      isFilled ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: isFilled ? const Color(0xFFF59E0B) : AppColors.textMuted,
                    ),
                    onPressed: () => setState(() => _selectedRating = starNum),
                  );
                }),
              ),
              Center(
                child: Text(
                  _ratingLabels[_selectedRating] ?? '',
                  style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              const SizedBox(height: 18),

              // Comments input
              TextField(
                controller: _commentsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Feedback & Review Comments (Optional)',
                  hintText: 'Share what went well or how the guidance helped your academic project...',
                ),
              ),
              const SizedBox(height: 22),

              // Submit Button
              ElevatedButton.icon(
                onPressed: provider.isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: provider.isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Submit Review & Rating'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
