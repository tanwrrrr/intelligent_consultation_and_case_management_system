import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/case_models.dart';

class CaseService {
  final ApiClient _apiClient;
  CaseService(this._apiClient);

  Future<List<CaseModel>> getCases({String? status}) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty && status != 'ALL') {
      query['status'] = status;
    }
    final response = await _apiClient.get(ApiConstants.cases, queryParams: query);
    final list = response['cases'] as List? ?? [];
    return list.map((c) => CaseModel.fromJson(c)).toList();
  }

  Future<Map<String, dynamic>> getCaseDetail(int caseId) async {
    final response = await _apiClient.get('${ApiConstants.cases}/$caseId');
    return {
      'case': CaseModel.fromJson(response['case'] as Map<String, dynamic>),
      'followups': ((response['followups'] as List?) ?? [])
          .map((f) => FollowUpModel.fromJson(f))
          .toList(),
    };
  }

  Future<void> createCase(Map<String, dynamic> data) async {
    await _apiClient.post(ApiConstants.cases, body: data);
  }

  Future<void> updateCaseStatus(
    int caseId, {
    required String status,
    String? resolutionSummary,
    int? progressPercentage,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (resolutionSummary != null) body['resolution_summary'] = resolutionSummary;
    if (progressPercentage != null) body['progress_percentage'] = progressPercentage;
    await _apiClient.put('${ApiConstants.cases}/$caseId/status', body: body);
  }

  Future<void> addFollowup(
    int caseId, {
    required String title,
    required String notes,
    String? actionItems,
    int progressPercentage = 0,
    int? consultationId,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'notes': notes,
      'progress_percentage': progressPercentage,
    };
    if (actionItems != null && actionItems.isNotEmpty) body['action_items'] = actionItems;
    if (consultationId != null) body['consultation_id'] = consultationId;
    await _apiClient.post('${ApiConstants.cases}/$caseId/followups', body: body);
  }

  Future<List<FollowUpModel>> getFollowups(int caseId) async {
    final response = await _apiClient.get('${ApiConstants.cases}/$caseId/followups');
    final list = response['followups'] as List? ?? [];
    return list.map((f) => FollowUpModel.fromJson(f)).toList();
  }

  Future<List<ConsultableStudent>> getConsultableStudents() async {
    final response = await _apiClient.get('${ApiConstants.cases}/students');
    final list = response['students'] as List? ?? [];
    return list.map((s) => ConsultableStudent.fromJson(s)).toList();
  }
}
