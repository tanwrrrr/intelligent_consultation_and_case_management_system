import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/analytics_models.dart';
import '../../providers/analytics_provider.dart';

class AdminMonitoringScreen extends StatefulWidget {
  const AdminMonitoringScreen({super.key});

  @override
  State<AdminMonitoringScreen> createState() => _AdminMonitoringScreenState();
}

class _AdminMonitoringScreenState extends State<AdminMonitoringScreen> {
  String _sortBy = 'total'; // total | rating | cases
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prov = Provider.of<AnalyticsProvider>(context, listen: false);
      if (prov.lecturerWorkload.isEmpty) {
        prov.refreshLecturerWorkload();
      }
    });
  }

  List<LecturerWorkloadModel> _getSorted(List<LecturerWorkloadModel> list) {
    var filtered = list
        .where((l) =>
            l.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            l.department.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();

    switch (_sortBy) {
      case 'rating':
        filtered.sort((a, b) => b.avgRating.compareTo(a.avgRating));
      case 'cases':
        filtered.sort((a, b) => b.activeCases.compareTo(a.activeCases));
      default: // total
        filtered.sort(
            (a, b) => b.totalConsultations.compareTo(a.totalConsultations));
    }
    return filtered;
  }

  Color _completionColor(double pct) {
    if (pct >= 70) return AppColors.success;
    if (pct >= 40) return AppColors.warning;
    return AppColors.error;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AnalyticsProvider>(context);
    final list = _getSorted(provider.lecturerWorkload);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.monitor_heart_rounded, color: AppColors.roleAdmin),
            SizedBox(width: 8),
            Text('Consultation Monitoring'),
          ],
        ),
        actions: [
          // Sort dropdown
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Sort by',
            initialValue: _sortBy,
            onSelected: (v) => setState(() => _sortBy = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'total', child: Text('By Total Consultations')),
              PopupMenuItem(value: 'rating', child: Text('By Rating')),
              PopupMenuItem(value: 'cases', child: Text('By Active Cases')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => provider.refreshLecturerWorkload(),
          ),
        ],
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Search bar
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search lecturers or department…',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: AppColors.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),

                // Summary pills
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _pill('${provider.lecturerWorkload.length} Lecturers',
                          Icons.person_rounded, AppColors.roleLecturer),
                      const SizedBox(width: 8),
                      _pill(
                          '${provider.lecturerWorkload.fold(0, (s, l) => s + l.activeCases)} Active Cases',
                          Icons.folder_open_rounded,
                          AppColors.warning),
                      const SizedBox(width: 8),
                      _pill(
                          '${provider.lecturerWorkload.fold(0, (s, l) => s + l.totalConsultations)} Sessions',
                          Icons.event_note_rounded,
                          AppColors.info),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Lecturer cards
                Expanded(
                  child: list.isEmpty
                      ? const Center(child: Text('No lecturers found'))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          itemCount: list.length,
                          itemBuilder: (context, index) =>
                              _buildLecturerCard(list[index]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _pill(String label, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: color),
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLecturerCard(LecturerWorkloadModel l) {
    final completionColor = _completionColor(l.completionRatePct);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor:
                      AppColors.roleLecturer.withValues(alpha: 0.12),
                  child: Text(
                    l.name.isNotEmpty ? l.name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.roleLecturer),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                      Text('${l.position} • ${l.department}',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                // Rating badge
                if (l.reviewCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 13, color: Color(0xFFEAB308)),
                        const SizedBox(width: 3),
                        Text(
                          l.avgRating.toStringAsFixed(1),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFF92400E)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Metrics grid
            Row(
              children: [
                _metricCol('Sessions', l.totalConsultations.toString(),
                    Icons.event_note_outlined, AppColors.info),
                _vertDivider(),
                _metricCol('Completed', l.completed.toString(),
                    Icons.check_circle_outline, AppColors.success),
                _vertDivider(),
                _metricCol('Pending', l.pending.toString(),
                    Icons.hourglass_empty_rounded, AppColors.warning),
                _vertDivider(),
                _metricCol('Active Cases', l.activeCases.toString(),
                    Icons.folder_open_outlined, AppColors.accent),
              ],
            ),

            const SizedBox(height: 12),

            // Completion rate progress bar
            Row(
              children: [
                const Text('Completion',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: l.completionRatePct / 100,
                      backgroundColor: AppColors.cardBorder,
                      color: completionColor,
                      minHeight: 8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${l.completionRatePct.toStringAsFixed(0)}%',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: completionColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCol(
      String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 14)),
          Text(label,
              style: const TextStyle(
                  fontSize: 9, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _vertDivider() {
    return Container(
      width: 1,
      height: 36,
      color: AppColors.cardBorder,
    );
  }
}
