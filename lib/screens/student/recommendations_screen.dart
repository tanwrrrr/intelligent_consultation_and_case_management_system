import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/recommendation_models.dart';
import '../../providers/recommendation_provider.dart';
import '../../providers/profile_provider.dart';
import 'book_consultation_sheet.dart';

class RecommendationsScreen extends StatefulWidget {
  final int? initialCategoryId;

  const RecommendationsScreen({super.key, this.initialCategoryId});

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  final _keywordsController = TextEditingController();

  int? _selectedCategoryId;
  DateTime? _selectedDate;
  String _timeRange = 'ANY'; // ANY, MORNING, AFTERNOON
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      final recProvider = Provider.of<RecommendationProvider>(context, listen: false);
      profileProvider.fetchCategories();
      recProvider.fetchWeights();

      // Auto-trigger search if category passed
      if (_selectedCategoryId != null) {
        _triggerSearch();
      }
    });
  }

  @override
  void dispose() {
    _keywordsController.dispose();
    super.dispose();
  }

  void _triggerSearch() {
    final recProvider = Provider.of<RecommendationProvider>(context, listen: false);

    String? startTime;
    String? endTime;
    if (_timeRange == 'MORNING') {
      startTime = '09:00:00';
      endTime = '12:00:00';
    } else if (_timeRange == 'AFTERNOON') {
      startTime = '13:00:00';
      endTime = '17:00:00';
    }

    final req = RecommendationRequestModel(
      categoryId: _selectedCategoryId,
      description: _keywordsController.text.trim(),
      preferredDate: _selectedDate != null ? DateFormat('yyyy-MM-dd').format(_selectedDate!) : null,
      preferredTimeStart: startTime,
      preferredTimeEnd: endTime,
    );

    setState(() => _hasSearched = true);
    recProvider.fetchRecommendations(req);
  }

  void _openBookingSheet(LecturerRecommendationModel rec) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookConsultationSheet(lecturer: rec.toDiscoveryModel()),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85.0) return AppColors.success;
    if (score >= 70.0) return AppColors.primary;
    if (score >= 50.0) return AppColors.warning;
    return AppColors.textSecondary;
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final recProvider = Provider.of<RecommendationProvider>(context);
    final categories = profileProvider.categories;
    final recommendations = recProvider.recommendations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Lecturer Recommendation'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Criteria Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.auto_awesome, color: AppColors.primary),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Recommendation Criteria', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              Text('Rule-based weighted multi-criteria matching', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // 1. Topic / Category
                    const Text('1. Consultation Topic / Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedCategoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      hint: const Text('Select a category (optional)...'),
                      items: [
                        const DropdownMenuItem<int>(value: null, child: Text('All Categories')),
                        ...categories.map((cat) {
                          return DropdownMenuItem<int>(
                            value: cat.id,
                            child: Text(cat.name, overflow: TextOverflow.ellipsis),
                          );
                        }),
                      ],
                      onChanged: (val) => setState(() => _selectedCategoryId = val),
                    ),
                    const SizedBox(height: 12),

                    // 2. Keywords / Description
                    const Text('2. Consultation Keywords / Question Context', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _keywordsController,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Flutter Mobile Architecture, MySQL Normalization, FYP Defense',
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. Preferred Date
                    const Text('3. Preferred Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate ?? DateTime.now().add(const Duration(days: 1)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 60)),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.cardBorder),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              _selectedDate != null
                                  ? DateFormat('EEEE, d MMM yyyy').format(_selectedDate!)
                                  : 'Any / Flexible Date',
                              style: TextStyle(
                                color: _selectedDate != null ? AppColors.textPrimary : AppColors.textMuted,
                                fontWeight: _selectedDate != null ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            const Spacer(),
                            if (_selectedDate != null)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () => setState(() => _selectedDate = null),
                              )
                            else
                              const Text('Select', style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4. Preferred Time Window
                    const Text('4. Preferred Time Window', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'ANY', label: Text('Flexible / Any')),
                        ButtonSegment(value: 'MORNING', label: Text('Morning (9-12)')),
                        ButtonSegment(value: 'AFTERNOON', label: Text('Afternoon (1-5)')),
                      ],
                      selected: {_timeRange},
                      onSelectionChanged: (s) => setState(() => _timeRange = s.first),
                    ),
                    const SizedBox(height: 16),

                    // Search Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: recProvider.isLoading ? null : _triggerSearch,
                        icon: const Icon(Icons.calculate_outlined),
                        label: recProvider.isLoading
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Calculate Best Lecturer Matches'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Formula Info Callout
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.functions, color: AppColors.primary, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Score Formula: (50% × Expertise Match) + (30% × Schedule Availability) + (20% × Student Rating)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Recommendation Results List
            if (recProvider.isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (_hasSearched && recommendations.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No suitable lecturers matched the given criteria.', style: TextStyle(color: AppColors.textSecondary)),
                ),
              )
            else if (recommendations.isNotEmpty) ...[
              Row(
                children: [
                  const Text('Ranked Recommendations', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text(
                    '${recommendations.length} Match${recommendations.length != 1 ? 'es' : ''}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              ...recommendations.asMap().entries.map((entry) {
                final rank = entry.key + 1;
                final rec = entry.value;
                final scoreColor = _getScoreColor(rec.finalScore);
                final bd = rec.scoreBreakdown;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: rank == 1 ? AppColors.primary : AppColors.cardBorder,
                      width: rank == 1 ? 1.5 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Row: Rank, Avatar, Name, Final Score Gauge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: rank == 1 ? AppColors.primary : AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '#$rank',
                                  style: TextStyle(
                                    color: rank == 1 ? Colors.white : AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rec.title} ${rec.fullName}',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    rec.department,
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(Icons.star, color: Colors.amber, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${rec.averageRating.toStringAsFixed(1)} ★ (${rec.totalReviews} reviews)',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: scoreColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${rec.finalScore.toStringAsFixed(1)}%',
                                    style: TextStyle(color: scoreColor, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  Text(
                                    'Match Score',
                                    style: TextStyle(color: scoreColor, fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1),
                        const SizedBox(height: 12),

                        // Score Breakdown Bars
                        const Text('Score Breakdown:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        const SizedBox(height: 8),

                        _buildScoreBar('Expertise Match (50%)', bd.expertiseScore, AppColors.primary),
                        const SizedBox(height: 6),
                        _buildScoreBar('Schedule Availability (30%)', bd.availabilityScore, AppColors.success),
                        const SizedBox(height: 6),
                        _buildScoreBar('Student Rating (20%)', bd.ratingScore, Colors.amber),
                        const SizedBox(height: 12),

                        // Match Reasons Chips
                        if (rec.matchReasons.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: rec.matchReasons.map((reason) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.cardBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle, size: 12, color: AppColors.success),
                                    const SizedBox(width: 4),
                                    Text(reason, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Book Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: rank == 1 ? AppColors.primary : AppColors.primaryLight,
                              foregroundColor: rank == 1 ? Colors.white : AppColors.primary,
                            ),
                            onPressed: () => _openBookingSheet(rec),
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(rank == 1 ? 'Book Top Match Now' : 'Select & Book Consultation'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScoreBar(String label, double score, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            Text('${score.toStringAsFixed(1)}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: score / 100.0,
            minHeight: 5,
            backgroundColor: AppColors.cardBorder,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
