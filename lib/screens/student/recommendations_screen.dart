import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/recommendation_models.dart';
import '../../models/profile_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/recommendation_provider.dart';
import '../../providers/profile_provider.dart';
import 'book_consultation_sheet.dart';
import 'student_profile_screen.dart';

class RecommendationsScreen extends StatefulWidget {
  final int? initialCategoryId;

  const RecommendationsScreen({super.key, this.initialCategoryId});

  @override
  State<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends State<RecommendationsScreen> {
  final _keywordsController = TextEditingController();
  final _scrollController = ScrollController();

  String _selectedFacultyCode = 'ALL';
  int? _selectedCategoryId;
  int? _selectedTopicId;
  DateTime? _selectedDate;
  String _timeRange = 'ANY'; // ANY, MORNING, AFTERNOON
  bool _hasSearched = false;
  String _activeMatchMode = 'TOPIC'; // 'TOPIC' or 'INTERESTS'
  String _keywordsText = ''; // tracks keyword input for button enable/disable

  bool get _canCalculate =>
      _selectedFacultyCode != 'ALL' ||
      _selectedCategoryId != null ||
      _selectedTopicId != null ||
      _keywordsText.trim().isNotEmpty ||
      _selectedDate != null ||
      _timeRange != 'ANY';

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
    _keywordsController.addListener(() {
      setState(() => _keywordsText = _keywordsController.text);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      final recProvider = Provider.of<RecommendationProvider>(context, listen: false);
      profileProvider.fetchCategories();
      profileProvider.fetchStudentProfile();
      recProvider.fetchWeights();

      // Auto-trigger search if category passed
      if (_selectedCategoryId != null) {
        _triggerSearch(mode: 'TOPIC');
      }
    });
  }

  @override
  void dispose() {
    _keywordsController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _triggerSearch({String mode = 'TOPIC'}) {
    final recProvider = Provider.of<RecommendationProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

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
      topicId: _selectedTopicId,
      facultyCode: _selectedFacultyCode == 'ALL' ? null : _selectedFacultyCode,
      description: _keywordsController.text.trim(),
      preferredDate: _selectedDate != null ? DateFormat('yyyy-MM-dd').format(_selectedDate!) : null,
      preferredTimeStart: startTime,
      preferredTimeEnd: endTime,
      mode: mode,
      studentUserId: authProvider.currentUser?.id,
    );

    setState(() {
      _hasSearched = true;
      _activeMatchMode = mode;
    });
    recProvider.fetchRecommendations(req);
  }

  Future<void> _triggerInterestsSearch() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    final recProvider = Provider.of<RecommendationProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    // Always fetch latest saved profile from server so recent interest edits take effect immediately
    await profileProvider.fetchStudentProfile();
    if (!mounted) return;

