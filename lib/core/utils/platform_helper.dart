import 'package:flutter/foundation.dart';

class PlatformHelper {
  static bool get isWeb => kIsWeb;
  
  static bool get isMobile => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  
  static bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String get platformName {
    if (kIsWeb) return 'Web';
    if (isAndroid) return 'Android';
    return defaultTargetPlatform.name;
  }
}
