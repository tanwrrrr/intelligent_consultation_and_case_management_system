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
  }) async {
    await _apiClient.post(
      ApiConstants.expertise,
      body: {
        'category_id': categoryId,
        'expertise_name': expertiseName,
        'proficiency_level': proficiencyLevel,
      },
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

  Future<void> updateUserStatus(int userId, String status) async {
    await _apiClient.put('${ApiConstants.adminProfile}/users/$userId/status', body: {'status': status});
  }

  Future<Map<String, dynamic>> adminCreateUser(Map<String, dynamic> data) async {
    final response = await _apiClient.post(ApiConstants.adminUsers, body: data);
    return response['user'] as Map<String, dynamic>? ?? {};
  }

  Future<void> adminUpdateUser(int userId, Map<String, dynamic> data) async {
    await _apiClient.put('${ApiConstants.adminUsers}/$userId', body: data);
  }

  Future<void> adminDeleteUser(int userId) async {
    await _apiClient.delete('${ApiConstants.adminUsers}/$userId');
  }
}