    final profile = profileProvider.studentProfile;
    final interestsStr = profile?.academicInterests ?? '';
    final interestsList = interestsStr
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (interestsList.isEmpty) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      final controller = messenger.showSnackBar(
        SnackBar(
          content: const Text('No academic interests saved in your profile yet. Add your interests in Profile to get recommendations.'),
          backgroundColor: const Color(0xFFD97706),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Go to Profile',
            textColor: Colors.white,
            onPressed: () {
              messenger.hideCurrentSnackBar();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudentProfileScreen()),
              );
            },
          ),
        ),
      );
      Future.delayed(const Duration(seconds: 4), () {
        try {
          controller.close();
        } catch (_) {}
      });
      return;
    }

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
      categoryId: null,
      description: null,
      preferredDate: _selectedDate != null ? DateFormat('yyyy-MM-dd').format(_selectedDate!) : null,
      preferredTimeStart: startTime,
      preferredTimeEnd: endTime,
      mode: 'INTERESTS',
      studentUserId: authProvider.currentUser?.id,
    );

    setState(() {
      _hasSearched = true;
      _activeMatchMode = 'INTERESTS';
    });
    await recProvider.fetchRecommendations(req);
  }

  void _openBookingSheet(LecturerRecommendationModel rec) {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    int? effectiveCategoryId = _selectedCategoryId;
    String? effectiveCategoryName;
    String? selectedTopicName;

    // Resolve topic name & fallback category from selected topic if category wasn't explicitly picked
    if (_selectedTopicId != null) {
      for (final cat in profileProvider.categories) {
        for (final t in cat.topics) {
          if (t.id == _selectedTopicId) {
            selectedTopicName = t.topicName.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
            effectiveCategoryId ??= cat.id;
            effectiveCategoryName ??= cat.name;
            break;
          }
        }
        if (selectedTopicName != null) break;
      }
    }

    if (effectiveCategoryId != null && effectiveCategoryName == null) {
      try {
        effectiveCategoryName = profileProvider.categories
            .firstWhere((c) => c.id == effectiveCategoryId)
            .name;
      } catch (_) {}
    }

    final typedKeywords = _keywordsController.text.trim();
    final effectiveTopic = typedKeywords.isNotEmpty ? typedKeywords : selectedTopicName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookConsultationSheet(
        lecturer: rec.toDiscoveryModel(),
        initialDate: _selectedDate,
        initialTimeRange: _timeRange,
        initialFacultyCode: _selectedFacultyCode == 'ALL' ? null : _selectedFacultyCode,
        initialCategoryId: effectiveCategoryId,
        initialCategoryName: effectiveCategoryName,
        initialTopic: effectiveTopic,
      ),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85.0) return AppColors.success;
    if (score >= 70.0) return AppColors.primary;
    if (score >= 50.0) return AppColors.warning;
    return AppColors.textSecondary;
  }

  Widget _buildCompactMetric(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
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
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Original Criteria Card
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

                    // 1. Multi-Faculty Academic Taxonomy Dropdowns
                    const Text('1. Academic Faculty / Center', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _selectedFacultyCode,
                      isExpanded: true,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      items: const [
                        DropdownMenuItem(value: 'ALL', child: Text('All Faculties / Interdisciplinary')),
                        DropdownMenuItem(value: 'FOCS', child: Text('FOCS — Computing & Information Tech')),
                        DropdownMenuItem(value: 'FAFB', child: Text('FAFB — Accountancy, Finance & Business')),
                        DropdownMenuItem(value: 'FOET', child: Text('FOET — Engineering & Technology')),
                        DropdownMenuItem(value: 'FOAS', child: Text('FOAS — Applied Sciences')),
                        DropdownMenuItem(value: 'FOBE', child: Text('FOBE — Built Environment')),
                        DropdownMenuItem(value: 'FCCI', child: Text('FCCI — Communication & Creative Industries')),
                        DropdownMenuItem(value: 'FSSH', child: Text('FSSH — Social Science & Humanities')),
                        DropdownMenuItem(value: 'CPUS', child: Text('CPUS — Centre for Pre-University Studies')),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedFacultyCode = val ?? 'ALL';
                          _selectedCategoryId = null;
                          _selectedTopicId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),

                    const Text('2. Consultation Category / Field', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    Builder(builder: (ctx) {
                      final filteredCategories = _selectedFacultyCode == 'ALL'
                          ? categories
                          : categories.where((c) => c.facultyCode == _selectedFacultyCode || c.facultyCode == 'GENERAL').toList();
                      return DropdownButtonFormField<int?>(
                        value: _selectedCategoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                        hint: const Text('Select category (optional)...'),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('All Categories')),
                          ...filteredCategories.map((cat) {
                            return DropdownMenuItem<int?>(
                              value: cat.id,
                              child: Text(cat.name, overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (val) {
                          setState(() {
                            _selectedCategoryId = val;
                            _selectedTopicId = null;
                          });
                        },
                      );
                    }),
                    const SizedBox(height: 12),

                    const Text('3. Specific Topic / Skill (Optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    Builder(builder: (ctx) {
                      List<TopicModel> availableTopics = [];
                      if (_selectedCategoryId != null) {
                        final matched = categories.where((c) => c.id == _selectedCategoryId);
                        if (matched.isNotEmpty) {
                          availableTopics = matched.first.topics;
                        }
                      } else if (_selectedFacultyCode != 'ALL') {
                        availableTopics = categories
                            .where((c) => c.facultyCode == _selectedFacultyCode)
                            .expand((c) => c.topics)
                            .toList();
                      }
                      return DropdownButtonFormField<int?>(
                        value: _selectedTopicId,
                        isExpanded: true,
                        itemHeight: null,
                        menuMaxHeight: 300,
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                        hint: Text(availableTopics.isEmpty ? 'Select category above first to pick topic' : 'All Topics in Category'),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('All Topics (Broad Match)')),
                          ...availableTopics.map((topic) {
                            final cleanName = topic.topicName.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
                            return DropdownMenuItem<int?>(
                              value: topic.id,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  cleanName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: true,
                                  style: const TextStyle(fontSize: 13, height: 1.25),
                                ),
                              ),
                            );
                          }),
                        ],
                        onChanged: availableTopics.isEmpty ? null : (val) => setState(() => _selectedTopicId = val),
                      );
                    }),
                    const SizedBox(height: 12),

                    // 2. Keywords / Description
                    const Text('4. Consultation Keywords / Context (Optional)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _keywordsController,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Flutter Mobile Architecture, MySQL Normalization, FYP Defense',
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. Preferred Date
                    const Text('5. Preferred Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                    const Text('6. Preferred Time Window', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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

                    // Search Buttons: 2 Distinct Matching Modes
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: recProvider.isLoading || !_canCalculate
                            ? null
                            : () => _triggerSearch(mode: 'TOPIC'),
                        icon: const Icon(Icons.calculate_outlined),
                        label: recProvider.isLoading && _activeMatchMode == 'TOPIC'
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Calculate Best Lecturer Matches'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: recProvider.isLoading ? null : _triggerInterestsSearch,
                        icon: const Icon(Icons.auto_awesome, color: Color(0xFF2563EB), size: 18),
                        label: recProvider.isLoading && _activeMatchMode == 'INTERESTS'
                            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Recommended for Your Interests'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2563EB),
                          side: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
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

            // Recommendation Results List (preserves scroll position without jumping to top)
            if (recProvider.isLoading && recommendations.isEmpty)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (recProvider.errorMessage != null && !recProvider.isLoading)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Unable to calculate recommendations. Please try again.',
                        style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
                      ),
                    ),
                  ],
                ),
              )
            else if (_hasSearched && !recProvider.isLoading && recommendations.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No suitable lecturers matched the given criteria.', style: TextStyle(color: AppColors.textSecondary)),
                ),
              )
            else if (recommendations.isNotEmpty) ...[
              if (recProvider.isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 3),
                ),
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

              if (_activeMatchMode == 'INTERESTS' && (profileProvider.studentProfile?.academicInterests ?? '').trim().isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, size: 18, color: Color(0xFF2563EB)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Matching based on your Profile Academic Interests: ${(profileProvider.studentProfile?.academicInterests ?? '').trim()}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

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
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: rank == 1 ? AppColors.primary : AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '#$rank',
                                style: TextStyle(
                                  color: rank == 1 ? Colors.white : AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rec.fullName,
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
                                        rec.totalReviews > 0
                                            ? '${rec.averageRating.toStringAsFixed(1)} Stars (${rec.totalReviews} reviews)'
                                            : 'Not rated (0 reviews)',
                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFFB45309)),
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
                                    'Match',
                                    style: TextStyle(color: scoreColor, fontSize: 9.5, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Compact Indicators: Expertise % | Availability % | Rating % (Clean, No pts)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildCompactMetric('Expertise', '${bd.expertiseScore.toStringAsFixed(0)}%', AppColors.primary),
                              Container(width: 1, height: 16, color: const Color(0xFFCBD5E1)),
                              _buildCompactMetric('Availability', '${bd.availabilityScore.toStringAsFixed(0)}%', AppColors.success),
                              Container(width: 1, height: 16, color: const Color(0xFFCBD5E1)),
                              _buildCompactMetric('Rating', '${bd.ratingScore.toStringAsFixed(0)}%', const Color(0xFFD97706)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Short Match Reasons (Up to 2 concise bullets)
                        if (rec.matchReasons.isNotEmpty) ...[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: rec.matchReasons.take(2).map((reason) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(top: 2),
                                      child: Icon(Icons.check_circle_outline, size: 14, color: AppColors.success),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        reason,
                                        softWrap: true,
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569), height: 1.3),
                                      ),
                                    ),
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
                            label: const Text('Book Consultation'),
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
}
