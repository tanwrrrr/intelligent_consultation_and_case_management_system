import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/analytics_provider.dart';
import 'components/admin_data_table.dart';

class AdminFeedbackScreen extends StatefulWidget {
  const AdminFeedbackScreen({super.key});

  @override
  State<AdminFeedbackScreen> createState() => _AdminFeedbackScreenState();
}

class _AdminFeedbackScreenState extends State<AdminFeedbackScreen> {
  String _selectedRating = 'ALL';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadFeedback();
    });
  }

  void _loadFeedback() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    adminProv.fetchFeedback(
      rating: _selectedRating == 'ALL' ? null : _selectedRating,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showFeedbackDetails(Map<String, dynamic> f) {
    final int rating = f['rating'] is num ? (f['rating'] as num).toInt() : int.tryParse(f['rating']?.toString() ?? '5') ?? 5;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 22),
            ),
            const SizedBox(width: 12),
            const Text('Feedback & Rating Details', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Consultation', f['consultation_title'] ?? 'Session #${f['consultation_id']}'),
              _buildDetailRow('Student', '${f['student_name']} (${f['student_id_number'] ?? 'Student'})'),
              _buildDetailRow('Lecturer', '${f['lecturer_name']} (${f['department'] ?? 'Faculty'})'),
              _buildDetailRow('Submitted Date', f['created_at']?.toString().substring(0, 10) ?? '—'),
              const Divider(height: 16),
              Row(
                children: [
                  const SizedBox(
                    width: 120,
                    child: Text('Given Rating', style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: i < rating ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('$rating.0 / 5.0', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A))),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Student Comments:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF475569))),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  f['comments']?.toString().isNotEmpty == true ? f['comments'] : 'No written feedback provided.',
                  style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF1E293B)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminProv = Provider.of<AdminProvider>(context);
    final analytics = Provider.of<AnalyticsProvider>(context);
    final feedbackList = adminProv.feedbackList;
    final summary = analytics.adminSummary;
    final fbOverview = analytics.feedbackOverview;

    final distMap = <int, int>{};
    if (fbOverview != null) {
      for (final item in fbOverview.ratingDistribution) {
        distMap[item.star] = item.count;
      }
    }

    final int fallbackReviews = summary != null
        ? summary.feedback.topLecturers.fold<int>(0, (sum, l) => sum + l.reviewCount)
        : 0;
    final totalReviews = fbOverview?.totalReviews ?? fallbackReviews;
    final rawAvgRating = summary?.feedback.avgPlatformRating ?? 0.0;
    final avgRating = rawAvgRating.isFinite ? rawAvgRating : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Rating Summary Cards Row
          Row(
            children: [
              // Overall Average Score Card
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.star_rounded, size: 36, color: Color(0xFFD97706)),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                avgRating > 0 ? avgRating.toStringAsFixed(2) : '0.00',
                                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                              ),
                              const Text(' / 5.0', style: TextStyle(fontSize: 16, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            totalReviews > 0
                                ? 'Based on $totalReviews Verified Student Reviews'
                                : 'No student feedback reviews yet',
                            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // Rating Distribution Progress Bars
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  ),
                  child: Column(
                    children: [5, 4, 3, 2, 1].map((star) {
                      final count = distMap[star] ?? 0;
                      final rawRatio = totalReviews > 0 ? (count / totalReviews) : 0.0;
                      final ratio = rawRatio.isFinite ? rawRatio.clamp(0.0, 1.0) : 0.0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 45,
                              child: Row(
                                children: [
                                  Text('$star', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  const Icon(Icons.star, size: 12, color: Color(0xFFF59E0B)),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
                                  minHeight: 6,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 30,
                              child: Text(
                                '$count',
                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Feedback Data Table
          AdminDataTableCard<Map<String, dynamic>>(
            title: 'Student Feedback & Ratings Oversight',
            subtitle: 'Complete list of student-submitted consultation ratings, satisfaction levels, and written remarks',
            isLoading: adminProv.isLoading,
            errorMessage: adminProv.errorMessage,
            onRefresh: _loadFeedback,
            filterWidgets: [
              // Search Input
              SizedBox(
                width: 240,
                height: 40,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search remarks, student, lecturer...',
                    hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                  ),
                  onSubmitted: (_) => _loadFeedback(),
                ),
              ),

              // Rating Filter
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedRating,
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Ratings', style: TextStyle(fontSize: 13))),
                      DropdownMenuItem(value: '5', child: Text('5 Stars ★★★★★', style: TextStyle(fontSize: 13))),
                      DropdownMenuItem(value: '4', child: Text('4 Stars ★★★★☆', style: TextStyle(fontSize: 13))),
                      DropdownMenuItem(value: '3', child: Text('3 Stars ★★★☆☆', style: TextStyle(fontSize: 13))),
                      DropdownMenuItem(value: '2', child: Text('2 Stars ★★☆☆☆', style: TextStyle(fontSize: 13))),
                      DropdownMenuItem(value: '1', child: Text('1 Star ★☆☆☆☆', style: TextStyle(fontSize: 13))),
                    ],
                    onChanged: (val) {
                      setState(() => _selectedRating = val ?? 'ALL');
                      _loadFeedback();
                    },
                  ),
                ),
              ),
            ],
            columnHeaders: const [
              'Consultation',
              'Student',
              'Lecturer',
              'Rating',
              'Student Comments',
              'Submitted Date',
              'Action',
            ],
            items: feedbackList,
            rowBuilder: (f) {
              final int rating = f['rating'] is num ? (f['rating'] as num).toInt() : int.tryParse(f['rating']?.toString() ?? '5') ?? 5;
              final comments = f['comments']?.toString() ?? 'No written comment provided.';

              return [
                Text(f['consultation_title'] ?? 'Consultation #${f['consultation_id']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(f['student_name'] ?? 'Student'),
                Text(f['lecturer_name'] ?? 'Lecturer'),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    5,
                    (i) => Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: i < rating ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    comments,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(f['created_at']?.toString().substring(0, 10) ?? '—'),
                IconButton(
                  icon: const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF2563EB)),
                  tooltip: 'View Feedback Details',
                  onPressed: () => _showFeedbackDetails(f),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
