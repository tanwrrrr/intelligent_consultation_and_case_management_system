import 'package:flutter/material.dart';
import '../models/profile_models.dart';
import '../services/profile_service.dart';
import '../core/network/api_exception.dart';

class ProfileProvider extends ChangeNotifier {
  final ProfileService _profileService;

  bool _isLoading = false;
  String? _errorMessage;
  
  List<CategoryModel> _categories = [];
  StudentProfileModel? _studentProfile;
  LecturerProfileModel? _lecturerProfile;
  List<Map<String, dynamic>> _adminUsers = [];
  List<Map<String, dynamic>> _directoryEntries = [];
  Map<String, dynamic> _academicStructure = {};

  ProfileProvider(this._profileService);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<CategoryModel> get categories => _categories;
  StudentProfileModel? get studentProfile => _studentProfile;
  LecturerProfileModel? get lecturerProfile => _lecturerProfile;
  List<Map<String, dynamic>> get adminUsers => _adminUsers;
  List<Map<String, dynamic>> get directoryEntries => _directoryEntries;
  Map<String, dynamic> get academicStructure => _academicStructure;

  Future<void> fetchCategories() async {
    try {
      _categories = await _profileService.getCategories();
      notifyListeners();
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load categories. Please try again.';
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
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load profile. Please try again.';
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
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to update profile. Please try again.';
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
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load profile. Please try again.';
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
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to update profile. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> addExpertise({
    required int categoryId,
    required String expertiseName,
    required String proficiencyLevel,
    int? topicId,
  }) async {
    try {
      await _profileService.addExpertise(
        categoryId: categoryId,
        expertiseName: expertiseName,
        proficiencyLevel: proficiencyLevel,
        topicId: topicId,
      );
      await fetchLecturerProfile();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to add expertise. Please try again.';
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
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to delete expertise. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchAdminUsers({String? role, String? status, String? search, bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      _adminUsers = await _profileService.getAdminUsers(role: role, status: status, search: search);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load users. Please try again.';
      _isLoading = false;
      notifyListeners();
    }
  }

  void applyRealtimeUserStatus(int userId, String status) {
    final idx = _adminUsers.indexWhere((u) => u['id'] == userId);
    if (idx != -1) {
      if (_adminUsers[idx]['status'] != status) {
        _adminUsers[idx] = Map<String, dynamic>.from(_adminUsers[idx])..['status'] = status;
        notifyListeners();
      }
    }
  }

  Future<bool> updateUserStatus(int userId, String status) async {
    try {
      await _profileService.updateUserStatus(userId, status);
      final idx = _adminUsers.indexWhere((u) => u['id'] == userId);
      if (idx != -1) {
        _adminUsers[idx] = Map<String, dynamic>.from(_adminUsers[idx])..['status'] = status;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to update user status. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> adminCreateUser(Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      await _profileService.adminCreateUser(data);
      await fetchAdminUsers(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to create user. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> resendInvitation(int userId) async {
    _errorMessage = null;
    try {
      await _profileService.resendInvitation(userId);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to resend invitation. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> adminUpdateUser(int userId, Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      final res = await _profileService.adminUpdateUser(userId, data);
      final updatedUser = res['user'] as Map<String, dynamic>?;
      final idx = _adminUsers.indexWhere((u) => u['id'] == userId);
      if (idx != -1) {
        if (updatedUser != null && updatedUser.isNotEmpty) {
          _adminUsers[idx] = Map<String, dynamic>.from(_adminUsers[idx])..addAll(updatedUser);
        } else {
          _adminUsers[idx] = Map<String, dynamic>.from(_adminUsers[idx])
            ..addAll({
              if (data['full_name'] != null) 'full_name': data['full_name'],
              if (data['phone_number'] != null) 'phone_number': data['phone_number'],
              if (data['status'] != null) 'status': data['status'],
              if (data['role'] != null) 'role_name': data['role'],
              if (data['faculty'] != null) 'faculty': data['faculty'],
              if (data['program'] != null) 'program': data['program'],
              if (data['year_of_study'] != null) 'year_of_study': data['year_of_study'],
              if (data['campus'] != null) 'campus': data['campus'],
              if (data['academic_title'] != null) 'academic_title': data['academic_title'],
              if (data['department'] != null) 'department': data['department'],
              if (data['office_location'] != null) 'office_location': data['office_location'],
            });
        }
      }
      // Also sync directoryEntries if present
      final userEmail = updatedUser?['email'] ?? (_adminUsers.isNotEmpty && idx != -1 ? _adminUsers[idx]['email'] : null);
      if (userEmail != null) {
        final dirIdx = _directoryEntries.indexWhere((e) => e['email'] == userEmail || e['user_id'] == userId);
        if (dirIdx != -1) {
          _directoryEntries[dirIdx] = Map<String, dynamic>.from(_directoryEntries[dirIdx])
            ..addAll({
              if (data['full_name'] != null) 'full_name': data['full_name'],
              if (data['faculty'] != null) 'faculty': data['faculty'],
              if (data['program'] != null) 'program': data['program'],
              if (data['department'] != null) 'department': data['department'],
              if (data['campus'] != null) 'campus': data['campus'],
              if (data['year_of_study'] != null) 'year_of_study': data['year_of_study'],
              if (data['academic_title'] != null) 'academic_title': data['academic_title'],
            });
        }
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to update user. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> adminDeleteUser(int userId) async {
    _errorMessage = null;
    try {
      await _profileService.adminDeleteUser(userId);
      _adminUsers = _adminUsers.where((u) => u['id'] != userId).toList();
      notifyListeners();
      await fetchAdminUsers(silent: true);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to delete user. Please try again.';
      notifyListeners();
      return false;
    }
  }

  // ─── INSTITUTIONAL DIRECTORY ─────────────────────────────────────────────

  Future<void> fetchAcademicStructure() async {
    try {
      _academicStructure = await _profileService.getAcademicStructure();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> fetchInstitutionalDirectory({
    String? role,
    String? status,
    String? search,
    bool silent = false,
  }) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _directoryEntries = await _profileService.getInstitutionalDirectory(
        role: role,
        status: status,
        search: search,
      );
      _errorMessage = null;
    } catch (e) {
      if (!silent) {
        _errorMessage = e is ApiException ? e.userFriendlyMessage : 'Unable to load institutional directory.';
      }
    } finally {
      if (!silent) _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addDirectoryStudent(Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      final res = await _profileService.addDirectoryStudent(data);
      if (res.isNotEmpty) {
        _directoryEntries.insert(0, res);
      } else {
        await fetchInstitutionalDirectory(silent: true);
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Failed to pre-register student: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  Future<bool> addDirectoryLecturer(Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      final res = await _profileService.addDirectoryLecturer(data);
      if (res.isNotEmpty) {
        _directoryEntries.insert(0, res);
      } else {
        await fetchInstitutionalDirectory(silent: true);
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Failed to pre-register lecturer: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  Future<Map<String, dynamic>> importDirectoryCsv({
    required List<int> fileBytes,
    required String filename,
    required String role,
  }) async {
    _errorMessage = null;
    try {
      final res = await _profileService.importDirectoryCsv(
        fileBytes: fileBytes,
        filename: filename,
        role: role,
      );
      await fetchInstitutionalDirectory(silent: true);
      return res;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return {'imported_count': 0, 'error': e.message};
    } catch (e) {
      _errorMessage = 'CSV import failed: ${e.toString()}';
      notifyListeners();
      return {'imported_count': 0, 'error': e.toString()};
    }
  }

  Future<bool> updateDirectoryEntry(int entryId, Map<String, dynamic> data) async {
    _errorMessage = null;
    try {
      await _profileService.updateDirectoryEntry(entryId, data);
      final idx = _directoryEntries.indexWhere((e) => e['id'] == entryId);
      if (idx != -1) {
        _directoryEntries[idx] = Map<String, dynamic>.from(_directoryEntries[idx])..addAll(data);
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Update failed: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleDirectoryStatus(int entryId, String status) async {
    try {
      await _profileService.toggleDirectoryStatus(entryId, status);
      final idx = _directoryEntries.indexWhere((e) => e['id'] == entryId);
      if (idx != -1) {
        _directoryEntries[idx] = Map<String, dynamic>.from(_directoryEntries[idx])..['status'] = status;
      }
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Status update failed: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
