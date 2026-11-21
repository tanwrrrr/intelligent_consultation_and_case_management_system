class CaseModel {
  final int id;
  final String caseNumber;
  final String title;
  final String description;
  final String status; // OPEN, IN_PROGRESS, RESOLVED, CLOSED
  final String priority; // LOW, MEDIUM, HIGH, CRITICAL
  final int progressPercentage;
  final String? resolutionSummary;
  final int? initialConsultationId;
  final int? followupCount;

  // Visible to student (lecturer info)
  final String? lecturerName;
  final String? lecturerTitle;
  final String? department;

  // Visible to lecturer (student info)
  final String? studentName;
  final String? studentIdNumber;
  final String? program;
  final String? faculty;

  final int? studentUserId;
  final int? lecturerUserId;

  final String? categoryName;
  final String? createdAt;
  final String? updatedAt;

  CaseModel({
    required this.id,
    required this.caseNumber,
    required this.title,
    required this.description,
    required this.status,
    this.priority = 'MEDIUM',
    this.progressPercentage = 0,
    this.resolutionSummary,
    this.initialConsultationId,
    this.followupCount,
    this.lecturerName,
    this.lecturerTitle,
    this.department,
    this.studentName,
    this.studentIdNumber,
    this.program,
    this.faculty,
    this.studentUserId,
    this.lecturerUserId,
    this.categoryName,
    this.createdAt,
    this.updatedAt,
  });

  factory CaseModel.fromJson(Map<String, dynamic> json) {
    return CaseModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      caseNumber: json['case_number'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      status: (json['status'] ?? 'OPEN').toString().toUpperCase(),
      priority: (json['priority'] ?? 'MEDIUM').toString().toUpperCase(),
      progressPercentage: json['progress_percentage'] is int
          ? json['progress_percentage']
          : int.tryParse(json['progress_percentage']?.toString() ?? '0') ?? 0,
      resolutionSummary: json['resolution_summary'],
      initialConsultationId: json['initial_consultation_id'] is int
          ? json['initial_consultation_id']
          : int.tryParse(json['initial_consultation_id']?.toString() ?? ''),
      followupCount: json['followup_count'] is int
          ? json['followup_count']
          : int.tryParse(json['followup_count']?.toString() ?? '0') ?? 0,
      lecturerName: json['lecturer_name'],
      lecturerTitle: json['lecturer_title'],
      department: json['department'],
      studentName: json['student_name'],
      studentIdNumber: json['student_id_number'],
      program: json['program'],
      faculty: json['faculty'],
      studentUserId: json['student_user_id'] is int
          ? json['student_user_id']
          : int.tryParse(json['student_user_id']?.toString() ?? ''),
      lecturerUserId: json['lecturer_user_id'] is int
          ? json['lecturer_user_id']
          : int.tryParse(json['lecturer_user_id']?.toString() ?? ''),
      categoryName: json['category_name'],
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }
}

class FollowUpModel {
  final int id;
  final int caseId;
  final String title;
  final String notes;
  final String? actionItems;
  final int progressPercentage;
  final String? lecturerName;
  final int? consultationId;
  final String? createdAt;

  FollowUpModel({
    required this.id,
    required this.caseId,
    required this.title,
    required this.notes,
    this.actionItems,
    this.progressPercentage = 0,
    this.lecturerName,
    this.consultationId,
    this.createdAt,
  });

  factory FollowUpModel.fromJson(Map<String, dynamic> json) {
    return FollowUpModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      caseId: json['case_id'] is int ? json['case_id'] : int.tryParse(json['case_id'].toString()) ?? 0,
      title: json['title'] ?? '',
      notes: json['notes'] ?? '',
      actionItems: json['action_items'],
      progressPercentage: json['progress_percentage'] is int
          ? json['progress_percentage']
          : int.tryParse(json['progress_percentage']?.toString() ?? '0') ?? 0,
      lecturerName: json['lecturer_name'],
      consultationId: json['consultation_id'] is int
          ? json['consultation_id']
          : int.tryParse(json['consultation_id']?.toString() ?? ''),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class ConsultableStudent {
  final int studentProfileId;
  final String studentName;
  final String studentIdNumber;
  final String? program;
  final String? faculty;

  ConsultableStudent({
    required this.studentProfileId,
    required this.studentName,
    required this.studentIdNumber,
    this.program,
    this.faculty,
  });

  factory ConsultableStudent.fromJson(Map<String, dynamic> json) {
    return ConsultableStudent(
      studentProfileId: json['student_profile_id'] is int
          ? json['student_profile_id']
          : int.tryParse(json['student_profile_id'].toString()) ?? 0,
      studentName: json['student_name'] ?? '',
      studentIdNumber: json['student_id_number'] ?? '',
      program: json['program'],
      faculty: json['faculty'],
    );
  }
}
