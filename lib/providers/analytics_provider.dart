import 'package:flutter/foundation.dart';
import '../models/analytics_models.dart';
import '../services/analytics_service.dart';
import '../core/network/api_exception.dart';

class AnalyticsProvider extends ChangeNotifier {
  final AnalyticsService _service;

  bool _isLoading = false;
  String? _errorMessage;

  AdminSummaryModel? _adminSummary;
  List<LecturerWorkloadModel> _lecturerWorkload = [];
  FeedbackOverviewModel? _feedbackOverview;

  AnalyticsProvider(this._service);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  AdminSummaryModel? get adminSummary => _adminSummary;
  List<LecturerWorkloadModel> get lecturerWorkload => _lecturerWorkload;
  FeedbackOverviewModel? get feedbackOverview => _feedbackOverview;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    // Fetch each analytics dataset independently so one failure does not destroy the others
    await fetchAdminSummary();
    await fetchLecturerWorkload();
    await fetchFeedbackOverview();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchAdminSummary() async {
    debugPrint('[AnalyticsProvider] Fetching admin summary...');
    try {
      final summary = await _service.getAdminSummary();
      _adminSummary = summary;
      debugPrint(
        '[AnalyticsProvider] Admin summary parsed: '
        'users=${summary.users.total} '
        'consultations=${summary.consultations.total} '
        'pending=${summary.consultations.pending} '
        'completed=${summary.consultations.completed} '
        'compRate=${summary.consultations.completionRatePct}% '
        'cases=${summary.cases.total} '
        'openCases=${summary.cases.open + summary.cases.inProgress} '
        'avgRating=${summary.feedback.avgPlatformRating}',
      );
      notifyListeners();
    } catch (e, stack) {
      debugPrint('[AnalyticsProvider] Admin summary error: $e\n$stack');
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load dashboard data. Please try again.';
      notifyListeners();
    }
  }

  Future<void> fetchLecturerWorkload() async {
    debugPrint('[AnalyticsProvider] Fetching lecturer workload...');
    try {
      final list = await _service.getLecturerWorkload();
      _lecturerWorkload = list;
      debugPrint('[AnalyticsProvider] Lecturer workload result: ${list.length} lecturers parsed');
      notifyListeners();
    } catch (e, stack) {
      debugPrint('[AnalyticsProvider] Workload error: $e\n$stack');
      // Do not overwrite _adminSummary or kill the page if workload sub-query fails
      notifyListeners();
    }
  }

  Future<void> fetchFeedbackOverview() async {
    debugPrint('[AnalyticsProvider] Fetching feedback overview...');
    try {
      final fb = await _service.getFeedbackOverview();
      _feedbackOverview = fb;
      debugPrint('[AnalyticsProvider] Feedback overview result: ${fb.totalReviews} total reviews parsed');
      notifyListeners();
    } catch (e, stack) {
      debugPrint('[AnalyticsProvider] Feedback overview error: $e\n$stack');
      // Do not overwrite _adminSummary if feedback overview sub-query fails
      notifyListeners();
    }
  }

  // Alias for backward compatibility
  Future<void> refreshAdminSummary() => fetchAdminSummary();
  Future<void> refreshLecturerWorkload() => fetchLecturerWorkload();
}
