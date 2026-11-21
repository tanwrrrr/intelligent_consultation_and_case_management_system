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

  int get startMinutes {
    final parts = startTime.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
  }

  int get endMinutes {
    final parts = endTime.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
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
  final int? studentUserId;
  final String? studentName;
  final String? studentIdNumber;
  final String? program;

  // Category
  final String? categoryName;
  final String? createdAt;

  // Feedback status
  final bool hasFeedback;
  final double? feedbackRating;
  final String? feedbackComments;

  // Backend lifecycle flags
  final bool? canCancelBackend;
  final String? derivedStatusBackend;
  final String? cancellationBlockedReasonBackend;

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
    this.studentUserId,
    this.studentName,
    this.studentIdNumber,
    this.program,
    this.categoryName,
    this.createdAt,
    this.hasFeedback = false,
    this.feedbackRating,
    this.feedbackComments,
    this.canCancelBackend,
    this.derivedStatusBackend,
    this.cancellationBlockedReasonBackend,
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
      studentUserId: json['student_user_id'] is int
          ? json['student_user_id']
          : int.tryParse(json['student_user_id']?.toString() ?? ''),
      studentName: json['student_name'],
      studentIdNumber: json['student_id_number'],
      program: json['program'],
      categoryName: json['category_name'],
      createdAt: json['created_at']?.toString(),
      hasFeedback: json['has_feedback'] == true ||
          json['has_feedback'] == 1 ||
          json['feedback_id'] != null,
      feedbackRating: json['feedback_rating'] != null
          ? (json['feedback_rating'] as num).toDouble()
          : null,
      feedbackComments: json['feedback_comments']?.toString(),
      canCancelBackend: json['can_cancel'] as bool?,
      derivedStatusBackend: json['derived_status']?.toString(),
      cancellationBlockedReasonBackend: json['cancellation_blocked_reason']?.toString(),
    );
  }

  ConsultationModel copyWith({
    int? id,
    String? title,
    String? description,
    String? consultationDate,
    String? startTime,
    String? endTime,
    String? status,
    String? mode,
    String? meetingLinkOrVenue,
    String? rejectionReason,
    String? cancellationReason,
    String? lecturerName,
    String? lecturerTitle,
    String? officeLocation,
    String? studentName,
    String? studentIdNumber,
    String? program,
    String? categoryName,
    String? createdAt,
    bool? hasFeedback,
    double? feedbackRating,
    String? feedbackComments,
    bool? canCancelBackend,
    String? derivedStatusBackend,
    String? cancellationBlockedReasonBackend,
  }) {
    return ConsultationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      consultationDate: consultationDate ?? this.consultationDate,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      status: status ?? this.status,
      mode: mode ?? this.mode,
      meetingLinkOrVenue: meetingLinkOrVenue ?? this.meetingLinkOrVenue,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      lecturerName: lecturerName ?? this.lecturerName,
      lecturerTitle: lecturerTitle ?? this.lecturerTitle,
      officeLocation: officeLocation ?? this.officeLocation,
      studentName: studentName ?? this.studentName,
      studentIdNumber: studentIdNumber ?? this.studentIdNumber,
      program: program ?? this.program,
      categoryName: categoryName ?? this.categoryName,
      createdAt: createdAt ?? this.createdAt,
      hasFeedback: hasFeedback ?? this.hasFeedback,
      feedbackRating: feedbackRating ?? this.feedbackRating,
      feedbackComments: feedbackComments ?? this.feedbackComments,
      canCancelBackend: canCancelBackend ?? this.canCancelBackend,
      derivedStatusBackend: derivedStatusBackend ?? this.derivedStatusBackend,
      cancellationBlockedReasonBackend: cancellationBlockedReasonBackend ?? this.cancellationBlockedReasonBackend,
    );
  }

  String get formattedTimeRange {
    final start = startTime.length >= 5 ? startTime.substring(0, 5) : startTime;
    final end = endTime.length >= 5 ? endTime.substring(0, 5) : endTime;
    return '$start - $end';
  }

  int get startMinutes {
    final parts = startTime.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
  }

  int get endMinutes {
    final parts = endTime.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
  }

  DateTime? get scheduledStartDateTime {
    try {
      final dateClean = consultationDate.split('T')[0];
      final timeParts = startTime.split(':');
      if (timeParts.isEmpty) return null;
      final h = int.tryParse(timeParts[0]) ?? 0;
      final m = timeParts.length > 1 ? int.tryParse(timeParts[1]) ?? 0 : 0;
      final d = DateTime.parse(dateClean);
      // Store wall-clock Malaysia Time (MYT) in UTC container to match nowMYT without 8h timezone offset error
      return DateTime.utc(d.year, d.month, d.day, h, m);
    } catch (_) {
      return null;
    }
  }

  // Current wall-clock time in Asia/Kuala_Lumpur (UTC+8) stored in UTC container
  DateTime get nowMYT => DateTime.now().toUtc().add(const Duration(hours: 8));

  bool get isPastSession {
    final dt = scheduledStartDateTime;
    if (dt == null) return false;
    return nowMYT.isAfter(dt);
  }

  bool get isCancellationCutoffPassed {
    if (status == 'PENDING') return false;
    final dt = scheduledStartDateTime;
    if (dt == null) return false;
    final diffMinutes = dt.difference(nowMYT).inMinutes;
    return diffMinutes < 120; // within 2 hours for APPROVED bookings
  }

  bool get canCancel {
    if (canCancelBackend != null) return canCancelBackend!;
    if (status != 'PENDING' && status != 'APPROVED') return false;
    if (isPastSession) return false;
    if (isCancellationCutoffPassed) return false;
    return true;
  }

  String get displayStatus {
    if (derivedStatusBackend != null && derivedStatusBackend!.isNotEmpty) {
      // Map verbose derived statuses back to clean display labels
      if (derivedStatusBackend == 'Awaiting Session Confirmation') {
        return 'APPROVED';
      }
      return derivedStatusBackend!;
    }
    return status;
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
