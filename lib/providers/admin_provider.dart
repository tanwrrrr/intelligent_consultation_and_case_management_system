import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../core/network/api_exception.dart';

class AdminProvider extends ChangeNotifier {
  final AdminService _adminService;

  // Per-data-type loading states (no more shared _isLoading race condition)
  bool _isLoadingConsultations = false;
  bool _isLoadingCases = false;
  bool _isLoadingFeedback = false;
  bool _isLoadingWeights = false;

  String? _consultationsError;
  String? _casesError;
  String? _feedbackError;
  String? _weightsError;

  List<Map<String, dynamic>> _consultations = [];
  List<Map<String, dynamic>> _cases = [];
  List<Map<String, dynamic>> _feedbackList = [];
  Map<String, dynamic> _weights = {};

  AdminProvider(this._adminService);

  // Per-type getters
  bool get isLoadingConsultations => _isLoadingConsultations;
  bool get isLoadingCases => _isLoadingCases;
  bool get isLoadingFeedback => _isLoadingFeedback;
  bool get isLoadingWeights => _isLoadingWeights;

  String? get consultationsError => _consultationsError;
  String? get casesError => _casesError;
  String? get feedbackError => _feedbackError;
  String? get weightsError => _weightsError;

  // Legacy combined getters for backward compatibility with any shared consumer
  bool get isLoading => _isLoadingConsultations || _isLoadingCases || _isLoadingFeedback;
  String? get errorMessage => _consultationsError ?? _casesError ?? _feedbackError;

  List<Map<String, dynamic>> get consultations => _consultations;
  List<Map<String, dynamic>> get cases => _cases;
  List<Map<String, dynamic>> get feedbackList => _feedbackList;
  Map<String, dynamic> get weights => _weights;

  void clearError() {
    _consultationsError = null;
    _casesError = null;
    _feedbackError = null;
    _weightsError = null;
    notifyListeners();
  }

  Future<void> fetchConsultations({String? status, String? mode, String? search, bool silent = false}) async {
    if (!silent && _isLoadingConsultations) return; // Guard against overlapping fetches
    if (!silent) {
      _isLoadingConsultations = true;
      _consultationsError = null;
      notifyListeners();
    }
    try {
      _consultations = await _adminService.getAdminConsultations(
        status: status, mode: mode, search: search,
      );
      _consultationsError = null;
    } catch (e) {
      if (!silent) {
        _consultationsError = e is ApiException
            ? e.userFriendlyMessage
            : 'Unable to load consultations. Please try again.';
      }
    } finally {
      if (!silent) {
        _isLoadingConsultations = false;
      }
      notifyListeners();
    }
  }

  Future<void> fetchCases({String? status, String? search, bool silent = false}) async {
    if (!silent && _isLoadingCases) return; // Guard against overlapping fetches
    if (!silent) {
      _isLoadingCases = true;
      _casesError = null;
      notifyListeners();
    }
    try {
      _cases = await _adminService.getAdminCases(status: status, search: search);
      _casesError = null;
    } catch (e) {
      if (!silent) {
        _casesError = e is ApiException
            ? e.userFriendlyMessage
            : 'Unable to load cases. Please try again.';
      }
    } finally {
      if (!silent) {
        _isLoadingCases = false;
      }
      notifyListeners();
    }
  }

  Future<void> fetchFeedback({String? rating, String? search, bool silent = false}) async {
    if (!silent && _isLoadingFeedback) return; // Guard against overlapping fetches
    if (!silent) {
      _isLoadingFeedback = true;
      _feedbackError = null;
      notifyListeners();
    }
    try {
      _feedbackList = await _adminService.getAdminFeedback(rating: rating, search: search);
      _feedbackError = null;
    } catch (e) {
      if (!silent) {
        _feedbackError = e is ApiException
            ? e.userFriendlyMessage
            : 'Unable to load feedback. Please try again.';
      }
    } finally {
      if (!silent) {
        _isLoadingFeedback = false;
      }
      notifyListeners();
    }
  }

  Future<void> fetchWeights() async {
    _isLoadingWeights = true;
    _weightsError = null;
    notifyListeners();
    try {
      _weights = await _adminService.getRecommendationWeights();
    } catch (e) {
      _weightsError = e is ApiException
          ? e.userFriendlyMessage
          : 'Unable to load recommendation weights. Please try again.';
    } finally {
      _isLoadingWeights = false;
      notifyListeners();
    }
  }

  Future<bool> updateWeights({
    required double expertiseWeight,
    required double availabilityWeight,
    required double ratingWeight,
  }) async {
    _isLoadingWeights = true;
    _weightsError = null;
    notifyListeners();
    try {
      await _adminService.updateRecommendationWeights(
        expertiseWeight: expertiseWeight,
        availabilityWeight: availabilityWeight,
        ratingWeight: ratingWeight,
      );
      await fetchWeights();
      return true;
    } catch (e) {
      _weightsError = e is ApiException
          ? e.userFriendlyMessage
          : 'Unable to update weights. Please try again.';
      _isLoadingWeights = false;
      notifyListeners();
      return false;
    }
  }
}
