class TopicModel {
  final int id;
  final int categoryId;
  final String topicName;
  final String? facultyCode;
  final String? description;

  TopicModel({
    required this.id,
    required this.categoryId,
    required this.topicName,
    this.facultyCode,
    this.description,
  });

  factory TopicModel.fromJson(Map<String, dynamic> json) {
    return TopicModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      categoryId: json['category_id'] is int ? json['category_id'] : int.tryParse(json['category_id'].toString()) ?? 0,
      topicName: json['topic_name'] ?? json['name'] ?? '',
      facultyCode: json['faculty_code'],
      description: json['description'],
    );
  }
}

class CategoryModel {
  final int id;
  final String name;
  final String? description;
  final String? facultyCode;
  final String? academicField;
  final List<TopicModel> topics;
  final bool isActive;

  CategoryModel({
    required this.id,
    required this.name,
    this.description,
    this.facultyCode,
    this.academicField,
    this.topics = const [],
    this.isActive = true,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    var rawTopics = json['topics'];
    List<TopicModel> topicsList = [];
    if (rawTopics is List) {
      topicsList = rawTopics.map((t) => TopicModel.fromJson(t as Map<String, dynamic>)).toList();
    }

    return CategoryModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      description: json['description'],
      facultyCode: json['faculty_code'],
      academicField: json['academic_field'],
      topics: topicsList,
      isActive: json['is_active'] == 1 || json['is_active'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'faculty_code': facultyCode,
      'academic_field': academicField,
      'is_active': isActive ? 1 : 0,
    };
  }
}

class ExpertiseModel {
  final int id;
  final int categoryId;
  final String categoryName;
  final String expertiseName;
  final String proficiencyLevel; // BEGINNER, INTERMEDIATE, EXPERT

  ExpertiseModel({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.expertiseName,
    this.proficiencyLevel = 'EXPERT',
  });

  factory ExpertiseModel.fromJson(Map<String, dynamic> json) {
    return ExpertiseModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      categoryId: json['category_id'] is int ? json['category_id'] : int.tryParse(json['category_id'].toString()) ?? 0,
      categoryName: json['category_name'] ?? 'General',
      expertiseName: json['expertise_name'] ?? '',
      proficiencyLevel: json['proficiency_level'] ?? 'EXPERT',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category_id': categoryId,
      'category_name': categoryName,
      'expertise_name': expertiseName,
      'proficiency_level': proficiencyLevel,
    };
  }
}

class StudentProfileModel {
  final int? profileId;
  final int userId;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final String? profilePictureUrl;
  final String studentIdNumber;
  final String faculty;
  final String program;
  final int yearOfStudy;
  final String? academicInterests;

  StudentProfileModel({
    this.profileId,
    required this.userId,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    this.profilePictureUrl,
    required this.studentIdNumber,
    required this.faculty,
    required this.program,
    this.yearOfStudy = 1,
    this.academicInterests,
  });

  factory StudentProfileModel.fromJson(Map<String, dynamic> json) {
    return StudentProfileModel(
      profileId: json['profile_id'] ?? json['id'],
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      fullName: json['full_name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'],
      profilePictureUrl: json['profile_picture_url'],
      studentIdNumber: json['student_id_number'] ?? '',
      faculty: json['faculty'] ?? '',
      program: json['program'] ?? '',
      yearOfStudy: json['year_of_study'] is int ? json['year_of_study'] : int.tryParse(json['year_of_study']?.toString() ?? '1') ?? 1,
      academicInterests: json['academic_interests'],
    );
  }
}

class LecturerProfileModel {
  final int? profileId;
  final int userId;
  final String fullName;
  final String email;
  final String? phoneNumber;
  final String? profilePictureUrl;
  final String staffIdNumber;
  final String title;
  final String department;
  final String officeLocation;
  final String? biography;
  final double averageRating;
  final int totalReviews;
  final List<ExpertiseModel> expertise;

  LecturerProfileModel({
    this.profileId,
    required this.userId,
    required this.fullName,
    required this.email,
    this.phoneNumber,
    this.profilePictureUrl,
    required this.staffIdNumber,
    this.title = 'Dr.',
    required this.department,
    required this.officeLocation,
    this.biography,
    this.averageRating = 5.0,
    this.totalReviews = 0,
    this.expertise = const [],
  });

  factory LecturerProfileModel.fromJson(Map<String, dynamic> json) {
    var rawExp = json['expertise'];
    List<ExpertiseModel> expList = [];
    if (rawExp is List) {
      expList = rawExp.map((e) => ExpertiseModel.fromJson(e)).toList();
    }

    return LecturerProfileModel(
      profileId: json['profile_id'] ?? json['id'],
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id']?.toString() ?? '0') ?? 0,
      fullName: json['full_name'] ?? '',
      email: json['email'] ?? '',
      phoneNumber: json['phone_number'],
      profilePictureUrl: json['profile_picture_url'],
      staffIdNumber: json['staff_id_number'] ?? '',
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
