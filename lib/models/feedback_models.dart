class FeedbackModel {
  final int id;
  final int consultationId;
  final int? studentProfileId;
  final String? studentName;
  final String? studentProgram;
  final int? lecturerProfileId;
  final String? lecturerName;
  final String? lecturerTitle;
  final String? consultationTitle;
  final String? consultationDate;
  final int rating; // 1 to 5
  final String? comments;
  final String? createdAt;

  FeedbackModel({
    required this.id,
    required this.consultationId,
    this.studentProfileId,
    this.studentName,
    this.studentProgram,
    this.lecturerProfileId,
    this.lecturerName,
    this.lecturerTitle,
    this.consultationTitle,
    this.consultationDate,
    required this.rating,
    this.comments,
    this.createdAt,
  });

  factory FeedbackModel.fromJson(Map<String, dynamic> json) {
    return FeedbackModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      consultationId: json['consultation_id'] is int
          ? json['consultation_id']
          : int.tryParse(json['consultation_id']?.toString() ?? '0') ?? 0,
      studentProfileId: json['student_profile_id'] is int
          ? json['student_profile_id']
          : int.tryParse(json['student_profile_id']?.toString() ?? '0'),
      studentName: json['student_name'],
      studentProgram: json['student_program'],
      lecturerProfileId: json['lecturer_profile_id'] is int
          ? json['lecturer_profile_id']
          : int.tryParse(json['lecturer_profile_id']?.toString() ?? '0'),
      lecturerName: json['lecturer_name'],
      lecturerTitle: json['lecturer_title'],
      consultationTitle: json['consultation_title'],
      consultationDate: json['consultation_date']?.toString(),
      rating: json['rating'] is int ? json['rating'] : int.tryParse(json['rating']?.toString() ?? '5') ?? 5,
      comments: json['comments'],
      createdAt: json['created_at']?.toString(),
    );
  }
}

class LecturerReviewSummaryModel {
  final double averageRating;
  final int totalReviews;
  final Map<int, int> distribution; // 5: count, 4: count, etc.

  LecturerReviewSummaryModel({
    required this.averageRating,
    required this.totalReviews,
    required this.distribution,
  });

  factory LecturerReviewSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawDist = json['distribution'] as Map<String, dynamic>? ?? {};
    final dist = <int, int>{
      5: int.tryParse(rawDist['5']?.toString() ?? '0') ?? 0,
      4: int.tryParse(rawDist['4']?.toString() ?? '0') ?? 0,
      3: int.tryParse(rawDist['3']?.toString() ?? '0') ?? 0,
      2: int.tryParse(rawDist['2']?.toString() ?? '0') ?? 0,
      1: int.tryParse(rawDist['1']?.toString() ?? '0') ?? 0,
    };

    return LecturerReviewSummaryModel(
      averageRating: (json['average_rating'] is num ? json['average_rating'] as num : 5.0).toDouble(),
      totalReviews: json['total_reviews'] is int
          ? json['total_reviews']
          : int.tryParse(json['total_reviews']?.toString() ?? '0') ?? 0,
      distribution: dist,
    );
  }
}
