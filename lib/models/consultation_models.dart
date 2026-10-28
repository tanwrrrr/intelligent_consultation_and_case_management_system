import 'profile_models.dart';

class ConsultationSlotModel {
  final int id;
  final int? lecturerProfileId;
  final String slotDate;
  final String startTime;
  final String endTime;
  final bool isAvailable;
  final String recurrenceType;

  ConsultationSlotModel({
    required this.id,
    this.lecturerProfileId,
    required this.slotDate,
    required this.startTime,
    required this.endTime,
    this.isAvailable = true,
    this.recurrenceType = 'NONE',
  });

  factory ConsultationSlotModel.fromJson(Map<String, dynamic> json) {
    return ConsultationSlotModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      lecturerProfileId: json['lecturer_profile_id'] is int
          ? json['lecturer_profile_id']
          : int.tryParse(json['lecturer_profile_id']?.toString() ?? ''),
      slotDate: json['slot_date']?.toString().split('T')[0] ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      isAvailable: json['is_available'] == 1 || json['is_available'] == true,
      recurrenceType: json['recurrence_type'] ?? 'NONE',
    );
  }

  String get formattedTimeRange {
    final start = startTime.length >= 5 ? startTime.substring(0, 5) : startTime;
    final end = endTime.length >= 5 ? endTime.substring(0, 5) : endTime;
    return '$start - $end';
  }
}

class ConsultationModel {
  final int id;
  final String title;
  final String description;
  final String consultationDate;
  final String startTime;
  final String endTime;
  final String status; // PENDING, APPROVED, REJECTED, RESCHEDULED, CANCELLED, COMPLETED, NO_SHOW
  final String mode; // PHYSICAL, ONLINE
  final String? meetingLinkOrVenue;
  final String? rejectionReason;
  final String? cancellationReason;
  
  // Lecturer info (for student view)
  final String? lecturerName;
  final String? lecturerTitle;
  final String? officeLocation;

  // Student info (for lecturer view)
  final String? studentName;
  final String? studentIdNumber;
  final String? program;

  // Category
  final String? categoryName;
  final String? createdAt;

  ConsultationModel({
    required this.id,
    required this.title,
    required this.description,
    required this.consultationDate,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.mode = 'PHYSICAL',
    this.meetingLinkOrVenue,
    this.rejectionReason,
    this.cancellationReason,
    this.lecturerName,
    this.lecturerTitle,
    this.officeLocation,
    this.studentName,
    this.studentIdNumber,
    this.program,
    this.categoryName,
    this.createdAt,
  });

  factory ConsultationModel.fromJson(Map<String, dynamic> json) {
    return ConsultationModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      consultationDate: json['consultation_date']?.toString().split('T')[0] ?? '',
      startTime: json['start_time']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? '',
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      mode: (json['mode'] ?? 'PHYSICAL').toString().toUpperCase(),
      meetingLinkOrVenue: json['meeting_link_or_venue'],
      rejectionReason: json['rejection_reason'],
      cancellationReason: json['cancellation_reason'],
      lecturerName: json['lecturer_name'],
      lecturerTitle: json['lecturer_title'],
      officeLocation: json['office_location'],
      studentName: json['student_name'],
      studentIdNumber: json['student_id_number'],
      program: json['program'],
      categoryName: json['category_name'],
      createdAt: json['created_at']?.toString(),
    );
  }

  String get formattedTimeRange {
    final start = startTime.length >= 5 ? startTime.substring(0, 5) : startTime;
    final end = endTime.length >= 5 ? endTime.substring(0, 5) : endTime;
    return '$start - $end';
  }
}

class LecturerDiscoveryModel {
  final int id;
  final int userId;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final String title;
  final String department;
  final String officeLocation;
  final String? biography;
  final double averageRating;
  final int totalReviews;
  final List<ExpertiseModel> expertise;

  LecturerDiscoveryModel({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    required this.title,
    required this.department,
    required this.officeLocation,
    this.biography,
    this.averageRating = 5.0,
    this.totalReviews = 0,
    this.expertise = const [],
  });

  factory LecturerDiscoveryModel.fromJson(Map<String, dynamic> json) {
    var rawExp = json['expertise'];
    List<ExpertiseModel> expList = [];
    if (rawExp is List) {
      expList = rawExp.map((e) => ExpertiseModel.fromJson(e)).toList();
    }

    return LecturerDiscoveryModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      fullName: json['full_name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'],
      title: json['title'] ?? 'Dr.',
      department: json['department'] ?? '',
      officeLocation: json['office_location'] ?? '',
      biography: json['biography'],
      averageRating: json['average_rating'] is num ? (json['average_rating'] as num).toDouble() : 5.0,
      totalReviews: json['total_reviews'] is int ? json['total_reviews'] : int.tryParse(json['total_reviews']?.toString() ?? '0') ?? 0,
      expertise: expList,
    );
  }
}
