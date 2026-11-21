import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/feedback_models.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/feedback_provider.dart';

class MyReviewsScreen extends StatefulWidget {
  const MyReviewsScreen({super.key});

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<FeedbackProvider>(context, listen: false).fetchMyReviews();
    });
  }

  Widget _buildStarRow(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) => Icon(
        i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
        size: 16,
        color: i < rating ? const Color(0xFFF59E0B) : AppColors.textMuted,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isLecturer = authProvider.currentUser?.role == UserRole.lecturer;
    final provider = Provider.of<FeedbackProvider>(context);
    final reviews = provider.myReviews;

    return Scaffold(
      appBar: AppBar(
        title: Text(isLecturer ? 'Student Reviews & Ratings' : 'My Reviews & Ratings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => provider.fetchMyReviews(),
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : reviews.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.rate_review_outlined, size: 72, color: AppColors.textMuted.withValues(alpha: 0.4)),
                        const SizedBox(height: 16),
                        Text(
                          isLecturer ? 'No Student Reviews Yet' : 'No Reviews Submitted Yet',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isLecturer
                              ? 'When students complete consultation sessions with you and submit ratings, their feedback and reviews will appear here.'
                              : 'After your consultation is marked as Completed, you will be able to rate and review your lecturer.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: reviews.length,
                  itemBuilder: (ctx, idx) {
                    final review = reviews[idx];
                    return _buildReviewCard(review, isLecturer);
                  },
                ),
    );
  }

  Widget _buildReviewCard(FeedbackModel review, bool isLecturer) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(review.consultationTitle ?? 'Consultation Session',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (isLecturer) ...[
                        if (review.studentName != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.person, size: 13, color: AppColors.roleStudent),
                              const SizedBox(width: 4),
                              Text('Student: ${review.studentName}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.roleStudent, fontWeight: FontWeight.w600)),
                              if (review.studentProgram != null) ...[
                                const SizedBox(width: 6),
                                Text('• ${review.studentProgram}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ],
                          ),
                        ],
                      ] else ...[
                        if (review.lecturerName != null) ...[
                          const SizedBox(height: 4),
                          Text(NameFormatter.formatLecturerName(title: review.lecturerTitle ?? 'Dr.', fullName: review.lecturerName ?? ''),
                              style: const TextStyle(fontSize: 12, color: AppColors.roleLecturer, fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildStarRow(review.rating),
                    const SizedBox(height: 2),
                    Text('${review.rating}/5', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFD97706))),
                  ],
                ),
              ],
            ),

            if (review.consultationDate != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.event, size: 13, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(review.consultationDate!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ],

            if (review.comments != null && review.comments!.isNotEmpty) ...[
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
                    const Icon(Icons.format_quote, size: 16, color: AppColors.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        review.comments!,
                        style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textPrimary, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (review.createdAt != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  'Submitted ${review.createdAt!.substring(0, 10)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
