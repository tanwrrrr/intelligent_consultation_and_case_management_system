import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/analytics_provider.dart';
import '../../core/utils/name_formatter.dart';
import 'components/admin_compact_table.dart';

class AdminFeedbackScreen extends StatefulWidget {
  const AdminFeedbackScreen({super.key});

  @override
  State<AdminFeedbackScreen> createState() => _AdminFeedbackScreenState();
}

class _AdminFeedbackScreenState extends State<AdminFeedbackScreen> {
  String _selectedRating = 'ALL';
  String _sortColumn = 'Submitted Date';
  bool _sortAscending = false;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      if (!adminProv.isLoadingFeedback && adminProv.feedbackList.isEmpty) {
        _loadFeedback();
      }
    });
  }

  void _loadFeedback() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    adminProv.fetchFeedback(
      rating: _selectedRating == 'ALL' ? null : _selectedRating,
      search: _searchController.text.trim(),
    );
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadFeedback);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedRating = 'ALL';
    });
    _loadFeedback();
  }

  bool get _isFiltered =>
      _searchController.text.trim().isNotEmpty ||
      _selectedRating != 'ALL';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showFeedbackDetails(Map<String, dynamic> f) {
    final int rating = f['rating'] is num ? (f['rating'] as num).toInt() : int.tryParse(f['rating']?.toString() ?? '5') ?? 5;
    final ratingColor = rating >= 4 ? const Color(0xFFD97706) : (rating >= 3 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
    final ratingBg = rating >= 4 ? const Color(0xFFFEF3C7) : (rating >= 3 ? const Color(0xFFFFFBEB) : const Color(0xFFFEE2E2));
    final ratingBorder = rating >= 4 ? const Color(0xFFFDE68A) : (rating >= 3 ? const Color(0xFFFCD34D) : const Color(0xFFFECACA));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Feedback Details',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: ratingBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: ratingBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.star_rounded, size: 13, color: ratingColor),
                            const SizedBox(width: 3),
                            Text(
                              '$rating.0',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: ratingColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    f['consultation_title'] ?? 'Session #${f['consultation_id']}',
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF94A3B8)),
              splashRadius: 18,
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                // Participants Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _buildModalRow(
                        icon: Icons.school_outlined,
                        iconColor: const Color(0xFF2563EB),
                        label: 'Student',
                        value: '${f['student_name'] ?? '—'} (${f['student_id_number'] ?? 'Student'})',
                      ),
                      const Divider(height: 16, color: Color(0xFFE2E8F0)),
                      _buildModalRow(
                        icon: Icons.badge_outlined,
                        iconColor: const Color(0xFF7C3AED),
                        label: 'Lecturer',
                        value: NameFormatter.formatLecturerName(
                          title: f['lecturer_title'],
                          fullName: f['lecturer_name'],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Session & Metadata Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _buildModalRow(
                        icon: Icons.calendar_today_outlined,
                        iconColor: const Color(0xFF64748B),
                        label: 'Submitted Date',
                        value: f['created_at']?.toString().substring(0, 10) ?? '—',
                      ),
                      const Divider(height: 16, color: Color(0xFFE2E8F0)),
                      _buildModalRow(
                        icon: Icons.star_outline_rounded,
                        iconColor: const Color(0xFFD97706),
                        label: 'Given Rating',
                        customValue: Row(
                          children: [
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  Icons.star_rounded,
                                  size: 17,
                                  color: i < rating ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$rating.0 / 5.0',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Student Comments Card
                Row(
                  children: const [
                    Icon(Icons.format_quote_rounded, size: 16, color: Color(0xFFD97706)),
                    SizedBox(width: 6),
                    Text(
                      'Student Comments',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: const Border(
                      left: BorderSide(color: Color(0xFFD97706), width: 3.5),
                      top: BorderSide(color: Color(0xFFE2E8F0)),
                      right: BorderSide(color: Color(0xFFE2E8F0)),
                      bottom: BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  child: Text(
                    f['comments']?.toString().trim().isNotEmpty == true
                        ? f['comments'].toString()
                        : 'No written review or remarks provided.',
                    style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF1E293B)),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildModalRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    String? value,
    Widget? customValue,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 8),
        SizedBox(
          width: 105,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
        ),
        Expanded(
          child: customValue ??
              Text(
                value ?? '—',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
              ),
        ),
      ],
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

          // Feedback Data Table matching Image 2
          AdminCompactTable<Map<String, dynamic>>(
            title: 'Student Feedback & Ratings Oversight',
            subtitle: 'Complete list of student-submitted consultation ratings, satisfaction levels, and written remarks',
            icon: Icons.rate_review_rounded,
            isLoading: adminProv.isLoadingFeedback,
            errorMessage: adminProv.feedbackError,
            onRefresh: _loadFeedback,
            searchController: _searchController,
            searchHint: 'Search remarks, student, lecturer...',
            onSearchChanged: _onSearchChanged,
            emptyTitle: _isFiltered ? 'No feedback found' : 'No feedback submitted yet',
            emptySubtitle: _isFiltered
                ? 'Try adjusting your search terms or star rating filter.'
                : 'Feedback and ratings will appear here once students and lecturers complete consultations.',
            emptyIcon: Icons.rate_review_outlined,
            emptyAction: _isFiltered
                ? OutlinedButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.clear_all_rounded, size: 16),
                    label: const Text('Clear Filters'),
                  )
                : null,
            filterDropdowns: [
              AdminTableDropdownFilter(
                label: 'Rating',
                icon: Icons.star_rounded,
                value: _selectedRating,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('Rating: All')),
                  DropdownMenuItem(value: '5', child: Text('5 Stars ★★★★★')),
                  DropdownMenuItem(value: '4', child: Text('4 Stars ★★★★☆')),
                  DropdownMenuItem(value: '3', child: Text('3 Stars ★★★☆☆')),
                  DropdownMenuItem(value: '2', child: Text('2 Stars ★★☆☆☆')),
                  DropdownMenuItem(value: '1', child: Text('1 Star ★☆☆☆☆')),
                ],
                onChanged: (val) {
                  setState(() => _selectedRating = val ?? 'ALL');
                  _loadFeedback();
                },
              ),
            ],
            columns: const [
              AdminTableColumn(title: 'Consultation', flex: 4, showSort: true),
              AdminTableColumn(title: 'Student', flex: 3, showSort: true),
              AdminTableColumn(title: 'Lecturer', flex: 3, showSort: true),
              AdminTableColumn(title: 'Rating', fixedWidth: 120, showSort: true),
              AdminTableColumn(title: 'Submitted Date', fixedWidth: 130, showSort: true),
              AdminTableColumn(title: 'Action', fixedWidth: 60, alignment: Alignment.centerRight, showSort: false),
            ],
            sortColumnTitle: _sortColumn,
            sortAscending: _sortAscending,
            onSort: (col, asc) {
              setState(() {
                _sortColumn = col;
                _sortAscending = asc;
              });
            },
            items: () {
              final sorted = List<Map<String, dynamic>>.from(feedbackList);
              sorted.sort((a, b) {
                int cmp = 0;
                switch (_sortColumn.toUpperCase()) {
                  case 'RATING':
                    final rA = (a['rating'] is num) ? (a['rating'] as num).toInt() : int.tryParse(a['rating']?.toString() ?? '0') ?? 0;
                    final rB = (b['rating'] is num) ? (b['rating'] as num).toInt() : int.tryParse(b['rating']?.toString() ?? '0') ?? 0;
                    cmp = rA.compareTo(rB);
                    break;
                  case 'STUDENT':
                    cmp = (a['student_name'] ?? '').toString().toLowerCase().compareTo((b['student_name'] ?? '').toString().toLowerCase());
                    break;
                  case 'LECTURER':
                    cmp = (a['lecturer_name'] ?? '').toString().toLowerCase().compareTo((b['lecturer_name'] ?? '').toString().toLowerCase());
                    break;
                  case 'CONSULTATION':
                    cmp = (a['consultation_title'] ?? '').toString().toLowerCase().compareTo((b['consultation_title'] ?? '').toString().toLowerCase());
                    break;
                  case 'SUBMITTED DATE':
                  default:
                    final dtA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
                    final dtB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
                    cmp = dtA.compareTo(dtB);
                    break;
                }
                return _sortAscending ? cmp : -cmp;
              });
              return sorted;
            }(),
            rowBuilder: (f, index) {
              final int rating = f['rating'] is num ? (f['rating'] as num).toInt() : int.tryParse(f['rating']?.toString() ?? '5') ?? 5;
              final formattedLecturer = NameFormatter.formatLecturerName(title: f['lecturer_title'], fullName: f['lecturer_name']);

              return [
                Text(
                  f['consultation_title'] ?? 'Consultation #${f['consultation_id']}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(f['student_name'] ?? 'Student', style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
                Text(formattedLecturer, style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155)), overflow: TextOverflow.ellipsis),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    5,
                    (i) => Icon(
                      Icons.star_rounded,
                      size: 15,
                      color: i < rating ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                    ),
                  ),
                ),
                Text(f['created_at']?.toString().substring(0, 10) ?? '—', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                Tooltip(
                  message: 'View Feedback Details',
                  child: InkWell(
                    onTap: () => _showFeedbackDetails(f),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Center(
                        child: Icon(Icons.visibility_outlined, size: 15, color: Color(0xFF2563EB)),
                      ),
                    ),
                  ),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
