import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'core/theme/app_theme.dart';
import 'core/network/api_client.dart';
import 'core/routes/app_router.dart';
import 'core/routes/url_strategy.dart';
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
import 'core/constants/api_constants.dart';
import 'core/network/backend_discovery_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureUrlStrategy();
  if (ApiConstants.usesLocalDiscovery) {
    await ApiConstants.initCachedIp();
    BackendDiscoveryService.probeOrDiscover();
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    if (!kIsWeb) {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('[FCM] Foreground notification: ${message.notification?.title}');
        NotificationProvider.instance?.onPushReceived(
          title: message.notification?.title ?? message.data['title']?.toString(),
          body: message.notification?.body ?? message.data['body']?.toString(),
        );
        MessageProvider.instance?.refreshActiveChatSilent();
        MessageProvider.instance?.fetchConversations(silent: true);
      });
    }
  } catch (e) {
    debugPrint('Firebase initialization notice: $e');
  }
  runApp(const IntelligentConsultationApp());
}

final ApiClient _sharedApiClient = ApiClient();

class IntelligentConsultationApp extends StatelessWidget {
  const IntelligentConsultationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(apiClient: _sharedApiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileProvider(ProfileService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => ConsultationProvider(ConsultationService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => CaseProvider(CaseService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => MessageProvider(MessageService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => RecommendationProvider(RecommendationService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AttendanceWaitlistProvider(AttendanceWaitlistService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => FeedbackProvider(FeedbackService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(NotificationService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AnalyticsProvider(AnalyticsService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminProvider(AdminService(_sharedApiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminRealtimeProvider(AdminRealtimeService(_sharedApiClient)),
        ),
      ],
      child: MaterialApp(
        title: 'Intelligent Consultation & Case Management System',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        navigatorKey: AppRouter.navigatorKey,
        onGenerateRoute: AppRouter.onGenerateRoute,
      ),
    );
  }
}
