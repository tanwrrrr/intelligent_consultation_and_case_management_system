import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/user_model.dart';
import 'notification_provider.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

class AuthProvider extends ChangeNotifier {
  final ApiClient _apiClient;
  
  AuthStatus _status = AuthStatus.initial;
  UserModel? _currentUser;
  String? _token;
  String? _errorMessage;

  /// Hook for notifying when a session has ended or expired to stop SSE/subscriptions
  VoidCallback? onSessionTerminated;

  AuthProvider({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient() {
    _apiClient.onRefreshToken = () => refreshToken(forceRefresh: true);
    _apiClient.onSessionExpired = (reason) => handleSessionExpired(reason);
  }

  AuthStatus get status => _status;
  UserModel? get currentUser => _currentUser;
  String? get token => _token;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _currentUser != null;
  UserRole get currentRole => _currentUser?.role ?? UserRole.unknown;

  ApiClient get apiClient => _apiClient;

  Future<String?> refreshToken({bool forceRefresh = false}) async {
    try {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser == null) return null;
      final freshToken = await fbUser.getIdToken(forceRefresh);
      if (freshToken != null && freshToken.isNotEmpty) {
        _token = freshToken;
        _apiClient.setAuthToken(freshToken);
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', freshToken);
        } catch (_) {}
        return freshToken;
      }
      return null;
    } catch (e) {
      debugPrint('[AuthProvider] Failed to refresh Firebase token: $e');
      return null;
    }
  }

  void handleSessionExpired(String reason) {
    debugPrint('[AuthProvider] Session expired handler invoked: $reason');
    _currentUser = null;
    _token = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = reason;
    _apiClient.setAuthToken(null);

    // Stop real-time SSE & background subscriptions
    onSessionTerminated?.call();
    NotificationProvider.instance?.resetOnLogout();

    // Sign out from Firebase Auth
    try {
      FirebaseAuth.instance.signOut();
    } catch (_) {}

    // Clear saved storage
    SharedPreferences.getInstance().then((prefs) {
      prefs.remove('auth_token');
      prefs.remove('user_data');
    }).catchError((_) {});

    notifyListeners();
  }

