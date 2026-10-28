import 'package:flutter/material.dart';
import '../models/profile_models.dart';
import '../services/profile_service.dart';

class ProfileProvider extends ChangeNotifier {
  final ProfileService _profileService;

  bool _isLoading = false;
  String? _errorMessage;
  
  List<CategoryModel> _categories = [];
  StudentProfileModel? _studentProfile;
  LecturerProfileModel? _lecturerProfile;
  List<Map<String, dynamic>> _adminUsers = [];

  ProfileProvider(this._profileService);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CategoryModel> get categories => _categories;
  StudentProfileModel? get studentProfile => _studentProfile;
  LecturerProfileModel? get lecturerProfile => _lecturerProfile;
  List<Map<String, dynamic>> get adminUsers => _adminUsers;

  Future<void> fetchCategories() async {
    try {
      _categories = await _profileService.getCategories();
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> fetchStudentProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _studentProfile = await _profileService.getStudentProfile();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStudentProfile(Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _profileService.updateStudentProfile(data);
      await fetchStudentProfile();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchLecturerProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lecturerProfile = await _profileService.getLecturerProfile();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateLecturerProfile(Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _profileService.updateLecturerProfile(data);
      await fetchLecturerProfile();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> addExpertise({
    required int categoryId,
    required String expertiseName,
    required String proficiencyLevel,
  }) async {
    try {
      await _profileService.addExpertise(
        categoryId: categoryId,
        expertiseName: expertiseName,
        proficiencyLevel: proficiencyLevel,
      );
      await fetchLecturerProfile();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteExpertise(int expertiseId) async {
    try {
      await _profileService.deleteExpertise(expertiseId);
      await fetchLecturerProfile();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchAdminUsers({String? role, String? status, String? search}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _adminUsers = await _profileService.getAdminUsers(role: role, status: status, search: search);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateUserStatus(int userId, String status) async {
    try {
      await _profileService.updateUserStatus(userId, status);
      await fetchAdminUsers();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> adminCreateUser(Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _profileService.adminCreateUser(data);
      await fetchAdminUsers();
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

  Future<bool> adminUpdateUser(int userId, Map<String, dynamic> data) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _profileService.adminUpdateUser(userId, data);
      await fetchAdminUsers();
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

  Future<bool> adminDeleteUser(int userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _profileService.adminDeleteUser(userId);
      await fetchAdminUsers();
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

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
