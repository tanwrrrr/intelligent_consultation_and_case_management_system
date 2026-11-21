import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/profile_provider.dart';
import 'book_consultation_sheet.dart';

class LecturerDiscoveryScreen extends StatefulWidget {
  const LecturerDiscoveryScreen({super.key});

  @override
  State<LecturerDiscoveryScreen> createState() => _LecturerDiscoveryScreenState();
}

class _LecturerDiscoveryScreenState extends State<LecturerDiscoveryScreen> {
  final _searchController = TextEditingController();
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  void _loadData() {
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    profileProvider.fetchCategories();
    consultationProvider.fetchLecturers(
      categoryId: _selectedCategoryId,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openBookingSheet(LecturerDiscoveryModel lecturer) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookConsultationSheet(lecturer: lecturer),
    );
  }

  @override
  Widget build(BuildContext context) {
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final lecturers = consultationProvider.lecturers;
    final categories = profileProvider.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find & Book Lecturer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search lecturer by name, department, expertise...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _loadData,
                    ),
                  ),
                  onSubmitted: (_) => _loadData(),
                ),
                const SizedBox(height: 10),

                // Category Chips List
                if (categories.isNotEmpty)
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('All Topics'),
                            selected: _selectedCategoryId == null,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedCategoryId = null);
                                _loadData();
                              }
                            },
                          ),
                        ),
                        ...categories.map((cat) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(cat.name),
                              selected: _selectedCategoryId == cat.id,
                              onSelected: (selected) {
                                setState(() => _selectedCategoryId = selected ? cat.id : null);
                                _loadData();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Lecturer Cards List
          Expanded(
            child: consultationProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : lecturers.isEmpty
                    ? const Center(
                        child: Text(
                          'No lecturers found matching criteria.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: lecturers.length,
                        itemBuilder: (context, idx) {
                          final lecturer = lecturers[idx];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Top Row: Avatar, Name, Rating
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 28,
                                        backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.15),
                                        child: const Icon(Icons.person, size: 30, color: AppColors.roleLecturer),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              NameFormatter.formatLecturerName(title: lecturer.title, fullName: lecturer.fullName),
                                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              lecturer.department,
                                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(Icons.room, size: 14, color: AppColors.textMuted),
                                                const SizedBox(width: 4),
                                                Text(
                                                  lecturer.officeLocation,
                                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: lecturer.totalReviews > 0
                                              ? [
                                                  const Icon(Icons.star, color: Colors.amber, size: 16),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    lecturer.averageRating.toStringAsFixed(1),
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFFB45309)),
                                                  ),
                                                ]
                                              : [
                                                  const Icon(Icons.star_border, color: Color(0xFF64748B), size: 16),
                                                  const SizedBox(width: 4),
                                                  const Text(
                                                    'Not rated',
                                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF64748B)),
                                                  ),
                                                ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Bio
                                  if (lecturer.biography != null && lecturer.biography!.isNotEmpty) ...[
                                    Text(
                                      lecturer.biography!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 12),
                                  ],

                                  // Expertise Tags
                                  if (lecturer.expertise.isNotEmpty) ...[
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: lecturer.expertise.take(4).map((exp) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            exp.expertiseName,
                                            style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w500),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // Action Button
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: () => _openBookingSheet(lecturer),
                                      icon: const Icon(Icons.calendar_today, size: 16),
                                      label: const Text('View Slots & Request Consultation'),
                                    ),
                                  ),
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
