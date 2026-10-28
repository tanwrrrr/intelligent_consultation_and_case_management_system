import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../models/analytics_models.dart';

class AnalyticsService {
  final ApiClient _apiClient;

  AnalyticsService(this._apiClient);

  Future<AdminSummaryModel> getAdminSummary() async {
    final response = await _apiClient.get(ApiConstants.adminAnalytics);

    final data = response as Map<String, dynamic>;

    return AdminSummaryModel.fromJson(data);
  }

  Future<List<LecturerWorkloadModel>> getLecturerWorkload() async {
    final response = await _apiClient.get(ApiConstants.lecturerAnalytics);

    final data = response as Map<String, dynamic>;

    final rawList = data['lecturers'] as List<dynamic>? ?? [];

    return rawList
        .map(
          (e) => LecturerWorkloadModel.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Future<FeedbackOverviewModel> getFeedbackOverview() async {
    final response =
        await _apiClient.get('/analytics/feedback/overview');

    final data = response as Map<String, dynamic>;

    return FeedbackOverviewModel.fromJson(data);
  }
}