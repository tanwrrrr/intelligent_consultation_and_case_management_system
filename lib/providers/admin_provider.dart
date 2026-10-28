import 'package:flutter/material.dart';
import '../services/admin_service.dart';

class AdminProvider extends ChangeNotifier {
  final AdminService _adminService;

  bool _isLoading = false;
  String? _errorMessage;

  List<Map<String, dynamic>> _consultations = [];
  List<Map<String, dynamic>> _cases = [];
  List<Map<String, dynamic>> _feedbackList = [];
  Map<String, dynamic> _weights = {};

  AdminProvider(this._adminService);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<Map<String, dynamic>> get consultations => _consultations;
  List<Map<String, dynamic>> get cases => _cases;
  List<Map<String, dynamic>> get feedbackList => _feedbackList;
  Map<String, dynamic> get weights => _weights;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchConsultations({String? status, String? mode, String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _consultations = await _adminService.getAdminConsultations(status: status, mode: mode, search: search);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCases({String? status, String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _cases = await _adminService.getAdminCases(status: status, search: search);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchFeedback({String? rating, String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _feedbackList = await _adminService.getAdminFeedback(rating: rating, search: search);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchWeights() async {
    try {
      _weights = await _adminService.getRecommendationWeights();
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<bool> updateWeights({
    required double expertiseWeight,
    required double availabilityWeight,
    required double ratingWeight,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _adminService.updateRecommendationWeights(
        expertiseWeight: expertiseWeight,
        availabilityWeight: availabilityWeight,
        ratingWeight: ratingWeight,
      );
      await fetchWeights();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
