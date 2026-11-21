import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/profile_models.dart';

class ProfileService {
  final ApiClient _apiClient;

  ProfileService(this._apiClient);

  Future<List<CategoryModel>> getCategories() async {
    final response = await _apiClient.get(ApiConstants.categories);
    final list = response['categories'] as List? ?? [];
    return list.map((c) => CategoryModel.fromJson(c)).toList();
  }

  Future<StudentProfileModel> getStudentProfile() async {
    final response = await _apiClient.get(ApiConstants.studentProfile);
    return StudentProfileModel.fromJson(response['profile']);
  }

  Future<void> updateStudentProfile(Map<String, dynamic> data) async {
    await _apiClient.put(ApiConstants.studentProfile, body: data);
  }

  Future<LecturerProfileModel> getLecturerProfile() async {
    final response = await _apiClient.get(ApiConstants.lecturerProfile);
    return LecturerProfileModel.fromJson(response['profile']);
  }

  Future<void> updateLecturerProfile(Map<String, dynamic> data) async {
    await _apiClient.put(ApiConstants.lecturerProfile, body: data);
  }

  Future<void> addExpertise({
    required int categoryId,
    required String expertiseName,
    required String proficiencyLevel,
    int? topicId,
  }) async {
    final body = <String, dynamic>{
      'category_id': categoryId,
      'expertise_name': expertiseName,
      'proficiency_level': proficiencyLevel,
    };
    if (topicId != null) {
      body['topic_id'] = topicId;
    }
    await _apiClient.post(
      ApiConstants.expertise,
      body: body,
    );
  }

  Future<void> deleteExpertise(int expertiseId) async {
    await _apiClient.delete('${ApiConstants.expertise}/$expertiseId');
  }

  Future<List<Map<String, dynamic>>> getAdminUsers({
    String? role,
    String? status,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (role != null) query['role'] = role;
    if (status != null) query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get('${ApiConstants.adminProfile}/users', queryParams: query);
    final list = response['users'] as List? ?? [];
    return List<Map<String, dynamic>>.from(list);
  }

  Future<Map<String, dynamic>> updateUserStatus(int userId, String status) async {
    final response = await _apiClient.put('${ApiConstants.adminProfile}/users/$userId/status', body: {'status': status});
    return response is Map<String, dynamic> ? response : {};
  }

  Future<Map<String, dynamic>> adminCreateUser(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.adminUsers, body: data);
    return response['user'] as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> resendInvitation(int userId) async {
    final response = await _apiClient.post('${ApiConstants.adminUsers}/$userId/resend-invitation', body: {});
    return response as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> adminUpdateUser(int userId, Map<String, dynamic> data) async {
    final response = await _apiClient.put('${ApiConstants.adminUsers}/$userId', body: data);
    return response is Map<String, dynamic> ? response : {};
  }

  Future<void> adminDeleteUser(int userId) async {
    await _apiClient.delete('${ApiConstants.adminUsers}/$userId');
  }

  // ─── INSTITUTIONAL DIRECTORY ─────────────────────────────────────────────

  Future<Map<String, dynamic>> getAcademicStructure() async {
    final response = await _apiClient.get(ApiConstants.academicStructure);
    return response is Map<String, dynamic> ? response : {};
  }

  Future<List<Map<String, dynamic>>> getInstitutionalDirectory({
    String? role,
    String? status,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (role != null) query['role'] = role;
    if (status != null) query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;

    final response = await _apiClient.get(ApiConstants.adminDirectory, queryParams: query);
    final list = response['directory'] as List? ?? [];
    return List<Map<String, dynamic>>.from(list);
  }

  Future<Map<String, dynamic>> addDirectoryStudent(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.adminDirectoryStudent, body: data);
    return response is Map<String, dynamic> ? response : {};
  }

  Future<Map<String, dynamic>> addDirectoryLecturer(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.adminDirectoryLecturer, body: data);
    return response is Map<String, dynamic> ? response : {};
  }

  Future<Map<String, dynamic>> importDirectoryCsv({
    required List<int> fileBytes,
    required String filename,
    required String role,
  }) async {
    final response = await _apiClient.postMultipart(
      ApiConstants.adminDirectoryImportCsv,
      fileBytes: fileBytes,
      filename: filename,
      fileField: 'file',
      fields: {'role': role},
    );
    return response is Map<String, dynamic> ? response : {};
  }

  Future<void> updateDirectoryEntry(int entryId, Map<String, dynamic> data) async {
    await _apiClient.put('${ApiConstants.adminDirectory}/$entryId', body: data);
  }

  Future<void> toggleDirectoryStatus(int entryId, String status) async {
    await _apiClient.patch('${ApiConstants.adminDirectory}/$entryId/status', body: {'status': status});
  }
}

