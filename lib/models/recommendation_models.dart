import 'profile_models.dart';
import 'consultation_models.dart';

class ScoreBreakdownModel {
  final double expertiseScore;
  final double availabilityScore;
  final double ratingScore;
  final double expertiseWeight;
  final double availabilityWeight;
  final double ratingWeight;

  ScoreBreakdownModel({
    required this.expertiseScore,
    required this.availabilityScore,
    required this.ratingScore,
    this.expertiseWeight = 0.50,
    this.availabilityWeight = 0.30,
    this.ratingWeight = 0.20,
  });

  factory ScoreBreakdownModel.fromJson(Map<String, dynamic> json) {
    var weights = json['weights'] as Map<String, dynamic>? ?? {};
    return ScoreBreakdownModel(
      expertiseScore: (json['expertise_score'] is num ? json['expertise_score'] as num : 0.0).toDouble(),
      availabilityScore: (json['availability_score'] is num ? json['availability_score'] as num : 0.0).toDouble(),
      ratingScore: (json['rating_score'] is num ? json['rating_score'] as num : 0.0).toDouble(),
      expertiseWeight: (weights['expertise'] is num ? weights['expertise'] as num : 0.50).toDouble(),
      availabilityWeight: (weights['availability'] is num ? weights['availability'] as num : 0.30).toDouble(),
      ratingWeight: (weights['rating'] is num ? weights['rating'] as num : 0.20).toDouble(),
    );
  }
}

class LecturerRecommendationModel {
  final int lecturerProfileId;
  final int userId;
  final String fullName;
  final String title;
  final String department;
  final String officeLocation;
  final String? biography;
  final double averageRating;
  final int totalReviews;
  final double finalScore;
  final ScoreBreakdownModel scoreBreakdown;
  final List<ExpertiseModel> relevantExpertise;
  final List<ConsultationSlotModel> availableSlots;
  final List<String> matchReasons;

  LecturerRecommendationModel({
    required this.lecturerProfileId,
    required this.userId,
    required this.fullName,
    required this.title,
    required this.department,
    required this.officeLocation,
    this.biography,
    required this.averageRating,
    required this.totalReviews,
    required this.finalScore,
    required this.scoreBreakdown,
    this.relevantExpertise = const [],
    this.availableSlots = const [],
    this.matchReasons = const [],
  });

  factory LecturerRecommendationModel.fromJson(Map<String, dynamic> json) {
    var rawExp = json['relevant_expertise'];
    List<ExpertiseModel> expList = [];
    if (rawExp is List) {
      expList = rawExp.map((e) => ExpertiseModel.fromJson(e)).toList();
    }

    var rawSlots = json['available_slots'];
    List<ConsultationSlotModel> slotList = [];
    if (rawSlots is List) {
      slotList = rawSlots.map((s) => ConsultationSlotModel.fromJson(s)).toList();
    }

    var rawReasons = json['match_reasons'];
    List<String> reasonsList = [];
    if (rawReasons is List) {
      reasonsList = rawReasons.map((r) => r.toString()).toList();
    }

    return LecturerRecommendationModel(
      lecturerProfileId: json['lecturer_profile_id'] is int
          ? json['lecturer_profile_id']
          : int.tryParse(json['lecturer_profile_id']?.toString() ?? '0') ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      fullName: json['full_name'] ?? '',
      title: json['title'] ?? 'Dr.',
      department: json['department'] ?? '',
      officeLocation: json['office_location'] ?? '',
      biography: json['biography'],
      averageRating: (json['average_rating'] is num ? json['average_rating'] as num : 5.0).toDouble(),
      totalReviews: json['total_reviews'] is int ? json['total_reviews'] : int.tryParse(json['total_reviews']?.toString() ?? '0') ?? 0,
      finalScore: (json['final_score'] is num ? json['final_score'] as num : 0.0).toDouble(),
      scoreBreakdown: ScoreBreakdownModel.fromJson(json['score_breakdown'] as Map<String, dynamic>? ?? {}),
      relevantExpertise: expList,
      availableSlots: slotList,
      matchReasons: reasonsList,
    );
  }

  LecturerDiscoveryModel toDiscoveryModel() {
    return LecturerDiscoveryModel(
      id: lecturerProfileId,
      userId: userId,
      fullName: fullName,
      email: '',
      title: title,
      department: department,
      officeLocation: officeLocation,
      biography: biography,
      averageRating: averageRating,
      totalReviews: totalReviews,
      expertise: relevantExpertise,
    );
  }
}

class RecommendationRequestModel {
  final int? categoryId;
  final int? topicId;
  final String? facultyCode;
  final String? description;
  final String? preferredDate;
  final String? preferredTimeStart;
  final String? preferredTimeEnd;
  final String? mode;

  /// MySQL user id of the requesting student — enables academic interest personalisation
  /// on the backend recommendation engine. Optional; backend works without it.
  final int? studentUserId;

  RecommendationRequestModel({
    this.categoryId,
    this.topicId,
    this.facultyCode,
    this.description,
    this.preferredDate,
    this.preferredTimeStart,
    this.preferredTimeEnd,
    this.mode,
    this.studentUserId,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (categoryId != null) map['category_id'] = categoryId;
    if (topicId != null) map['topic_id'] = topicId;
    if (facultyCode != null && facultyCode!.isNotEmpty && facultyCode != 'ALL') map['faculty_code'] = facultyCode;
    if (description != null && description!.isNotEmpty) map['description'] = description;
    if (preferredDate != null && preferredDate!.isNotEmpty) map['preferred_date'] = preferredDate;
    if (preferredTimeStart != null && preferredTimeStart!.isNotEmpty) map['preferred_time_start'] = preferredTimeStart;
    if (preferredTimeEnd != null && preferredTimeEnd!.isNotEmpty) map['preferred_time_end'] = preferredTimeEnd;
    if (mode != null && mode!.isNotEmpty && mode != 'ANY') map['mode'] = mode;
    if (studentUserId != null) map['student_user_id'] = studentUserId;
    return map;
  }
}
