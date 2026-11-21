import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConstants {
  // ─── REAL DEVICE IP ─────────────────────────────────────────────────────────
  // Default fallback IP if auto-discovery has not cached an IP yet.
  static const bool _usePhysicalDevice = bool.fromEnvironment(
    'USE_PHYSICAL_DEVICE',
    defaultValue: true,
  );
  static const String _defaultPhysicalDeviceIp = '192.168.0.110';
  static String _activeIp = _defaultPhysicalDeviceIp;

  /// Currently active backend IP address for real device.
  static String get activeIp => _activeIp;

  /// Dynamically updates the backend IP (e.g. from auto-discovery).
  static void setActiveIp(String ip) {
    if (ip.trim().isNotEmpty) {
      _activeIp = ip.trim();
    }
  }

  /// Restores any previously auto-discovered IP from persistent storage.
  static Future<void> initCachedIp() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('auto_discovered_backend_ip');
      if (cached != null && cached.isNotEmpty) {
        _activeIp = cached;
      }
    } catch (_) {}
  }
  // ─────────────────────────────────────────────────────────────────────────────

  static const String _defaultProdApiUrl = String.fromEnvironment(
    'PROD_API_URL',
    defaultValue: 'http://13.211.178.158/api',
  );

  static bool isProductionMode = const bool.fromEnvironment(
    'USE_PROD_API',
    defaultValue: true,
  );

  static bool get usesLocalDiscovery =>
      !kIsWeb &&
      !isProductionMode &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          (defaultTargetPlatform == TargetPlatform.android && _usePhysicalDevice));

  static String _activeProdApiUrl = _defaultProdApiUrl;
  static String get prodApiUrl => _activeProdApiUrl;
  static set prodApiUrl(String url) {
    final value = url.trim();
    if (value.isNotEmpty) {
      _activeProdApiUrl = value;
    }
  }

  static String get baseUrl {
    if (kIsWeb) {
      final origin = Uri.base;
      if (!origin.hasPort || origin.port == 80 || origin.port == 443) {
        return '${origin.origin}/api';
      }
      return '${origin.replace(port: 5000).origin}/api';
    }

    if (isProductionMode) {
      return _activeProdApiUrl;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final host = _usePhysicalDevice ? _activeIp : '10.0.2.2';
      return 'http://$host:5000/api';
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'http://$_activeIp:5000/api';
    }
    return 'http://localhost:5000/api';
  }

  // Health
  static const String health = '/health';

  // Auth
  static const String registerSync = '/auth/register-sync';
  static const String loginSync = '/auth/login-sync';
  static const String me = '/auth/me';
  static const String sendVerificationEmail = '/auth/send-verification-email';
  static const String sendPasswordResetEmail = '/auth/send-password-reset-email';
  static const String checkEligibility = '/auth/check-eligibility';

  // Institutional Directory
  static const String academicStructure = '/directory/academic-structure';
  static const String adminDirectory = '/admin/directory';
  static const String adminDirectoryStudent = '/admin/directory/student';
  static const String adminDirectoryLecturer = '/admin/directory/lecturer';
  static const String adminDirectoryImportCsv = '/admin/directory/import-csv';
  static const String adminDirectoryTemplate = '/admin/directory/template';
  static const String adminDirectoryTemplateExcel = '/admin/directory/template-excel';
  static const String adminDirectoryExport = '/admin/directory/export';


  // Profiles
  static const String studentProfile = '/profile/student';
  static const String lecturerProfile = '/profile/lecturer';
  static const String adminProfile = '/profile/admin';
  static const String categories = '/profile/categories';
  static const String expertise = '/profile/expertise';

  // Consultations & Slots
  static const String consultationSlots = '/consultations/slots';
  static const String consultations = '/consultations';
  static const String bookConsultation = '/consultations/book';
  static const String consultationStatus = '/consultations/{id}/status';
  static const String rescheduleConsultation = '/consultations/{id}/reschedule';

  // Cases & Follow-ups
  static const String cases = '/cases';
  static const String caseFollowups = '/cases/{id}/followups';
  static const String caseStatus = '/cases/{id}/status';

  // Messages & Files
  static const String messages = '/messages';
  static const String conversations = '/messages/conversations';

  // Recommendations
  static const String recommendations = '/recommendations/lecturers';

  // Attendance & Waiting List
  static const String attendance = '/attendance';
  static const String waitingList = '/waiting-list';

  // Feedback & Ratings
  static const String feedback = '/feedback';

  // Notifications
  static const String notifications = '/notifications';
  static const String fcmToken = '/notifications/fcm-token';

  // Analytics
  static const String adminAnalytics = '/analytics/admin/summary';
  static const String lecturerAnalytics = '/analytics/lecturer/workload';
  static const String analyticsExportExcel = '/analytics/export/excel';

  // Admin Management
  static const String adminUsers = '/profile/admin/users';
  static const String adminConsultations = '/consultations/admin/all';
  static const String adminCases = '/cases/admin/all';
  static const String adminFeedback = '/feedback/admin/all';
  static const String recommendationWeights = '/recommendations/weights';

  // Admin Real-Time SSE
  static const String adminEventsTicket = '/admin/events/ticket';
  static const String adminEvents = '/admin/events';
}