  Future<void> _syncFcmToken() async {
    if (kIsWeb) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _apiClient.post(
          ApiConstants.fcmToken,
          body: {'fcm_token': token},
        );
        debugPrint('[AuthProvider] Successfully registered FCM push token.');
      }
    } catch (e) {
      debugPrint('[AuthProvider] FCM token registration notice: $e');
    }
  }

  Future<void> initializeAuth() async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUserJson = prefs.getString('user_data');
      final fbUser = FirebaseAuth.instance.currentUser;

      if (fbUser != null) {
        // Active Firebase user found — obtain a fresh ID Token
        String? freshToken;
        try {
          freshToken = await fbUser.getIdToken(false);
        } catch (_) {
          // If network is offline, attempt cached token from storage
          freshToken = prefs.getString('auth_token');
        }

        if (freshToken != null && freshToken.isNotEmpty) {
          _token = freshToken;
          _apiClient.setAuthToken(freshToken);
          await prefs.setString('auth_token', freshToken);

          if (savedUserJson != null) {
            final user = UserModel.fromJson(jsonDecode(savedUserJson));
            if (kIsWeb && user.role != UserRole.admin) {
              await logout();
              return;
            }
            _currentUser = user;
            _status = AuthStatus.authenticated;
            notifyListeners();
            NotificationProvider.instance?.onUserAuthenticated();
            _syncFcmToken();
            return;
          } else if (fbUser.email != null) {
            // Restore user profile from Flask backend via login-sync
            try {
              final response = await _apiClient.post(
                ApiConstants.loginSync,
                body: {
                  'email': fbUser.email!.toLowerCase(),
                  'id_token': freshToken,
                },
              );
              final user = UserModel.fromJson(response['user']);
              if (kIsWeb && user.role != UserRole.admin) {
                await logout();
                return;
              }
              _currentUser = user;
              await prefs.setString('user_data', jsonEncode(user.toJson()));
              _status = AuthStatus.authenticated;
              notifyListeners();
              return;
            } catch (_) {}
          }
        }
      }

      // No active Firebase session — clear local storage
      await prefs.remove('auth_token');
      await prefs.remove('user_data');
      _status = AuthStatus.unauthenticated;
    } catch (e) {
      _status = AuthStatus.unauthenticated;
    } finally {
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    String? firebaseIdToken,
  }) async {
    if (_status == AuthStatus.loading) {
      return false; // Prevent duplicate concurrent requests
    }

    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      String? tokenToUse = firebaseIdToken;

      // 1. Authenticate with Firebase Authentication
      if (tokenToUse == null) {
        try {
          final userCredential = await FirebaseAuth.instance
              .signInWithEmailAndPassword(
                email: email.trim(),
                password: password,
              )
              .timeout(const Duration(seconds: 15));
          tokenToUse = await userCredential.user?.getIdToken();
          if (tokenToUse == null) {
            throw ApiException(
              message: 'Unable to sign in right now. Please try again.',
              code: 'TOKEN_RETRIEVAL_FAILED',
            );
          }
        } on FirebaseAuthException catch (fbErr) {
          debugPrint('[AuthProvider] FirebaseAuthException: ${fbErr.code}');
          final friendlyMsg = _mapFirebaseAuthError(fbErr.code);
          throw ApiException(message: friendlyMsg, code: fbErr.code);
        } on TimeoutException {
          throw ApiException(
            message: 'Sign in is taking longer than expected. Please try again.',
            code: 'TIMEOUT',
          );
        }
      }

      // 2. Send Firebase ID Token to Flask API (Flask verifies token with Firebase Admin SDK and loads MySQL role/profile)
      final response = await _apiClient.post(
        ApiConstants.loginSync,
        body: {
          'email': email.trim().toLowerCase(),
          'id_token': tokenToUse,
        },
      );

      final user = UserModel.fromJson(response['user']);

      // 3. Platform & Role enforcement: Web is strictly Administrator Portal
      if (kIsWeb && user.role != UserRole.admin) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
        throw ApiException(
          message: 'You do not have permission to access the Administrator Portal.',
          code: 'FORBIDDEN_ROLE',
          statusCode: 403,
        );
      }

      // 4. Inactive account enforcement
      final statusUpper = user.status.toUpperCase();
      if (statusUpper == 'INACTIVE' || statusUpper == 'SUSPENDED') {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
        throw ApiException(
          message: kIsWeb
              ? 'Your administrator account is currently inactive. Please contact the system administrator.'
              : 'Your account has been deactivated or suspended. Please contact the administrator.',
          code: 'ACCOUNT_INACTIVE',
          statusCode: 403,
        );
      } else if (statusUpper == 'PENDING_APPROVAL') {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
        throw ApiException(
          message: 'Your lecturer account is pending administrator approval. Please wait for an administrator to activate your profile.',
          code: 'ACCOUNT_PENDING_APPROVAL',
          statusCode: 403,
        );
      } else if (statusUpper != 'ACTIVE') {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
        throw ApiException(
          message: 'Your account is currently inactive. Please contact the administrator.',
          code: 'ACCOUNT_INACTIVE',
          statusCode: 403,
        );
      }

      // 5. Mobile Email Verification check for Student
      if (!kIsWeb && user.role == UserRole.student) {
        final fbUser = FirebaseAuth.instance.currentUser;
        if (fbUser != null) {
          await fbUser.reload();
          if (!FirebaseAuth.instance.currentUser!.emailVerified) {
            try {
              await FirebaseAuth.instance.signOut();
            } catch (_) {}
            throw ApiException(
              message: 'Your email address is not verified yet. Please check your inbox and verify your email.',
              code: 'EMAIL_NOT_VERIFIED',
              statusCode: 403,
            );
          }
        }
      }

      _currentUser = user;
      _token = tokenToUse;
      _apiClient.setAuthToken(_token);

      // Persist session
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
        await prefs.setString('user_data', jsonEncode(user.toJson()));
      } catch (_) {
        // Plugin not yet registered — session kept in memory only
      }

      _status = AuthStatus.authenticated;
      notifyListeners();
      NotificationProvider.instance?.onUserAuthenticated();
      _syncFcmToken();
      return true;
    } on ApiException catch (e) {
      debugPrint('[AuthProvider] Login ApiException: ${e.code} - ${e.message}');
      _errorMessage = _mapApiErrorMessage(e);
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('[AuthProvider] Login unexpected error: $e');
      _errorMessage = 'Unable to sign in right now. Please try again.';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? phoneNumber,
    String? studentOrStaffId,
    String? facultyOrDepartment,
    String? program,
    int? yearOfStudy,
    String? officeLocation,
    String? title,
    String? academicInterests,
    String? biography,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      String? tokenToUse;

      // 1. Create User in Firebase Authentication
      try {
        final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await userCredential.user?.updateDisplayName(fullName);
        await _dispatchCustomVerificationEmail(
          email: email,
          fullName: fullName,
          firebaseUser: userCredential.user,
        );
        tokenToUse = await userCredential.user?.getIdToken();

      } catch (fbError) {
        // Fallback for dev/offline testing
        tokenToUse = 'dev_test_token_${role.toDbString().toLowerCase()}_reg_${DateTime.now().millisecondsSinceEpoch}_$email';
      }

      // 2. Sync User & Profile metadata into MySQL via Flask API
      final payload = {
        'id_token': tokenToUse,
        'email': email,
        'full_name': fullName,
        'role': role.toDbString(),
        'phone_number': phoneNumber,
        'student_or_staff_id': studentOrStaffId ?? '',
        'faculty_or_department': facultyOrDepartment ?? '',
        'program': program,
        'year_of_study': yearOfStudy,
        'office_location': officeLocation,
        'title': title,
        'academic_interests': academicInterests,
        'biography': biography,
      };

      final response = await _apiClient.post(
        ApiConstants.registerSync,
        body: payload,
      );

      final user = UserModel.fromJson(response['user']);
      _currentUser = user;

      // Unauthenticate / sign out from temporary registration session
      // so user explicitly logs in after verification / approval
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      _token = null;
      _apiClient.setAuthToken(null);

      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Registration failed: ${e.toString()}';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  /// Helper to send custom HTML verification emails via Flask SMTP service,
  /// falling back to Firebase Auth client SDK if Flask service is unreachable.
  Future<void> _dispatchCustomVerificationEmail({
    required String email,
    required String fullName,
    User? firebaseUser,
  }) async {
    try {
      final token = await firebaseUser?.getIdToken();
      await _apiClient.post(
        ApiConstants.sendVerificationEmail,
        body: {
          'email': email,
          'name': fullName,
          'id_token': ?token,
        },
      );
    } catch (_) {
      // Fallback to Firebase client SDK if custom Flask SMTP endpoint fails
      try {
        await firebaseUser?.sendEmailVerification();
      } catch (_) {}
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    try {
      await _apiClient.post(
        ApiConstants.sendPasswordResetEmail,
        body: {'email': cleanEmail},
      );
    } catch (_) {
      // Fallback to Firebase client SDK if Flask SMTP endpoint fails
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanEmail);
      } catch (_) {}
    }
  }


  /// Change password for the currently signed-in admin using Firebase re-authentication.
  /// Returns null on success, or an error message string on failure.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser == null || fbUser.email == null) {
      return 'No authenticated user found. Please log in again.';
    }
    try {
      // Re-authenticate with current credentials before changing password
      final credential = EmailAuthProvider.credential(
        email: fbUser.email!,
        password: currentPassword,
      );
      await fbUser.reauthenticateWithCredential(credential);
      // Update password in Firebase Auth
      await fbUser.updatePassword(newPassword);
      // Refresh token so the session remains valid
      await refreshToken(forceRefresh: true);
      return null; // Success
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          return 'Current password is incorrect. Please try again.';
        case 'requires-recent-login':
          return 'Please log out and log in again before changing your password.';
        case 'weak-password':
          return 'The new password is too weak. Please choose a stronger password.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        default:
          return 'Failed to change password: ${e.message ?? e.code}';
      }
    } catch (e) {
      return 'An unexpected error occurred. Please try again.';
    }
  }

  Future<void> logout() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    _status = AuthStatus.unauthenticated;
    _currentUser = null;
    _token = null;
    _apiClient.setAuthToken(null);
    _errorMessage = null;

    // Terminate any active SSE / subscriptions
    onSessionTerminated?.call();
    NotificationProvider.instance?.resetOnLogout();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('user_data');
    } catch (_) {}

    notifyListeners();
  }

  Future<Map<String, dynamic>> checkEligibility(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    try {
      final response = await _apiClient.post(
        ApiConstants.checkEligibility,
        body: {'email': cleanEmail},
      );
      return response;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(message: 'Unable to verify your eligibility right now. Please try again.');
    }
  }

  Future<bool> initiateRegistration({
    required String email,
    required String password,
    required String fullName,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      try {
        final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        await userCredential.user?.updateDisplayName(fullName.trim());
        await _dispatchCustomVerificationEmail(
          email: email.trim(),
          fullName: fullName.trim(),
          firebaseUser: userCredential.user,
        );
      } on FirebaseAuthException catch (fbErr) {
        if (fbErr.code == 'email-already-in-use') {
          // If the account was created earlier in Firebase (e.g. before MySQL sync failed),
          // attempt to sign in to resume email verification & registration sync.
          try {
            final existingCred = await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: email.trim(),
              password: password,
            );
            await existingCred.user?.updateDisplayName(fullName.trim());
            if (existingCred.user != null && !existingCred.user!.emailVerified) {
              await _dispatchCustomVerificationEmail(
                email: email.trim(),
                fullName: fullName.trim(),
                firebaseUser: existingCred.user,
              );
            }
          } catch (signInErr) {
            throw ApiException(
              message: 'An account with this email already exists. Please sign in or use a different email.',
              code: 'EMAIL_ALREADY_IN_USE',
            );
          }
        } else {
          final friendlyMsg = _mapFirebaseAuthError(fbErr.code);
          throw ApiException(message: friendlyMsg, code: fbErr.code);
        }
      }

      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Registration initiation failed: ${e.toString()}';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  Future<bool> syncVerifiedUser({
    required Map<String, dynamic> payload,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = FirebaseAuth.instance.currentUser;
      String? tokenToUse;
      if (user != null) {
        tokenToUse = await user.getIdToken(true);
      } else {
        tokenToUse =
            'dev_test_token_${payload['role']?.toString().toLowerCase()}_verified_${DateTime.now().millisecondsSinceEpoch}_${payload['email']}';
      }

      final body = Map<String, dynamic>.from(payload);
      body['id_token'] = tokenToUse;

      final response = await _apiClient.post(
        ApiConstants.registerSync,
        body: body,
      );

      final registeredUser = UserModel.fromJson(response['user']);
      _currentUser = registeredUser;

      // Unauthenticate from temporary registration session so user signs in explicitly
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      _token = null;
      _apiClient.setAuthToken(null);

      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.userFriendlyMessage;
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Account setup failed: ${e.toString()}';
      _status = AuthStatus.error;
      notifyListeners();
      return false;
    }
  }

  void resetAuthState() {
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    _currentUser = null;
    _token = null;
    _apiClient.setAuthToken(null);
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    if (_status == AuthStatus.error) {
      _status = _currentUser != null ? AuthStatus.authenticated : AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  String _mapFirebaseAuthError(String code) {
    switch (code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
      case 'invalid-login-credentials':
        return 'Incorrect email or password. Please try again.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'Your administrator account is currently inactive. Please contact the system administrator.';
      case 'too-many-requests':
        return 'Too many unsuccessful attempts. Please try again later.';
      case 'network-request-failed':
        return 'Unable to connect to the server. Please try again.';
      default:
        return 'Incorrect email or password. Please try again.';
    }
  }

  String _mapApiErrorMessage(ApiException e) {
    final code = e.code ?? '';
    final msg = e.message.toLowerCase();

    if (code == 'SERVER_UNAVAILABLE' ||
        code == 'NETWORK_ERROR' ||
        msg.contains('cannot connect') ||
        msg.contains('xmlhttprequest') ||
        msg.contains('unable to connect') ||
        msg.contains('connection refused') ||
        msg.contains('failed to connect')) {
      return 'Unable to connect to the server. Please try again.';
    }
    if (code == 'TIMEOUT' || msg.contains('longer than expected') || msg.contains('timed out')) {
      return 'Sign in is taking longer than expected. Please try again.';
    }
    if (code == 'FORBIDDEN_ROLE' ||
        code == 'PRIVILEGED_CLAIM_PROHIBITED' ||
        msg.contains('privileged accounts') ||
        msg.contains('permission to access')) {
      return kIsWeb
          ? 'You do not have permission to access the Administrator Portal.'
          : 'Access restricted for this account role on this device.';
    }
    if (code == 'USER_NOT_REGISTERED' || msg.contains('not found in database') || msg.contains('please register first')) {
      return kIsWeb
          ? 'You do not have permission to access the Administrator Portal.'
          : 'Account not found. Please register or verify your account setup.';
    }
    if (code == 'ACCOUNT_PENDING_APPROVAL') {
      return 'Your lecturer account is pending administrator approval. Please wait for an administrator to activate your profile.';
    }
    if (code == 'ACCOUNT_INACTIVE' ||
        code == 'ACCOUNT_SUSPENDED' ||
        msg.contains('inactive') ||
        msg.contains('suspended')) {
      return kIsWeb
          ? 'Your administrator account is currently inactive. Please contact the system administrator.'
          : 'Your account is currently inactive or suspended. Please contact the administrator.';
    }
    if (code == 'EMAIL_NOT_VERIFIED') {
      return 'Your email address is not verified yet. Please check your inbox and verify your email.';
    }
    if (code == 'INVALID_TOKEN' || code == 'IDENTITY_MISMATCH') {
      return 'Incorrect email or password. Please try again.';
    }
    if (e.message.isNotEmpty &&
        !e.message.contains('Exception') &&
        !e.message.contains('{') &&
        !e.message.contains('http') &&
        !e.message.contains('/api/')) {
      return e.message;
    }
    return 'Unable to sign in right now. Please try again.';
  }
}
