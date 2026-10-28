import 'package:flutter/foundation.dart';

class ApiConstants {
  // ─── REAL DEVICE IP ─────────────────────────────────────────────────────────
  // When testing on a physical Android phone (not emulator), set this to your
  // computer's LAN IP (run `ipconfig` on Windows and find IPv4 Address).
  // Set _usePhysicalDevice = true to use this IP.
  static const bool _usePhysicalDevice = true;
  static const String _physicalDeviceIp = '192.168.0.128';
  // ─────────────────────────────────────────────────────────────────────────────

  static String get baseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:5000/api';
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      // Use LAN IP for real device, 10.0.2.2 for emulator
      if (_usePhysicalDevice) {
        return 'http://$_physicalDeviceIp:5000/api';
      }
      return 'http://10.0.2.2:5000/api';
    } else {
      return 'http://127.0.0.1:5000/api';
    }
  }

  // Health
  static const String health = '/health';

  // Auth
  static const String registerSync = '/auth/register-sync';
  static const String loginSync = '/auth/login-sync';
  static const String me = '/auth/me';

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

