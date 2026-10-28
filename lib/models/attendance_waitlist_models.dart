class AttendanceModel {
  final int id;
  final int consultationId;
  final String status; // ATTENDED, STUDENT_NO_SHOW, LECTURER_NO_SHOW, CANCELLED
  final String? remarks;
  final String? recordedByName;
  final String? recordedAt;

  // Consultation Details
  final String? consultationTitle;
  final String? consultationDate;
  final String? startTime;
  final String? endTime;

  // People info
  final String? studentName;
  final String? studentIdNumber;
  final String? program;
  final String? lecturerName;
  final String? lecturerTitle;
  final String? department;

  AttendanceModel({
    required this.id,
    required this.consultationId,
    required this.status,
    this.remarks,
    this.recordedByName,
    this.recordedAt,
    this.consultationTitle,
    this.consultationDate,
    this.startTime,
    this.endTime,
    this.studentName,
    this.studentIdNumber,
    this.program,
    this.lecturerName,
    this.lecturerTitle,
    this.department,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      consultationId: json['consultation_id'] is int
          ? json['consultation_id']
          : int.tryParse(json['consultation_id']?.toString() ?? '0') ?? 0,
      status: (json['status'] ?? 'ATTENDED').toString().toUpperCase(),
      remarks: json['remarks'],
      recordedByName: json['recorded_by_name'],
      recordedAt: json['recorded_at']?.toString(),
      consultationTitle: json['consultation_title'],
      consultationDate: json['consultation_date']?.toString(),
      startTime: json['start_time']?.toString(),
      endTime: json['end_time']?.toString(),
      studentName: json['student_name'],
      studentIdNumber: json['student_id_number'],
      program: json['program'],
      lecturerName: json['lecturer_name'],
      lecturerTitle: json['lecturer_title'],
      department: json['department'],
    );
  }
}

class AttendanceStatsModel {
  final int totalRecorded;
  final int attendedCount;
  final int noShowCount;
  final double attendanceRate;

  AttendanceStatsModel({
    required this.totalRecorded,
    required this.attendedCount,
    required this.noShowCount,
    required this.attendanceRate,
  });

  factory AttendanceStatsModel.fromJson(Map<String, dynamic> json) {
    return AttendanceStatsModel(
      totalRecorded: json['total_recorded'] is int
          ? json['total_recorded']
          : int.tryParse(json['total_recorded']?.toString() ?? '0') ?? 0,
      attendedCount: json['attended_count'] is int
          ? json['attended_count']
          : int.tryParse(json['attended_count']?.toString() ?? '0') ?? 0,
      noShowCount: json['no_show_count'] is int
          ? json['no_show_count']
          : int.tryParse(json['no_show_count']?.toString() ?? '0') ?? 0,
      attendanceRate: (json['attendance_rate'] is num ? json['attendance_rate'] as num : 100.0).toDouble(),
    );
  }
}

class WaitingListModel {
  final int id;
  final int studentProfileId;
  final int lecturerProfileId;
  final String preferredDate;
  final String preferredTimeStart;
  final String preferredTimeEnd;
  final String? categoryName;
  final String reason;
  final String status; // WAITING, OFFERED, ACCEPTED, REMOVED, EXPIRED
  final int queuePosition;
  final String? createdAt;

  // Student Info (for lecturer view)
  final String? studentName;
  final String? studentIdNumber;
  final String? program;

  // Lecturer Info (for student view)
  final String? lecturerName;
  final String? lecturerTitle;
  final String? department;

  WaitingListModel({
    required this.id,
    required this.studentProfileId,
    required this.lecturerProfileId,
    required this.preferredDate,
    required this.preferredTimeStart,
    required this.preferredTimeEnd,
    this.categoryName,
    required this.reason,
    required this.status,
    required this.queuePosition,
    this.createdAt,
    this.studentName,
    this.studentIdNumber,
    this.program,
    this.lecturerName,
    this.lecturerTitle,
    this.department,
  });

  factory WaitingListModel.fromJson(Map<String, dynamic> json) {
    return WaitingListModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      studentProfileId: json['student_profile_id'] is int
          ? json['student_profile_id']
          : int.tryParse(json['student_profile_id']?.toString() ?? '0') ?? 0,
      lecturerProfileId: json['lecturer_profile_id'] is int
          ? json['lecturer_profile_id']
          : int.tryParse(json['lecturer_profile_id']?.toString() ?? '0') ?? 0,
      preferredDate: json['preferred_date']?.toString() ?? '',
      preferredTimeStart: json['preferred_time_start']?.toString() ?? '',
      preferredTimeEnd: json['preferred_time_end']?.toString() ?? '',
      categoryName: json['category_name'],
      reason: json['reason'] ?? '',
      status: (json['status'] ?? 'WAITING').toString().toUpperCase(),
      queuePosition: json['queue_position'] is int
          ? json['queue_position']
          : int.tryParse(json['queue_position']?.toString() ?? '1') ?? 1,
      createdAt: json['created_at']?.toString(),
      studentName: json['student_name'],
      studentIdNumber: json['student_id_number'],
      program: json['program'],
      lecturerName: json['lecturer_name'],
      lecturerTitle: json['lecturer_title'],
      department: json['department'],
    );
  }
}
