import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final UserRole role;
  final Map<String, dynamic> registrationPayload;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.role,
    required this.registrationPayload,
  });

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  bool _isChecking = false;
  bool _isResending = false;
  String? _syncErrorMessage;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _startCooldownTimer(60);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldownTimer(int seconds) {
    setState(() => _resendCooldown = seconds);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_resendCooldown > 1) {
          _resendCooldown--;
        } else {
          _resendCooldown = 0;
          timer.cancel();
        }
      });
    });
  }

  Future<void> _resendVerificationEmail() async {
    if (_resendCooldown > 0 || _isResending) return;

    setState(() {
      _isResending = true;
      _syncErrorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await user.sendEmailVerification();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Verification email resent! Please check your inbox.'),
              backgroundColor: AppColors.success,
            ),
          );
          _startCooldownTimer(60);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to resend email. Please sign in again.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error resending email: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  Future<void> _checkEmailVerificationAndSync() async {
    if (_isChecking) return;

    setState(() {
      _isChecking = true;
      _syncErrorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _syncErrorMessage = 'Your session expired. Please return to login.';
        });
        return;
      }

      // 1. Reload the current Firebase user to fetch refreshed emailVerified flag
      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;

      if (refreshedUser == null || !refreshedUser.emailVerified) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your email is not verified yet. Please check your inbox.'),
              backgroundColor: Color(0xFFD97706),
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      // 2. Email is verified! Complete MySQL registration sync
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final syncSuccess = await authProvider.syncVerifiedUser(
        payload: widget.registrationPayload,
      );

      if (!syncSuccess) {
        if (mounted) {
          setState(() {
            _syncErrorMessage =
                "Your email has been verified, but we couldn't complete your account setup. Please try again.";
          });
        }
        return;
      }

      // 3. MySQL sync succeeded! Display appropriate role outcome
      if (mounted) {
        if (widget.role == UserRole.lecturer) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.hourglass_top_rounded, color: Color(0xFFD97706), size: 26),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pending Approval',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                ],
              ),
              content: const Text(
                'Your email has been verified and your lecturer registration is complete.\n\n'
                'Account Status: PENDING ADMINISTRATOR APPROVAL.\n\n'
                'An administrator must review and approve your application before you can sign in to the system.',
                style: TextStyle(fontSize: 13.5, height: 1.45),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _navigateBackToLogin();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.roleLecturer,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Return to Login'),
                ),
              ],
            ),
          );
        } else {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.success, size: 26),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Account Ready',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                ],
              ),
              content: const Text(
                'Your email has been verified and your student account is now active!\n\n'
                'You can now sign in using your email and password.',
                style: TextStyle(fontSize: 13.5, height: 1.45),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _navigateBackToLogin();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.roleStudent,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Proceed to Login'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _syncErrorMessage =
              "Your email has been verified, but we couldn't complete your account setup. Please try again.";
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  Future<void> _navigateBackToLogin() async {
    // Clear temporary unverified Firebase session
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    if (mounted) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      authProvider.resetAuthState();
      Navigator.popUntil(context, (route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _navigateBackToLogin();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Email Verification'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _navigateBackToLogin,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.cardBorder, width: 1.2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Verification Mail Icon
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.mark_email_unread_rounded,
                              size: 48,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Title
                        const Text(
                          'Verify Your Email',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Description
                        const Text(
                          "We've sent a verification link to your email address. Please check your inbox and verify your email to continue.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Email Badge
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.cardBorder.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.email_outlined, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.email,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Sync Error Banner if Flask registration failed
                        if (_syncErrorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.errorLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _syncErrorMessage!,
                                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Button 1: "I've Verified My Email"
                        ElevatedButton(
                          onPressed: _isChecking ? null : _checkEmailVerificationAndSync,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.role == UserRole.student
                                ? AppColors.roleStudent
                                : AppColors.roleLecturer,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: _isChecking
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text("I've Verified My Email"),
                        ),
                        const SizedBox(height: 12),

                        // Button 2: "Resend Verification Email" (with cooldown)
                        OutlinedButton(
                          onPressed: (_resendCooldown > 0 || _isResending)
                              ? null
                              : _resendVerificationEmail,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppColors.cardBorder),
                          ),
                          child: _isResending
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  _resendCooldown > 0
                                      ? 'Resend Verification Email in ${_resendCooldown}s'
                                      : 'Resend Verification Email',
                                  style: TextStyle(
                                    color: _resendCooldown > 0
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
                                    fontSize: 13.5,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 12),

                        // Button 3: "Back to Login"
                        TextButton(
                          onPressed: _navigateBackToLogin,
                          child: const Text(
                            'Back to Login',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

