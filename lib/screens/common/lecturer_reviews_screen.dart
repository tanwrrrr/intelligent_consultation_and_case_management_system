import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/feedback_models.dart';
import '../../providers/feedback_provider.dart';

class LecturerReviewsScreen extends StatefulWidget {
  final int lecturerProfileId;
  final String lecturerName;
  final String lecturerTitle;

  const LecturerReviewsScreen({
    super.key,
    required this.lecturerProfileId,
    required this.lecturerName,
    required this.lecturerTitle,
  });

  @override
  State<LecturerReviewsScreen> createState() => _LecturerReviewsScreenState();
}

class _LecturerReviewsScreenState extends State<LecturerReviewsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<FeedbackProvider>(context, listen: false)
          .fetchLecturerReviews(widget.lecturerProfileId);
    });
  }

  Widget _buildStarRow(double rating, {double size = 18}) {
    final fullStars = rating.floor();
    final hasHalf = (rating - fullStars) >= 0.5;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        if (i < fullStars) {
          return Icon(Icons.star_rounded, size: size, color: const Color(0xFFF59E0B));
        } else if (i == fullStars && hasHalf) {
          return Icon(Icons.star_half_rounded, size: size, color: const Color(0xFFF59E0B));
        } else {
          return Icon(Icons.star_outline_rounded, size: size, color: AppColors.textMuted);
        }
      }),
    );
  }

  Widget _buildDistributionBar(int star, int count, int total) {
    final percent = total > 0 ? count / total : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 10,
            child: Text('$star', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.star_rounded, size: 11, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: percent,
                minHeight: 8,
                backgroundColor: AppColors.cardBorder,
                color: const Color(0xFFF59E0B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 18,
            child: Text('$count', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<FeedbackProvider>(context);
    final reviews = provider.currentLecturerReviews;
    final summary = provider.currentLecturerSummary;

    return Scaffold(
      appBar: AppBar(
        title: Text('${NameFormatter.formatLecturerName(title: widget.lecturerTitle, fullName: widget.lecturerName)} — Reviews'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => provider.fetchLecturerReviews(widget.lecturerProfileId),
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
                  // Rating Summary Card
                  if (summary != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Big average rating block
                            Column(
                              children: [
                                Text(
                                  summary.averageRating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontSize: 52,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                    height: 1.0,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildStarRow(summary.averageRating, size: 20),
                                const SizedBox(height: 4),
                                Text(
                                  '${summary.totalReviews} review${summary.totalReviews != 1 ? 's' : ''}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            const SizedBox(width: 24),
                            // Distribution bars
                            Expanded(
                              child: Column(
                                children: [5, 4, 3, 2, 1].map((star) {
                                  return _buildDistributionBar(star, summary.distribution[star] ?? 0, summary.totalReviews);
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),

                  // Reviews heading
                  if (reviews.isNotEmpty) ...[
                    Row(
                      children: [
                        const Text('Student Reviews', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const Spacer(),
                        Text('${reviews.length} Review${reviews.length != 1 ? 's' : ''}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...reviews.map((review) => _buildReviewCard(review)),
                  ] else
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            Icon(Icons.rate_review_outlined, size: 64, color: AppColors.textMuted.withValues(alpha: 0.5)),
                            const SizedBox(height: 12),
                            const Text('No reviews yet.', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 4),
                            const Text('Student reviews will appear here after completed consultations.',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 12), textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildReviewCard(FeedbackModel review) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.roleStudent.withValues(alpha: 0.15),
                  child: Text(
                    (review.studentName?.isNotEmpty == true) ? review.studentName![0].toUpperCase() : 'S',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.roleStudent),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(review.studentName ?? 'Student', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      if (review.studentProgram != null)
                        Text(review.studentProgram!, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                _buildStarRow(review.rating.toDouble(), size: 16),
              ],
            ),

            if (review.consultationTitle != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  review.consultationTitle!,
                  style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ),
            ],

            if (review.comments != null && review.comments!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '"${review.comments!}"',
                style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: AppColors.textPrimary, height: 1.5),
              ),
            ],

            const SizedBox(height: 8),
            Text(
              review.createdAt?.substring(0, 10) ?? '',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
