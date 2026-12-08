import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../core/utils/date_time_helper.dart';
import '../../models/analytics_models.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/admin_provider.dart';
import 'components/admin_kpi_card.dart';
import 'components/admin_status_badge.dart';

class AdminDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigate;

  const AdminDashboardScreen({super.key, this.onNavigate});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  // Consumes shared AnalyticsProvider and AdminProvider data initialized by AdminHomeScreen
  static const int _recentPageSize = 5;
  int _recentConsultationsPage = 0;

  // --- Safe Calculation Helpers ---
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

  @override
  Widget build(BuildContext context) {
    final analytics = Provider.of<AnalyticsProvider>(context);
    final adminProv = Provider.of<AdminProvider>(context);
    final summary = analytics.adminSummary;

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
                'Failed to load dashboard data',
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
                onPressed: () {
                  analytics.fetchAll();
                  adminProv.fetchConsultations();
                },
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
          // 1. Welcome Banner
          _buildWelcomeBanner(),
          const SizedBox(height: 24),

          // 2. Six Core KPI Summary Cards
          _buildKpiGrid(summary),
          const SizedBox(height: 24),

          // 3. Visual Charts Row 1: Trend Line Chart & Status Donut Chart
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Consultation Activity Trend (Line Chart)
              Expanded(
                flex: 3,
                child: _buildChartCard(
                  title: 'Consultation Activity Trend',
                  subtitle: 'Weekly session booking volume over time',
                  chart: _buildTrendLineChart(summary?.consultations.weeklyTrend ?? []),
                ),
              ),
              const SizedBox(width: 20),
              // 2. Consultation Status Distribution (Donut Chart)
              Expanded(
                flex: 2,
                child: _buildChartCard(
                  title: 'Consultation Status Distribution',
                  subtitle: 'Breakdown of booking statuses across campus',
                  chart: _buildStatusPieChart(summary?.consultations),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 4. Visual Charts Row 2: Attendance Overview & User Distribution
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 3. Attendance Overview (Bar Chart)
              Expanded(
                flex: 3,
                child: _buildChartCard(
                  title: 'Attendance & Session Compliance',
                  subtitle: 'Attended consultations vs. no-shows recorded',
                  chart: _buildAttendanceBarChart(summary?.attendance.breakdown ?? []),
                ),
              ),
              const SizedBox(width: 20),
              // 4. User Distribution (Donut Chart)
              Expanded(
                flex: 2,
                child: _buildChartCard(
                  title: 'User Role Distribution',
                  subtitle: 'Student, Lecturer, and Admin accounts',
                  chart: _buildUserDistributionChart(summary?.users),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 5. Lower Section: Recent Consultations & Recent Activity Feed
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Recent Consultations Table (flex 3)
              Expanded(
                flex: 3,
                child: _buildRecentConsultationsCard(adminProv.consultations),
              ),
              const SizedBox(width: 20),
              // Recent System Activity Feed (flex 2)
              Expanded(
                flex: 2,
                child: _buildRecentActivityCard(summary?.recentActivities ?? []),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeBanner() {
    final now = DateTime.now();
    final dateStr = '${_monthName(now.month)} ${now.day}, ${now.year}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.15),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'CAMPUS OVERVIEW',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      dateStr,
                      style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Intelligent Consultation & Case Management Portal',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Real-time institutional oversight across student bookings, mentorship cases, attendance tracking, and faculty ratings',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(AdminSummaryModel? summary) {
    final users = summary?.users;
    final consultations = summary?.consultations;
    final cases = summary?.cases;
    final feedback = summary?.feedback;

    final totalUsers = users?.total ?? 0;
    final totalConsultations = consultations?.total ?? 0;
    final pendingConsultations = consultations?.pending ?? 0;
    final rawComp = consultations?.completionRatePct ?? 0.0;
    final completionRate = rawComp.isFinite ? rawComp : 0.0;
    final rawAvg = feedback?.avgPlatformRating ?? 0.0;
    final avgRating = rawAvg.isFinite ? rawAvg : 0.0;
    final openCases = (cases?.open ?? 0) + (cases?.inProgress ?? 0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double cardWidth = (constraints.maxWidth - (5 * 14)) / 6;

        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Total Users',
                value: '$totalUsers',
                icon: Icons.people_alt_rounded,
                color: const Color(0xFF2563EB),
                subtitle: '${users?.students ?? 0} Students • ${users?.lecturers ?? 0} Lecturers',
              ),
            ),
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Total Consultations',
                value: '$totalConsultations',
                icon: Icons.event_note_rounded,
                color: const Color(0xFF4F46E5),
                subtitle: '${consultations?.completed ?? 0} Completed',
              ),
            ),
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Pending Sessions',
                value: '$pendingConsultations',
                icon: Icons.hourglass_top_rounded,
                color: const Color(0xFFF59E0B),
                subtitle: 'Awaiting lecturer review',
              ),
            ),
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Completion Rate',
                value: '${completionRate.toStringAsFixed(1)}%',
                icon: Icons.check_circle_outline_rounded,
                color: const Color(0xFF10B981),
                subtitle: 'Attended sessions',
              ),
            ),
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Average Rating',
                value: avgRating > 0 ? '${avgRating.toStringAsFixed(2)} ★' : '0.00 ★',
                icon: Icons.star_rounded,
                color: const Color(0xFFEAB308),
                subtitle: 'From verified reviews',
              ),
            ),
            SizedBox(
              width: cardWidth > 170 ? cardWidth : 180,
              child: AdminKpiCard(
                title: 'Active Cases',
                value: '$openCases',
                icon: Icons.folder_open_rounded,
                color: const Color(0xFF7C3AED),
                subtitle: '${cases?.resolved ?? 0} Resolved to date',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChartCard({
    required String title,
    required String subtitle,
    required Widget chart,
  }) {
    return Container(
      height: 320,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF64748B).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Expanded(child: chart),
        ],
      ),
    );
  }

  // 1. Consultation Trend Line Chart
  Widget _buildTrendLineChart(List<ChartEntry> rawTrends) {
    final validTrends = rawTrends.where((e) => e.value.isFinite).toList();
    if (validTrends.isEmpty || validTrends.every((e) => e.value <= 0)) {
      return const Center(
        child: Text('No consultation trend data available', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    List<ChartEntry> trends = List<ChartEntry>.from(validTrends);
    if (trends.length == 1) {
      final current = trends.first;
      trends = [
        ChartEntry(label: 'Prev Wk', value: 0),
        current,
      ];
    }

    final spots = trends.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.value);
    }).toList();

    double maxVal = 0.0;
    for (final s in spots) {
      if (s.y > maxVal) maxVal = s.y;
    }
    final double maxY = maxVal > 0 ? (maxVal * 1.25).ceilToDouble() : 6.0;
    final double maxX = math.max(1.0, (trends.length - 1).toDouble());
    final double yInterval = (maxY / 4).clamp(1.0, 20.0);

    return LineChart(
      LineChartData(
        minX: 0.0,
        maxX: maxX,
        minY: 0.0,
        maxY: maxY,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF0F172A),
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.x.toInt();
                final label = idx < trends.length ? trends[idx].label : 'Week';
                return LineTooltipItem(
                  '$label: ${spot.y.toInt()} Sessions',
                  const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                );
              }).toList();
            },
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFF1F5F9), strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: yInterval,
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1.0,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= trends.length) return const SizedBox.shrink();
                final label = trends[idx].label;
                final shortLabel = label.length > 6 ? label.substring(label.length - 5) : label;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(shortLabel, style: const TextStyle(color: Color(0xFF64748B), fontSize: 10.5)),
                );
              },
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            color: const Color(0xFF2563EB),
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF2563EB).withValues(alpha: 0.25),
                  const Color(0xFF2563EB).withValues(alpha: 0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 2. Consultation Status Distribution Donut Chart
  Widget _buildStatusPieChart(ConsultationStats? stats) {
    if (stats == null) {
      return const Center(child: Text('No consultation records found', style: TextStyle(color: Color(0xFF64748B))));
    }

    final double completed = stats.completed > 0 ? stats.completed.toDouble() : 0.0;
    final double approved = stats.approved > 0 ? stats.approved.toDouble() : 0.0;
    final double pending = stats.pending > 0 ? stats.pending.toDouble() : 0.0;
    final double cancelled = stats.cancelled > 0 ? stats.cancelled.toDouble() : 0.0;
    final double rejected = stats.rejected > 0 ? stats.rejected.toDouble() : 0.0;

    final double total = completed + approved + pending + cancelled + rejected;

    if (total <= 0 || !total.isFinite) {
      return const Center(
        child: Text('No consultation records found', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    final sections = <PieChartSectionData>[];

    if (completed > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF10B981),
          value: completed,
          title: _safePercentString(completed, total),
          radius: 36,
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
          radius: 36,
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
          radius: 36,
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
          radius: 36,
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
          radius: 36,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('No consultation records found', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 40,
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
                _buildLegendRow(const Color(0xFF10B981), 'Completed (${completed.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (approved > 0) ...[
                _buildLegendRow(const Color(0xFF2563EB), 'Approved (${approved.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (pending > 0) ...[
                _buildLegendRow(const Color(0xFFF59E0B), 'Pending (${pending.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (cancelled > 0) ...[
                _buildLegendRow(const Color(0xFFEF4444), 'Cancelled (${cancelled.toInt()})'),
                const SizedBox(height: 6),
              ],
              if (rejected > 0) ...[
                _buildLegendRow(const Color(0xFF64748B), 'Rejected (${rejected.toInt()})'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // 3. Attendance Overview Bar Chart
  Widget _buildAttendanceBarChart(List<ChartEntry> breakdown) {
    double attended = 0.0;
    double studentNoShow = 0.0;
    double lecturerNoShow = 0.0;

    for (final item in breakdown) {
      if (item.label.toUpperCase().contains('ATTENDED')) {
        attended += item.value.isFinite && item.value > 0 ? item.value : 0.0;
      } else if (item.label.toUpperCase().contains('STUDENT_NO_SHOW')) {
        studentNoShow += item.value.isFinite && item.value > 0 ? item.value : 0.0;
      } else if (item.label.toUpperCase().contains('LECTURER_NO_SHOW')) {
        lecturerNoShow += item.value.isFinite && item.value > 0 ? item.value : 0.0;
      }
    }

    final total = attended + studentNoShow + lecturerNoShow;
    if (total <= 0) {
      return const Center(
        child: Text('No attendance records logged yet', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    final double maxVal = math.max(attended, math.max(studentNoShow, lecturerNoShow));
    final double maxY = maxVal > 0 ? (maxVal * 1.25).ceilToDouble() : 6.0;

    final barGroups = [
      BarChartGroupData(
        x: 0,
        barRods: [
          BarChartRodData(
            toY: attended.clamp(0.0, maxY),
            color: const Color(0xFF10B981),
            width: 28,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      ),
      BarChartGroupData(
        x: 1,
        barRods: [
          BarChartRodData(
            toY: studentNoShow.clamp(0.0, maxY),
            color: const Color(0xFFF59E0B),
            width: 28,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      ),
      BarChartGroupData(
        x: 2,
        barRods: [
          BarChartRodData(
            toY: lecturerNoShow.clamp(0.0, maxY),
            color: const Color(0xFFEF4444),
            width: 28,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      ),
    ];

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF0F172A),
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              String label;
              if (group.x == 0) {
                label = 'Attended';
              } else if (group.x == 1) {
                label = 'Student No-Show';
              } else {
                label = 'Lecturer No-Show';
              }
              return BarTooltipItem(
                '$label: ${rod.toY.toInt()}',
                const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: (maxY / 4).clamp(1.0, 20.0),
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (val, _) {
                switch (val.toInt()) {
                  case 0:
                    return const Padding(padding: EdgeInsets.only(top: 6), child: Text('Attended', style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600)));
                  case 1:
                    return const Padding(padding: EdgeInsets.only(top: 6), child: Text('Student No-Show', style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600)));
                  case 2:
                    return const Padding(padding: EdgeInsets.only(top: 6), child: Text('Lecturer No-Show', style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600)));
                  default:
                    return const SizedBox.shrink();
                }
              },
            ),
          ),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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

  // 4. User Distribution Donut Chart
  Widget _buildUserDistributionChart(UserStats? users) {
    if (users == null) {
      return const Center(child: Text('No user data available', style: TextStyle(color: Color(0xFF64748B))));
    }

    final double students = users.students > 0 ? users.students.toDouble() : 0.0;
    final double lecturers = users.lecturers > 0 ? users.lecturers.toDouble() : 0.0;
    final double admins = users.admins > 0 ? users.admins.toDouble() : 0.0;
    final double total = students + lecturers + admins;

    if (total <= 0 || !total.isFinite) {
      return const Center(
        child: Text('No user data available', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    final sections = <PieChartSectionData>[];

    if (students > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF2563EB),
          value: students,
          title: _safePercentString(students, total),
          radius: 36,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (lecturers > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF0D9488),
          value: lecturers,
          title: _safePercentString(lecturers, total),
          radius: 36,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (admins > 0) {
      sections.add(
        PieChartSectionData(
          color: const Color(0xFF7C3AED),
          value: admins,
          title: _safePercentString(admins, total),
          radius: 36,
          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('No user data available', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 40,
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
              if (students > 0) ...[
                _buildLegendRow(const Color(0xFF2563EB), 'Students (${students.toInt()})'),
                const SizedBox(height: 8),
              ],
              if (lecturers > 0) ...[
                _buildLegendRow(const Color(0xFF0D9488), 'Lecturers (${lecturers.toInt()})'),
                const SizedBox(height: 8),
              ],
              if (admins > 0) ...[
                _buildLegendRow(const Color(0xFF7C3AED), 'Admins (${admins.toInt()})'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendRow(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569), fontWeight: FontWeight.w500),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // 5. Recent Consultations Card (with compact pagination)
  Widget _buildRecentConsultationsCard(List<Map<String, dynamic>> recent) {
    final totalItems = recent.length;
    final totalPages = totalItems == 0 ? 1 : (totalItems / _recentPageSize).ceil();
    final safePage = _recentConsultationsPage.clamp(0, totalPages - 1);
    final startIdx = safePage * _recentPageSize;
    final endIdx = math.min(startIdx + _recentPageSize, totalItems);
    final pageItems = totalItems == 0 ? const <Map<String, dynamic>>[] : recent.sublist(startIdx, endIdx);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF64748B).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Consultations Oversight',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  SizedBox(height: 2),
                  Text('Latest campus-wide booking sessions', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
              TextButton(
                onPressed: () => widget.onNavigate?.call(2), // Navigate to Consultation Management
                child: const Text('View All', style: TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (pageItems.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No consultation records found', style: TextStyle(color: Color(0xFF64748B)))),
            )
          else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pageItems.length,
              separatorBuilder: (_, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, idx) {
                final c = pageItems[idx];
                final student = c['student_name'] ?? 'Student';
                final lecturer = c['lecturer_name'] ?? 'Lecturer';
                final title = c['title'] ?? 'Consultation Topic';
                final status = c['status'] ?? 'PENDING';
                final mode = c['mode'] ?? 'PHYSICAL';
                final date = c['consultation_date'] ?? 'Upcoming';

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: mode == 'ONLINE' ? const Color(0xFFF0FDF4) : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          mode == 'ONLINE' ? Icons.videocam_outlined : Icons.location_on_outlined,
                          size: 16,
                          color: mode == 'ONLINE' ? const Color(0xFF16A34A) : const Color(0xFF2563EB),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$student → $lecturer • $date',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      AdminStatusBadge(status: status),
                    ],
                  ),
                );
              },
            ),
            if (totalPages > 1) ...[
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Showing ${startIdx + 1}–$endIdx of $totalItems',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: safePage > 0
                            ? () => setState(() => _recentConsultationsPage = safePage - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left_rounded, size: 16),
                        label: const Text('Prev', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'Page ${safePage + 1} / $totalPages',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: safePage < totalPages - 1
                            ? () => setState(() => _recentConsultationsPage = safePage + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded, size: 16),
                        label: const Text('Next', style: TextStyle(fontSize: 12)),
                        iconAlignment: IconAlignment.end,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  // 6. Recent Activity Feed Card
  Widget _buildRecentActivityCard(List<RecentActivityItem> activities) {
    if (activities.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF64748B).withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('No recent system activity', style: TextStyle(color: Color(0xFF64748B))),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF64748B).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent System Activity',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 2),
          const Text('Live chronological event log', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 14),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: activities.take(6).length,
            separatorBuilder: (_, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
            itemBuilder: (context, idx) {
              final act = activities[idx];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildActivityIcon(act.type),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            act.description,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Color(0xFF1E293B)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppDateTimeHelper.formatLocalDateTime(act.createdAt, fallback: act.createdAt),
                            style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActivityIcon(String type) {
    IconData icon;
    Color color;

    switch (type.toUpperCase()) {
      case 'BOOKING':
        icon = Icons.event_available_rounded;
        color = const Color(0xFF2563EB);
        break;
      case 'CASE':
        icon = Icons.folder_shared_rounded;
        color = const Color(0xFF7C3AED);
        break;
      case 'ATTENDANCE':
        icon = Icons.how_to_reg_rounded;
        color = const Color(0xFF10B981);
        break;
      case 'FEEDBACK':
        icon = Icons.star_rounded;
        color = const Color(0xFFF59E0B);
        break;
      case 'USER':
        icon = Icons.person_add_rounded;
        color = const Color(0xFF0EA5E9);
        break;
      default:
        icon = Icons.notifications_active_rounded;
        color = const Color(0xFF64748B);
        break;
    }

    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }

  String _monthName(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return (month >= 1 && month <= 12) ? months[month - 1] : '';
  }
}
