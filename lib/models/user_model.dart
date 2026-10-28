enum UserRole {
  student,
  lecturer,
  admin,
  unknown;

  static UserRole fromString(String? role) {
    if (role == null) return UserRole.unknown;
    switch (role.toUpperCase()) {
      case 'STUDENT':
        return UserRole.student;
      case 'LECTURER':
        return UserRole.lecturer;
      case 'ADMIN':
        return UserRole.admin;
      default:
        return UserRole.unknown;
    }
  }

  String toDbString() {
    switch (this) {
      case UserRole.student:
        return 'STUDENT';
      case UserRole.lecturer:
        return 'LECTURER';
      case UserRole.admin:
        return 'ADMIN';
      case UserRole.unknown:
        return 'STUDENT';
    }
  }

  String get displayName {
    switch (this) {
      case UserRole.student:
        return 'Student';
      case UserRole.lecturer:
        return 'Lecturer';
      case UserRole.admin:
        return 'Administrator';
      case UserRole.unknown:
        return 'User';
    }
  }
}

class UserModel {
  final int id;
  final String firebaseUid;
  final String email;
  final UserRole role;
  final String fullName;
  final String? phoneNumber;
  final String? profilePictureUrl;
  final String status;
  final Map<String, dynamic>? profileData;

  UserModel({
    required this.id,
    required this.firebaseUid,
    required this.email,
    required this.role,
    required this.fullName,
    this.phoneNumber,
    this.profilePictureUrl,
    this.status = 'ACTIVE',
    this.profileData,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      firebaseUid: json['firebase_uid'] ?? '',
      email: json['email'] ?? '',
      role: UserRole.fromString(json['role_name'] ?? json['role']),
      fullName: json['full_name'] ?? '',
      phoneNumber: json['phone_number'],
      profilePictureUrl: json['profile_picture_url'],
      status: json['status'] ?? 'ACTIVE',
      profileData: json['profile'] is Map<String, dynamic> ? json['profile'] : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'firebase_uid': firebaseUid,
      'email': email,
      'role': role.toDbString(),
      'full_name': fullName,
      'phone_number': phoneNumber,
      'profile_picture_url': profilePictureUrl,
      'status': status,
      'profile': profileData,
    };
  }

  UserModel copyWith({
    int? id,
    String? firebaseUid,
    String? email,
    UserRole? role,
    String? fullName,
    String? phoneNumber,
    String? profilePictureUrl,
    String? status,
    Map<String, dynamic>? profileData,
  }) {
    return UserModel(
      id: id ?? this.id,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      email: email ?? this.email,
      role: role ?? this.role,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
      status: status ?? this.status,
      profileData: profileData ?? this.profileData,
    );
  }
}
