class AdminSummaryModel {
  final UserStats users;
  final ConsultationStats consultations;
  final AttendanceStats attendance;
  final CaseStats cases;
  final FeedbackStats feedback;
  final WaitingListStats waitingList;
  final List<RecentActivityItem> recentActivities;

  AdminSummaryModel({
    required this.users,
    required this.consultations,
    required this.attendance,
    required this.cases,
    required this.feedback,
    required this.waitingList,
    required this.recentActivities,
  });

  factory AdminSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawActivities = json['recent_activities'] as List<dynamic>? ?? [];
    return AdminSummaryModel(
      users: UserStats.fromJson(json['users'] as Map<String, dynamic>? ?? {}),
      consultations: ConsultationStats.fromJson(
          json['consultations'] as Map<String, dynamic>? ?? {}),
      attendance: AttendanceStats.fromJson(
          json['attendance'] as Map<String, dynamic>? ?? {}),
      cases: CaseStats.fromJson(json['cases'] as Map<String, dynamic>? ?? {}),
      feedback: FeedbackStats.fromJson(
          json['feedback'] as Map<String, dynamic>? ?? {}),
      waitingList: WaitingListStats.fromJson(
          json['waiting_list'] as Map<String, dynamic>? ?? {}),
      recentActivities: rawActivities
          .map((e) => RecentActivityItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AttendanceStats {
  final List<ChartEntry> breakdown;

  AttendanceStats({required this.breakdown});

  factory AttendanceStats.fromJson(Map<String, dynamic> json) {
    return AttendanceStats(
      breakdown: _parseEntries(json['breakdown']),
    );
  }
}

class RecentActivityItem {
  final String type;
  final String description;
  final String createdAt;

  RecentActivityItem({
    required this.type,
    required this.description,
    required this.createdAt,
  });

  factory RecentActivityItem.fromJson(Map<String, dynamic> json) {
    return RecentActivityItem(
      type: json['type']?.toString() ?? 'SYSTEM',
      description: json['description']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class UserStats {
  final int total;
  final int students;
  final int lecturers;
  final int admins;

  UserStats({
    required this.total,
    required this.students,
    required this.lecturers,
    required this.admins,
  });

  factory UserStats.fromJson(Map<String, dynamic> json) {
    final byRole = json['by_role'] as Map<String, dynamic>? ?? {};
    return UserStats(
      total: _int(json['total']),
      students: _int(byRole['STUDENT']),
      lecturers: _int(byRole['LECTURER']),
      admins: _int(byRole['ADMIN']),
    );
  }
}

class ConsultationStats {
  final int total;
  final int completed;
  final int pending;
  final int approved;
  final int rejected;
  final int cancelled;
  final double completionRatePct;
  final List<ChartEntry> statusBreakdown;
  final List<ChartEntry> weeklyTrend;
  final List<ChartEntry> categoryBreakdown;
  final List<ChartEntry> modeBreakdown;

  ConsultationStats({
    required this.total,
    required this.completed,
    required this.pending,
    required this.approved,
    required this.rejected,
    required this.cancelled,
    required this.completionRatePct,
    required this.statusBreakdown,
    required this.weeklyTrend,
    required this.categoryBreakdown,
    required this.modeBreakdown,
  });

  factory ConsultationStats.fromJson(Map<String, dynamic> json) {
    return ConsultationStats(
      total: _int(json['total']),
      completed: _int(json['completed']),
      pending: _int(json['pending']),
      approved: _int(json['approved']),
      rejected: _int(json['rejected']),
      cancelled: _int(json['cancelled']),
      completionRatePct: _double(json['completion_rate_pct']),
      statusBreakdown: _parseEntries(json['status_breakdown']),
      weeklyTrend: _parseTrend(json['weekly_trend']),
      categoryBreakdown: _parseEntries(json['category_breakdown']),
      modeBreakdown: _parseEntries(json['mode_breakdown']),
    );
  }
}

class CaseStats {
  final int total;
  final int resolved;
  final int open;
  final int inProgress;

  CaseStats({
    required this.total,
    required this.resolved,
    required this.open,
    required this.inProgress,
  });

  factory CaseStats.fromJson(Map<String, dynamic> json) {
    return CaseStats(
      total: _int(json['total']),
      resolved: _int(json['resolved']),
      open: _int(json['open']),
      inProgress: _int(json['in_progress']),
    );
  }
}

class FeedbackStats {
  final double avgPlatformRating;
  final List<LecturerRatingEntry> topLecturers;

  FeedbackStats({
    required this.avgPlatformRating,
    required this.topLecturers,
  });

  factory FeedbackStats.fromJson(Map<String, dynamic> json) {
    final rawList = json['top_lecturers'] as List<dynamic>? ?? [];
    return FeedbackStats(
      avgPlatformRating: _double(json['avg_platform_rating']),
      topLecturers: rawList
          .map((e) =>
              LecturerRatingEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class WaitingListStats {
  final int total;
  final int waiting;
  final int notified;

  WaitingListStats({
    required this.total,
    required this.waiting,
    required this.notified,
  });

  factory WaitingListStats.fromJson(Map<String, dynamic> json) {
    return WaitingListStats(
      total: _int(json['total']),
      waiting: _int(json['waiting']),
      notified: _int(json['notified']),
    );
  }
}

// --- Lecturer workload ---

class LecturerWorkloadModel {
  final int lecturerId;
  final String name;
  final String department;
  final String position;
  final int totalConsultations;
  final int completed;
  final int pending;
  final int approved;
  final double completionRatePct;
  final int totalCases;
  final int activeCases;
  final double avgRating;
  final int reviewCount;

  LecturerWorkloadModel({
    required this.lecturerId,
    required this.name,
    required this.department,
    required this.position,
    required this.totalConsultations,
    required this.completed,
    required this.pending,
    required this.approved,
    required this.completionRatePct,
    required this.totalCases,
    required this.activeCases,
    required this.avgRating,
    required this.reviewCount,
  });

  factory LecturerWorkloadModel.fromJson(Map<String, dynamic> json) {
    return LecturerWorkloadModel(
      lecturerId: _int(json['lecturer_id']),
      name: json['name']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      position: json['position']?.toString() ?? '',
      totalConsultations: _int(json['total_consultations']),
      completed: _int(json['completed']),
      pending: _int(json['pending']),
      approved: _int(json['approved']),
      completionRatePct: _double(json['completion_rate_pct']),
      totalCases: _int(json['total_cases']),
      activeCases: _int(json['active_cases']),
      avgRating: _double(json['avg_rating']),
      reviewCount: _int(json['review_count']),
    );
  }
}

// --- Feedback overview ---

class FeedbackOverviewModel {
  final int totalReviews;
  final List<RatingDistEntry> ratingDistribution;
  final List<CategoryRatingEntry> byCategory;

  FeedbackOverviewModel({
    required this.totalReviews,
    required this.ratingDistribution,
    required this.byCategory,
  });

  factory FeedbackOverviewModel.fromJson(Map<String, dynamic> json) {
    final rawDist = json['rating_distribution'] as List<dynamic>? ?? [];
    final rawCat = json['by_category'] as List<dynamic>? ?? [];
    return FeedbackOverviewModel(
      totalReviews: _int(json['total_reviews']),
      ratingDistribution: rawDist
          .map((e) => RatingDistEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      byCategory: rawCat
          .map((e) => CategoryRatingEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class RatingDistEntry {
  final int star;
  final int count;
  RatingDistEntry({required this.star, required this.count});
  factory RatingDistEntry.fromJson(Map<String, dynamic> j) =>
      RatingDistEntry(star: _int(j['star']), count: _int(j['count']));
}

class CategoryRatingEntry {
  final String category;
  final double avgRating;
  final int count;
  CategoryRatingEntry({
    required this.category,
    required this.avgRating,
    required this.count,
  });
  factory CategoryRatingEntry.fromJson(Map<String, dynamic> j) =>
      CategoryRatingEntry(
        category: j['category']?.toString() ?? '',
        avgRating: _double(j['avg_rating']),
        count: _int(j['count']),
      );
}

class LecturerRatingEntry {
  final String name;
  final String department;
  final double avgRating;
  final int reviewCount;
  LecturerRatingEntry({
    required this.name,
    required this.department,
    required this.avgRating,
    required this.reviewCount,
  });
  factory LecturerRatingEntry.fromJson(Map<String, dynamic> j) =>
      LecturerRatingEntry(
        name: j['name']?.toString() ?? '',
        department: j['department']?.toString() ?? '',
        avgRating: _double(j['avg_rating']),
        reviewCount: _int(j['review_count']),
      );
}

// --- Chart helpers ---

class ChartEntry {
  final String label;
  final double value;
  ChartEntry({required this.label, required this.value});
}

// --- Private helpers ---
int _int(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  final d = double.tryParse(v.toString());
  if (d != null && d.isFinite) return d.toInt();
  return 0;
}

double _double(dynamic v) {
  if (v == null) return 0.0;
  if (v is num) return v.toDouble();
  final d = double.tryParse(v.toString());
  if (d != null && d.isFinite) return d;
  return 0.0;
}

List<ChartEntry> _parseEntries(dynamic raw) {
  if (raw == null) return [];
  return (raw as List<dynamic>)
      .map((e) {
        final m = e as Map<String, dynamic>;
        return ChartEntry(
          label: m['label']?.toString() ?? '',
          value: _double(m['value']),
        );
      })
      .toList();
}

List<ChartEntry> _parseTrend(dynamic raw) {
  if (raw == null) return [];
  return (raw as List<dynamic>)
      .map((e) {
        final m = e as Map<String, dynamic>;
        return ChartEntry(
          label: (m['week'] ?? m['label'])?.toString() ?? '',
          value: _double(m['count'] ?? m['value']),
        );
      })
      .toList();
}
