import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/theme/app_theme.dart';
import 'core/network/api_client.dart';
import 'services/profile_service.dart';
import 'services/consultation_service.dart';
import 'services/case_service.dart';
import 'services/message_service.dart';
import 'services/recommendation_service.dart';
import 'services/attendance_waitlist_service.dart';
import 'services/feedback_service.dart';
import 'services/notification_service.dart';
import 'services/analytics_service.dart';
import 'services/admin_service.dart';
import 'services/realtime/admin_realtime_service.dart';
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/consultation_provider.dart';
import 'providers/case_provider.dart';
import 'providers/message_provider.dart';
import 'providers/recommendation_provider.dart';
import 'providers/attendance_waitlist_provider.dart';
import 'providers/feedback_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/analytics_provider.dart';
import 'providers/admin_provider.dart';
import 'providers/admin_realtime_provider.dart';
import 'screens/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize Firebase if google-services.json is present.
  // The app will continue in dev-token mode if Firebase is not configured.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // No google-services.json — running in backend-only dev mode.
  }
  runApp(const IntelligentConsultationApp());
}

class IntelligentConsultationApp extends StatelessWidget {
  const IntelligentConsultationApp({super.key});

  @override
  Widget build(BuildContext context) {
    final apiClient = ApiClient();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(apiClient: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileProvider(ProfileService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => ConsultationProvider(ConsultationService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => CaseProvider(CaseService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => MessageProvider(MessageService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => RecommendationProvider(RecommendationService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AttendanceWaitlistProvider(AttendanceWaitlistService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => FeedbackProvider(FeedbackService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(NotificationService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AnalyticsProvider(AnalyticsService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminProvider(AdminService(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminRealtimeProvider(AdminRealtimeService(apiClient)),
        ),
      ],
      child: MaterialApp(
        title: 'Intelligent Consultation & Case Management System',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}
