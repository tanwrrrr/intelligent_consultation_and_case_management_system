import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/csv_export_helper.dart';
import '../../core/utils/file_download_helper.dart';
import '../../core/utils/name_formatter.dart';
import '../../models/analytics_models.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_dropdown.dart';
import 'components/admin_kpi_card.dart';
import 'components/admin_toast.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  String _selectedDateRange = 'ALL';
  String _workloadSearch = '';
  String _workloadSortBy = 'sessions_desc';
  String _workloadSortColumn = 'Total Sessions';
  bool _workloadSortAscending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final analytics = Provider.of<AnalyticsProvider>(context, listen: false);
      if (analytics.adminSummary == null) {
        _loadData();
      }
    });
  }

  void _loadData() {
    Provider.of<AnalyticsProvider>(context, listen: false).fetchAll();
    Provider.of<AdminProvider>(context, listen: false).fetchConsultations();
    Provider.of<AdminProvider>(context, listen: false).fetchCases();
    Provider.of<AdminProvider>(context, listen: false).fetchFeedback();
  }

  // --- Safe Helpers ---
  static int _safePercent(num? value, num? total) {
    if (value == null || total == null || total <= 0 || !value.isFinite || !total.isFinite) {
      return 0;
    }
    final raw = (value / total) * 100;
    if (!raw.isFinite) return 0;
    return raw.clamp(0.0, 100.0).round();
  }

  static String _safePercentString(num? value, num? total) {
    return '${_safePercent(value, total)}%';
  }

  // Universal Excel (.xlsx) export helper with auto-fit columns and styled headers
  Future<void> _exportExcelReport({
    required String reportType,
    required String filename,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    try {
      final authProv = Provider.of<AuthProvider>(context, listen: false);
      final bytes = await authProv.apiClient.postBytes(
        ApiConstants.analyticsExportExcel,
        body: {
          'report_type': reportType,
          'filename': filename,
          'headers': headers,
          'rows': rows,
        },
      );

      triggerFileDownload(
        bytes,
        filename,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );

      if (mounted) {
        _showExportSuccess('$reportType report exported as Excel successfully!');
      }
    } catch (e) {
      debugPrint('[Excel Export Error] Falling back to CSV: $e');
      // Graceful fallback to CSV if backend export endpoint fails
      CsvExportHelper.exportCsv(
        filename: filename.replaceAll('.xlsx', '.csv'),
        headers: headers,
        rows: rows,
      );
      if (mounted) {
        _showExportSuccess('$reportType report exported (CSV format).');
      }
    }
  }

  // 1. Export Consultations Report (.xlsx)
  void _exportConsultationsCsv() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final consultations = adminProv.consultations;

    final headers = [
      'Consultation ID',
      'Title',
      'Student Name',
      'Student ID',
      'Program',
      'Lecturer Name',
      'Department',
      'Category',
      'Date',
      'Start Time',
      'End Time',
      'Mode',
      'Status',
      'Attendance',
    ];

    final rows = consultations.map((c) {
      return [
        c['id'],
        c['title'] ?? '',
        c['student_name'] ?? '',
        c['student_id_number'] ?? '',
        c['program'] ?? '',
        c['lecturer_name'] ?? '',
        c['department'] ?? '',
        c['category_name'] ?? '',
        () { final d = c['consultation_date']; if (d == null) return ''; final s = d.toString(); return s.length >= 10 ? s.substring(0, 10) : s; }(),
        c['start_time'] ?? '',
        c['end_time'] ?? '',
        c['mode'] ?? '',
        c['status'] ?? '',
        c['attendance_status'] ?? '',
      ];
    }).toList();

    final dateStr = DateTime.now().toString().substring(0, 10);
    _exportExcelReport(
      reportType: 'Consultations',
      filename: 'UniConsult_Consultations_Report_$dateStr.xlsx',
      headers: headers,
      rows: rows,
    );
  }

  // 2. Export Attendance Report (.xlsx)
  void _exportAttendanceCsv() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final consultations = adminProv.consultations;

    final headers = [
      'Consultation ID',
      'Student Name',
      'Student ID',
      'Lecturer Name',
      'Consultation Date',
      'Attendance Status',
      'Mode',
      'Booking Status',
    ];

    final rows = consultations.map((c) {
      return [
        c['id'],
        c['student_name'] ?? '',
        c['student_id_number'] ?? '',
        c['lecturer_name'] ?? '',
        () { final d = c['consultation_date']; if (d == null) return ''; final s = d.toString(); return s.length >= 10 ? s.substring(0, 10) : s; }(),
        c['attendance_status'] ?? 'NOT_RECORDED',
        c['mode'] ?? '',
        c['status'] ?? '',
      ];
    }).toList();

    final dateStr = DateTime.now().toString().substring(0, 10);
    _exportExcelReport(
      reportType: 'Attendance',
      filename: 'UniConsult_Attendance_Report_$dateStr.xlsx',
      headers: headers,
      rows: rows,
    );
  }

  // 3. Export Feedback Report (.xlsx)
  void _exportFeedbackCsv() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final feedback = adminProv.feedbackList;

    final headers = [
      'Feedback ID',
      'Consultation Title',
      'Student Name',
      'Lecturer Name',
      'Department',
      'Rating (1-5)',
      'Student Comments',
      'Submitted Date',
    ];

    final rows = feedback.map((f) {
      return [
        f['id'] ?? '',
        f['consultation_title'] ?? 'Session #${f['consultation_id']}',
        f['student_name'] ?? '',
        f['lecturer_name'] ?? '',
        f['department'] ?? '',
        f['rating'] ?? 5,
        f['comments'] ?? '',
        () { final d = f['created_at']; if (d == null) return ''; final s = d.toString(); return s.length >= 10 ? s.substring(0, 10) : s; }(),
      ];
    }).toList();

    final dateStr = DateTime.now().toString().substring(0, 10);
    _exportExcelReport(
      reportType: 'Feedback',
      filename: 'UniConsult_Feedback_Ratings_Report_$dateStr.xlsx',
      headers: headers,
      rows: rows,
    );
  }

  // 4. Export Cases Report (.xlsx)
  void _exportCasesCsv() {
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final cases = adminProv.cases;

    final headers = [
      'Case Number',
      'Case Title',
      'Student Name',
      'Lecturer Name',
      'Status',
      'Progress (%)',
      'Follow-up Count',
      'Resolution Summary',
      'Created Date',
    ];

    final rows = cases.map((c) {
      return [
        c['case_number'] ?? '',
        c['title'] ?? '',
        c['student_name'] ?? '',
        c['lecturer_name'] ?? '',
        c['status'] ?? '',
        '${c['progress_percentage'] ?? 0}%',
        c['followup_count'] ?? 0,
        c['resolution_summary'] ?? 'N/A',
        () { final d = c['created_at']; if (d == null) return ''; final s = d.toString(); return s.length >= 10 ? s.substring(0, 10) : s; }(),
      ];
    }).toList();

    final dateStr = DateTime.now().toString().substring(0, 10);
    _exportExcelReport(
      reportType: 'Cases',
      filename: 'UniConsult_Cases_Mentorship_Report_$dateStr.xlsx',
      headers: headers,
      rows: rows,
    );
  }

  // 5. Export Workload Report (.xlsx)
  void _exportWorkloadCsv() {
    final analytics = Provider.of<AnalyticsProvider>(context, listen: false);
    final lecturers = analytics.lecturerWorkload;

    final headers = [
      'Lecturer ID',
      'Lecturer Name',
      'Position / Title',
      'Department',
      'Total Consultations',
      'Completed Sessions',
      'Pending Requests',
      'Approved Sessions',
      'Active Cases',
      'Completion Rate (%)',
      'Average Rating',
      'Total Reviews',
    ];

    final rows = lecturers.map((l) {
      final compRate = l.completionRatePct.isFinite ? l.completionRatePct : 0.0;
      final avgR = l.avgRating.isFinite ? l.avgRating : 0.0;
      return [
        l.lecturerId,
        l.name,
        l.position,
        l.department,
        l.totalConsultations,
        l.completed,
        l.pending,
        l.approved,
        l.activeCases,
        '${compRate.toStringAsFixed(1)}%',
        avgR.toStringAsFixed(2),
        l.reviewCount,
      ];
    }).toList();

    final dateStr = DateTime.now().toString().substring(0, 10);
    _exportExcelReport(
      reportType: 'Workload',
      filename: 'UniConsult_Lecturer_Workload_Report_$dateStr.xlsx',
      headers: headers,
      rows: rows,
    );
  }

  void _showExportSuccess(String message) {
    AdminToast.showSuccess(context, message, title: 'Export Successful');
  }

  @override
  Widget build(BuildContext context) {
    final analytics = Provider.of<AnalyticsProvider>(context);
    final summary = analytics.adminSummary;
    final workload = analytics.lecturerWorkload;

    if (analytics.isLoading && summary == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(64),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (analytics.errorMessage != null && summary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: Color(0xFFEF4444)),
              const SizedBox(height: 16),
              const Text(
                'Failed to load analytics data',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 8),
              Text(
                analytics.errorMessage!,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => _loadData(),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter & Export Action Toolbar
          _buildToolbar(),
          const SizedBox(height: 24),

          // KPI Summary Cards
          _buildKpiSummary(summary),
          const SizedBox(height: 24),

          // Visual Analytics Row 1: Weekly Demand + Status Distribution
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _buildChartBox(
                  title: 'Weekly Consultation Demand & Execution',
                  subtitle: 'Volume of scheduled vs completed sessions',
                  child: _buildWeeklyBarChart(summary?.consultations.weeklyTrend ?? []),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 2,
                child: _buildChartBox(
                  title: 'Consultation Status Distribution',
                  subtitle: 'Overall booking completion breakdown',
                  child: _buildStatusPieChart(summary?.consultations),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Visual Analytics Row 2: Discipline Volume + Rating Breakdown
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _buildChartBox(
                  title: 'Academic Discipline Volume',
                  subtitle: 'Distribution of consultations by knowledge category',
                  child: _buildCategoryBarChart(summary?.consultations.categoryBreakdown ?? []),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 2,
                child: _buildChartBox(
                  title: 'Verified Rating Breakdown',
                  subtitle: 'Student satisfaction distribution (1-5 stars)',
                  child: _buildRatingBars(analytics.feedbackOverview),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Visual Analytics Row 3: Case Status + Attendance Overview
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: _buildChartBox(
                  title: 'Case Resolution & Mentorship Status',
                  subtitle: 'Open, in-progress, resolved, and closed cases',
                  child: _buildCaseStatusChart(summary?.cases),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 2,
                child: _buildChartBox(
                  title: 'Attendance Compliance Overview',
                  subtitle: 'Attended vs. recorded no-show sessions',
                  child: _buildAttendanceDonutChart(summary?.attendance.breakdown ?? []),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Lecturer Workload Table
          _buildWorkloadMonitoringTable(workload),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Date Range Filters
          Row(
            children: [
              const Icon(Icons.date_range_rounded, size: 18, color: Color(0xFF64748B)),
              const SizedBox(width: 10),
              const Text('Date Filter:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(width: 10),
              Wrap(
                spacing: 8,
                children: [
                  _buildDateFilterChip('ALL', 'All Time'),
                  _buildDateFilterChip('TODAY', 'Today'),
                  _buildDateFilterChip('7D', 'Last 7 Days'),
                  _buildDateFilterChip('30D', 'Last 30 Days'),
                  _buildDateFilterChip('MONTH', 'This Month'),
                ],
              ),
            ],
          ),

          // Export Menu Dropdown
          PopupMenuButton<String>(
            tooltip: 'Export Tabular Reports',
            offset: const Offset(0, 42),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            onSelected: (val) {
              if (val == 'consultations') {
                _exportConsultationsCsv();
              } else if (val == 'attendance') {
                _exportAttendanceCsv();
              } else if (val == 'feedback') {
                _exportFeedbackCsv();
              } else if (val == 'cases') {
                _exportCasesCsv();
              } else if (val == 'workload') {
                _exportWorkloadCsv();
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'consultations',
                child: Row(
                  children: [
                    Icon(Icons.event_note_rounded, size: 18, color: Color(0xFF2563EB)),
                    SizedBox(width: 10),
                    Text('Export Consultations (.xlsx)', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'attendance',
                child: Row(
                  children: [
                    Icon(Icons.how_to_reg_rounded, size: 18, color: Color(0xFF10B981)),
                    SizedBox(width: 10),
                    Text('Export Attendance & No-Shows (.xlsx)', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'feedback',
                child: Row(
                  children: [
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFF59E0B)),
                    SizedBox(width: 10),
                    Text('Export Feedback & Ratings (.xlsx)', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'cases',
                child: Row(
                  children: [
                    Icon(Icons.folder_shared_rounded, size: 18, color: Color(0xFF7C3AED)),
                    SizedBox(width: 10),
                    Text('Export Case Mentorship (.xlsx)', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'workload',
                child: Row(
                  children: [
                    Icon(Icons.badge_rounded, size: 18, color: Color(0xFF0D9488)),
                    SizedBox(width: 10),
                    Text('Export Lecturer Workload (.xlsx)', style: TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.download_rounded, size: 16, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Export Report', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_drop_down, size: 18, color: Colors.white),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilterChip(String key, String label) {
    final isSelected = _selectedDateRange == key;
    return InkWell(
      onTap: () {
        setState(() => _selectedDateRange = key);
        _loadData();
      },
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _buildKpiSummary(AdminSummaryModel? summary) {
    final c = summary?.consultations;
    final k = summary?.cases;
    final f = summary?.feedback;

    final total = c?.total ?? 0;
    final completed = c?.completed ?? 0;
    final rawCompRate = c?.completionRatePct ?? 0.0;
    final completionRate = rawCompRate.isFinite ? rawCompRate : 0.0;

    final rawAvgRating = f?.avgPlatformRating ?? 0.0;
    final avgRating = rawAvgRating.isFinite ? rawAvgRating : 0.0;

    final openCases = (k?.open ?? 0) + (k?.inProgress ?? 0);

    return Row(
      children: [
        Expanded(
          child: AdminKpiCard(
            title: 'Consultation Sessions',
            value: '$total',
            icon: Icons.event_note_rounded,
            color: const Color(0xFF2563EB),
            subtitle: '$completed Completed • ${c?.approved ?? 0} Approved',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminKpiCard(
            title: 'Completion Rate',
            value: '${completionRate.toStringAsFixed(1)}%',
            icon: Icons.check_circle_outline_rounded,
            color: const Color(0xFF10B981),
            subtitle: 'Attended session resolution',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminKpiCard(
            title: 'Attendance Rate',
            value: total > 0 ? '${_safePercent(completed, total)}%' : '0%',
            icon: Icons.how_to_reg_rounded,
            color: const Color(0xFF0EA5E9),
            subtitle: 'Compliance across campus',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminKpiCard(
            title: 'Active Case Load',
            value: '$openCases',
            icon: Icons.folder_open_rounded,
            color: const Color(0xFF8B5CF6),
            subtitle: '${k?.resolved ?? 0} Resolved Cases',
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AdminKpiCard(
            title: 'Average Rating',
            value: avgRating > 0 ? '${avgRating.toStringAsFixed(2)} ★' : '0.00 ★',
            icon: Icons.star_rounded,
            color: const Color(0xFFF59E0B),
            subtitle: 'From verified reviews',
          ),
        ),
      ],
    );
  }

  Widget _buildChartBox({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 20),
          SizedBox(height: 220, child: child),
        ],
      ),
    );
  }

  Widget _buildWeeklyBarChart(List<ChartEntry> weeklyTrends) {
    final validTrends = weeklyTrends.where((e) => e.value.isFinite).toList();
    if (validTrends.isEmpty || validTrends.every((e) => e.value <= 0)) {
      return const Center(
        child: Text('No weekly trend data available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    double maxVal = 0.0;
    for (final item in validTrends) {
      if (item.value > maxVal) maxVal = item.value;
    }
    final double maxY = maxVal > 0 ? (maxVal * 1.25).ceilToDouble() : 6.0;

    final barGroups = <BarChartGroupData>[];
    for (int i = 0; i < validTrends.length; i++) {
      final item = validTrends[i];
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: item.value.clamp(0.0, maxY),
              color: const Color(0xFF2563EB),
              width: 22,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            ),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        titlesData: FlTitlesData(
          show: true,
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx >= 0 && idx < validTrends.length) {
                  final label = validTrends[idx].label;
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      label.length > 6 ? label.substring(label.length - 5) : label,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: (maxY / 4).clamp(1.0, 20.0),
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFF1F5F9), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        barGroups: barGroups,
      ),
    );
  }

  Widget _buildStatusPieChart(ConsultationStats? stats) {
    if (stats == null) {
      return const Center(child: Text('No consultation data available', style: TextStyle(color: Color(0xFF94A3B8))));
    }

    final double completed = stats.completed > 0 ? stats.completed.toDouble() : 0.0;
    final double approved = stats.approved > 0 ? stats.approved.toDouble() : 0.0;
    final double pending = stats.pending > 0 ? stats.pending.toDouble() : 0.0;
    final double cancelled = stats.cancelled > 0 ? stats.cancelled.toDouble() : 0.0;
    final double rejected = stats.rejected > 0 ? stats.rejected.toDouble() : 0.0;

    final double total = completed + approved + pending + cancelled + rejected;

    if (total <= 0 || !total.isFinite) {
      return const Center(
        child: Text('No consultation data available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    final sections = <PieChartSectionData>[];

    if (completed > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF10B981),
          value: completed,
          title: _safePercentString(completed, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (approved > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF2563EB),
          value: approved,
          title: _safePercentString(approved, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (pending > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFFF59E0B),
          value: pending,
          title: _safePercentString(pending, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (cancelled > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFFEF4444),
          value: cancelled,
          title: _safePercentString(cancelled, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (rejected > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF64748B),
          value: rejected,
          title: _safePercentString(rejected, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('No consultation data available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 36,
              sections: sections,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (completed > 0) ...[
                _buildLegend(const Color(0xFF10B981), 'Completed (${completed.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (approved > 0) ...[
                _buildLegend(const Color(0xFF2563EB), 'Approved (${approved.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (pending > 0) ...[
                _buildLegend(const Color(0xFFF59E0B), 'Pending (${pending.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (cancelled > 0) ...[
                _buildLegend(const Color(0xFFEF4444), 'Cancelled (${cancelled.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (rejected > 0) ...[
                _buildLegend(const Color(0xFF64748B), 'Rejected (${rejected.toInt()})'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBarChart(List<ChartEntry> categories) {
    final valid = categories.where((e) => e.value.isFinite && e.value > 0).toList();
    if (valid.isEmpty) {
      return const Center(
        child: Text('No category breakdown available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    double maxVal = 0.0;
    for (final item in valid) {
      if (item.value > maxVal) maxVal = item.value;
    }
    final double maxY = maxVal > 0 ? (maxVal * 1.25).ceilToDouble() : 6.0;

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx >= 0 && idx < valid.length) {
                  final name = valid[idx].label;
                  final shortName = name.length > 12 ? '${name.substring(0, 10)}...' : name;
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(shortName, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: (maxY / 4).clamp(1.0, 20.0),
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
              ),
            ),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFF1F5F9), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        barGroups: valid.asMap().entries.map((e) {
          return BarChartGroupData(
            x: e.key,
            barRods: [
              BarChartRodData(
                toY: e.value.value.clamp(0.0, maxY),
                color: const Color(0xFF8B5CF6),
                width: 22,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRatingBars(FeedbackOverviewModel? fb) {
    if (fb == null || fb.totalReviews <= 0) {
      return const Center(
        child: Text('No feedback ratings received yet', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    final distMap = <int, int>{};
    for (final item in fb.ratingDistribution) {
      distMap[item.star] = item.count;
    }
    final total = fb.totalReviews;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [5, 4, 3, 2, 1].map((star) {
        final count = distMap[star] ?? 0;
        final rawRatio = (total > 0 && count > 0) ? (count / total) : 0.0;
        final ratio = rawRatio.isFinite ? rawRatio.clamp(0.0, 1.0) : 0.0;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(
                width: 42,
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
                    minHeight: 8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 28,
                child: Text('$count', style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.bold), textAlign: TextAlign.right),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCaseStatusChart(CaseStats? cases) {
    if (cases == null) {
      return const Center(child: Text('No case records available', style: TextStyle(color: Color(0xFF94A3B8))));
    }

    final double open = cases.open > 0 ? cases.open.toDouble() : 0.0;
    final double inProgress = cases.inProgress > 0 ? cases.inProgress.toDouble() : 0.0;
    final double resolved = cases.resolved > 0 ? cases.resolved.toDouble() : 0.0;
    final double total = open + inProgress + resolved;

    if (total <= 0 || !total.isFinite) {
      return const Center(
        child: Text('No case records available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    final sections = <PieChartSectionData>[];

    if (resolved > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF10B981),
          value: resolved,
          title: _safePercentString(resolved, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (inProgress > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF7C3AED),
          value: inProgress,
          title: _safePercentString(inProgress, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (open > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF2563EB),
          value: open,
          title: _safePercentString(open, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('No case records available', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 36,
              sections: sections,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (resolved > 0) ...[
                _buildLegend(const Color(0xFF10B981), 'Resolved (${resolved.toInt()})'),
                const SizedBox(height: 8),
              ],
              if (inProgress > 0) ...[
                _buildLegend(const Color(0xFF7C3AED), 'In Progress (${inProgress.toInt()})'),
                const SizedBox(height: 8),
              ],
              if (open > 0) ...[
                _buildLegend(const Color(0xFF2563EB), 'Open (${open.toInt()})'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendanceDonutChart(List<ChartEntry> breakdown) {
    double attended = 0.0;
    double noShow = 0.0;

    for (final item in breakdown) {
      if (item.label.toUpperCase().contains('ATTENDED')) {
        attended += item.value.isFinite && item.value > 0 ? item.value : 0.0;
      } else if (item.label.toUpperCase().contains('NO_SHOW')) {
        noShow += item.value.isFinite && item.value > 0 ? item.value : 0.0;
      }
    }
    final double total = attended + noShow;

    if (total <= 0 || !total.isFinite) {
      return const Center(
        child: Text('No attendance records logged yet', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    final sections = <PieChartSectionData>[];

    if (attended > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF10B981),
          value: attended,
          title: _safePercentString(attended, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (noShow > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFFEF4444),
          value: noShow,
          title: _safePercentString(noShow, total),
          radius: 34,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('No attendance records logged yet', style: TextStyle(color: Color(0xFF94A3B8))),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 36,
              sections: sections,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (attended > 0) ...[
                _buildLegend(const Color(0xFF10B981), 'Attended (${attended.toInt()})'),
                const SizedBox(height: 8),
              ],
              if (noShow > 0) ...[
                _buildLegend(const Color(0xFFEF4444), 'No-Shows (${noShow.toInt()})'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegend(Color color, String label) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569), fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  // Workload Monitoring Table (Full Card Width, Responsive Layout & Active Sorting)
  Widget _buildWorkloadMonitoringTable(List<LecturerWorkloadModel> lecturers) {
    var filtered = lecturers.where((l) {
      if (_workloadSearch.isEmpty) return true;
      final q = _workloadSearch.toLowerCase();
      final formattedName = NameFormatter.formatLecturerName(title: l.position, fullName: l.name).toLowerCase();
      return l.name.toLowerCase().contains(q) ||
          formattedName.contains(q) ||
          l.department.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      int cmp = 0;
      switch (_workloadSortColumn) {
        case 'Lecturer':
          cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
        case 'Department':
          cmp = a.department.toLowerCase().compareTo(b.department.toLowerCase());
          break;
        case 'Completed':
          cmp = a.completed.compareTo(b.completed);
          break;
        case 'Active Cases':
          cmp = a.activeCases.compareTo(b.activeCases);
          break;
        case 'Completion Rate':
          cmp = a.completionRatePct.compareTo(b.completionRatePct);
          break;
        case 'Avg Rating':
          cmp = a.avgRating.compareTo(b.avgRating);
          break;
        case 'Total Sessions':
        default:
          cmp = a.totalConsultations.compareTo(b.totalConsultations);
          break;
      }
      return _workloadSortAscending ? cmp : -cmp;
    });

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lecturer Workload & Supervision Monitoring', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  SizedBox(height: 2),
                  Text('Active consultations, case loads, completion rates, and average ratings by academic staff', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
              Row(
                children: [
                  // Search
                  SizedBox(
                    width: 200,
                    height: 38,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search lecturer or dept...',
                        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        prefixIcon: const Icon(Icons.search, size: 16, color: Color(0xFF64748B)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      onChanged: (val) => setState(() => _workloadSearch = val),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Sort By Dropdown (Anchored directly beneath field)
                  AppDropdown<String>(
                    value: _workloadSortBy,
                    width: 190,
                    items: const [
                      AppDropdownItem(value: 'sessions_desc', label: 'Most Sessions'),
                      AppDropdownItem(value: 'sessions_asc', label: 'Fewest Sessions'),
                      AppDropdownItem(value: 'completion_desc', label: 'Highest Completion Rate'),
                      AppDropdownItem(value: 'completion_asc', label: 'Lowest Completion Rate'),
                      AppDropdownItem(value: 'rating_desc', label: 'Highest Rating'),
                      AppDropdownItem(value: 'name_asc', label: 'Lecturer Name A–Z'),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _workloadSortBy = val;
                        switch (val) {
                          case 'sessions_desc':
                            _workloadSortColumn = 'Total Sessions';
                            _workloadSortAscending = false;
                            break;
                          case 'sessions_asc':
                            _workloadSortColumn = 'Total Sessions';
                            _workloadSortAscending = true;
                            break;
                          case 'completion_desc':
                            _workloadSortColumn = 'Completion Rate';
                            _workloadSortAscending = false;
                            break;
                          case 'completion_asc':
                            _workloadSortColumn = 'Completion Rate';
                            _workloadSortAscending = true;
                            break;
                          case 'rating_desc':
                            _workloadSortColumn = 'Avg Rating';
                            _workloadSortAscending = false;
                            break;
                          case 'name_asc':
                            _workloadSortColumn = 'Lecturer';
                            _workloadSortAscending = true;
                            break;
                        }
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text('No lecturer workload records available', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Full-width responsive header
                  Container(
                    height: 42,
                    color: const Color(0xFFF8FAFC),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _buildWorkloadHeaderCol('Lecturer', flex: 3),
                        _buildWorkloadHeaderCol('Department', flex: 3),
                        _buildWorkloadHeaderCol('Total Sessions', flex: 2, alignment: Alignment.center),
                        _buildWorkloadHeaderCol('Completed', flex: 2, alignment: Alignment.center),
                        _buildWorkloadHeaderCol('Active Cases', flex: 2, alignment: Alignment.center),
                        _buildWorkloadHeaderCol('Completion Rate', flex: 2, alignment: Alignment.center),
                        _buildWorkloadHeaderCol('Avg Rating', flex: 2, alignment: Alignment.center),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  // Data rows
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (context, idx) {
                      final l = filtered[idx];
                      final compRate = l.completionRatePct.isFinite ? l.completionRatePct : 0.0;
                      final avgR = l.avgRating.isFinite ? l.avgRating : 0.0;
                      final displayName = NameFormatter.formatLecturerName(title: l.position, fullName: l.name);

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        color: idx % 2 == 1 ? const Color(0xFFFAFAFA) : Colors.white,
                        child: Row(
                          children: [
                            // Lecturer
                            Expanded(
                              flex: 3,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: const Color(0xFFEFF6FF),
                                    child: Text(
                                      displayName.isNotEmpty ? displayName[0] : 'L',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      displayName,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Department
                            Expanded(
                              flex: 3,
                              child: Text(
                                l.department,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // Total Sessions
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.center,
                                child: Text('${l.totalConsultations}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A))),
                              ),
                            ),
                            // Completed
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.center,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('${l.completed}', style: const TextStyle(fontSize: 12, color: Color(0xFF059669), fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ),
                            // Active Cases
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.center,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F3FF),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('${l.activeCases}', style: const TextStyle(fontSize: 12, color: Color(0xFF7C3AED), fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ),
                            // Completion Rate
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.center,
                                child: Text('${compRate.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                              ),
                            ),
                            // Avg Rating
                            Expanded(
                              flex: 2,
                              child: Align(
                                alignment: Alignment.center,
                                child: l.reviewCount > 0 && avgR > 0
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
                                          const SizedBox(width: 3),
                                          Text(
                                            avgR.toStringAsFixed(2),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Color(0xFF0F172A)),
                                          ),
                                          const SizedBox(width: 2),
                                          Text('(${l.reviewCount})', style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                                        ],
                                      )
                                    : const Text('Not rated', style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic)),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWorkloadHeaderCol(String title, {required int flex, Alignment alignment = Alignment.centerLeft}) {
    final isActive = _workloadSortColumn == title;
    return Expanded(
      flex: flex,
      child: Align(
        alignment: alignment,
        child: InkWell(
          onTap: () {
            setState(() {
              if (_workloadSortColumn == title) {
                _workloadSortAscending = !_workloadSortAscending;
              } else {
                _workloadSortColumn = title;
                _workloadSortAscending = (title == 'Lecturer' || title == 'Department');
              }
            });
          },
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? const Color(0xFF2563EB) : const Color(0xFF475569),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  isActive
                      ? (_workloadSortAscending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded)
                      : Icons.unfold_more_rounded,
                  size: 13,
                  color: isActive ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
