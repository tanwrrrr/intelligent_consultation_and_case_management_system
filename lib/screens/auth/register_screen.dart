import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_exception.dart';
import '../../core/validators/app_validators.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import 'email_verification_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // Track if user has submitted the form for validation timing
  bool _hasSubmitted = false;
  bool _isCheckingEligibility = false;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    // Live listener on Password to update live requirements checklist immediately
    _passwordController.addListener(() {
      setState(() {});
    });
    // Live listener on Confirm Password to remove mismatch error immediately once matching
    _confirmPasswordController.addListener(() {
      if (_hasSubmitted || _confirmPasswordController.text.isNotEmpty) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submitSignUp() async {
    setState(() => _hasSubmitted = true);

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please check your input and satisfy all requirements.'),
          backgroundColor: AppColors.error,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (!AppValidators.isPasswordValid(_passwordController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please satisfy all password requirements.'),
          backgroundColor: AppColors.error,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match.'),
          backgroundColor: AppColors.error,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    setState(() => _isCheckingEligibility = true);

    // 1. Authoritative Institutional Directory Eligibility Check
    Map<String, dynamic> eligibility;
    try {
      eligibility = await authProvider.checkEligibility(email);
    } catch (e) {
      if (mounted) {
        setState(() => _isCheckingEligibility = false);
        _showEligibilityDialog(
          title: 'Not Eligible for Sign Up',
          message: e is ApiException
              ? e.userFriendlyMessage
              : 'Unable to verify your email right now. Please try again.',
          isError: true,
        );
      }
      return;
    }

    if (mounted) {
      setState(() => _isCheckingEligibility = false);
    }

    if (eligibility['already_registered'] == true) {
      if (mounted) {
        _showAlreadyRegisteredDialog(email);
      }
      return;
    }

    if (eligibility['eligible'] != true) {
      if (mounted) {
        _showEligibilityDialog(
          title: 'Institutional Pre-Registration Required',
          message: eligibility['message'] ??
              'Your university email is not pre-registered in the institutional directory. '
                  'Please contact your university administrator.',
          isError: true,
        );
      }
      return;
    }

    // Extract directory-authorized details
    final roleStr = (eligibility['role'] ?? 'STUDENT').toString().toUpperCase();
    final role = roleStr == 'LECTURER' ? UserRole.lecturer : UserRole.student;
    final fullName = (eligibility['full_name'] ?? '').toString().trim();
    final institutionalId = eligibility['institutional_id']?.toString();
    final faculty = eligibility['faculty']?.toString();
    final program = eligibility['program']?.toString();
    final department = eligibility['department']?.toString();

    // Prepare verified registration payload for subsequent MySQL sync
    final registrationPayload = <String, dynamic>{
      'email': email,
      'full_name': fullName,
      'role': role.toDbString(),
      'student_or_staff_id': institutionalId,
      'faculty_or_department': role == UserRole.student ? faculty : department,
      'program': program,
      'year_of_study': eligibility['year_of_study'] ?? 1,
      'title': null,
    };

    // 2. Initiate Firebase Authentication identity & send email verification
    final initiated = await authProvider.initiateRegistration(
      email: email,
      password: password,
      fullName: fullName.isNotEmpty ? fullName : email.split('@').first,
    );

    if (initiated && mounted) {
      // 3. Navigate to dedicated Email Verification screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EmailVerificationScreen(
            email: email,
            role: role,
            registrationPayload: registrationPayload,
          ),
        ),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Sign up failed. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showAlreadyRegisteredDialog(String email) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 24),
            SizedBox(width: 10),
            Text('Account Already Exists', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Text(
          'An account for "$email" is already registered in UniConsult.\n\nPlease sign in with your password or use Forgot Password to reset it.',
          style: const TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context); // Return to Sign In screen
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  void _showEligibilityDialog({required String title, required String message, bool isError = false}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isError ? Icons.cancel_outlined : Icons.info_outline_rounded,
              color: isError ? AppColors.error : AppColors.primary,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordChecklist(String password) {
    final hasMinLength = AppValidators.hasMinLength(password);
    final hasUpperAndLower = AppValidators.hasUpperAndLower(password);
    final hasLettersAndNumbers = AppValidators.hasLettersAndNumbers(password);
    final isAllValid = AppValidators.isPasswordValid(password);
    final isTyping = password.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isAllValid
            ? AppColors.success.withValues(alpha: 0.06)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isAllValid
              ? AppColors.success.withValues(alpha: 0.45)
              : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isAllValid ? Icons.check_circle_rounded : Icons.shield_outlined,
                size: 16,
                color: isAllValid ? AppColors.success : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Password Requirements',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                  color: isAllValid ? AppColors.success : AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (isAllValid)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Satisfied',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Requirement 1: Minimum 8 characters
          _buildChecklistItem(
            title: 'At least 8 characters',
            isSatisfied: hasMinLength,
            isTyping: isTyping,
          ),
          const SizedBox(height: 8),

          // Requirement 2: Combination alternatives header (OR logic)
          const Text(
            'At least one of these combinations:',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),

          // Option A: Uppercase and lowercase letters
          _buildChecklistItem(
            title: 'Uppercase and lowercase letters',
            isSatisfied: hasUpperAndLower,
            isTyping: isTyping,
            indent: true,
          ),
          const SizedBox(height: 6),

          // Option B: Letters and numbers
          _buildChecklistItem(
            title: 'Letters and numbers',
            isSatisfied: hasLettersAndNumbers,
            isTyping: isTyping,
            indent: true,
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistItem({
    required String title,
    required bool isSatisfied,
    required bool isTyping,
    bool indent = false,
  }) {
    Color iconColor;
    IconData iconData;

    if (isSatisfied) {
      iconColor = AppColors.success;
      iconData = Icons.check_circle_rounded;
    } else if (isTyping) {
      iconColor = AppColors.textMuted;
      iconData = Icons.radio_button_unchecked_rounded;
    } else {
      iconColor = AppColors.textMuted;
      iconData = Icons.radio_button_unchecked_rounded;
    }

    return Padding(
      padding: EdgeInsets.only(left: indent ? 12 : 0),
      child: Row(
        children: [
          Icon(iconData, size: 14, color: iconColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: isSatisfied
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: isSatisfied ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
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
                    children: [
                      const Icon(Icons.admin_panel_settings_outlined, size: 48, color: AppColors.primary),
                      const SizedBox(height: 16),
                      const Text(
                        'Public Registration Prohibited',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Administrator accounts cannot self-register. Accounts are provisioned exclusively through authorized administrative onboarding.\n\nStudents and Lecturers must sign up and access the system via the Android Mobile application.',
                        style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.45),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Return to Login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final authProvider = Provider.of<AuthProvider>(context);
    final isLoading = _isCheckingEligibility || authProvider.status == AuthStatus.loading;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Sign Up'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // University Brand Icon
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFDBEAFE)),
                            ),
                            child: const Icon(Icons.school_rounded, size: 30, color: Color(0xFF2563EB)),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Main Heading & Subtitle
                        const Text(
                          'Welcome to UniConsult',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.4,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Create your university account',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // ─── FIELD 1: University Email ───────────────────────────
                        TextFormField(
                          controller: _emailController,
                          focusNode: _emailFocusNode,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: 'University Email',
                            hintText: 'e.g. tanwr-wm23@student.tarc.edu.my',
                            prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF64748B)),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.8),
                            ),
                          ),
                          validator: (val) => AppValidators.validateInstitutionalEmail(
                            val,
                            isSubmitted: _hasSubmitted,
                          ),
                          onChanged: (_) {
                            // Real-time format validation without required error while typing
                            if (_hasSubmitted || _emailController.text.isNotEmpty) {
                              _formKey.currentState?.validate();
                            }
                          },
                        ),
                        const SizedBox(height: 18),

                        // ─── FIELD 2: Password ─────────────────────────────────
                        TextFormField(
                          controller: _passwordController,
                          focusNode: _passwordFocusNode,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF64748B)),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: const Color(0xFF64748B),
                              ),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.8),
                            ),
                          ),
                          validator: (val) => AppValidators.validatePassword(
                            val,
                            isSubmitted: _hasSubmitted,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Live Password Checklist directly beneath password
                        _buildPasswordChecklist(_passwordController.text),
                        const SizedBox(height: 18),

                        // ─── FIELD 3: Confirm Password ─────────────────────────
                        TextFormField(
                          controller: _confirmPasswordController,
                          focusNode: _confirmPasswordFocusNode,
                          obscureText: _obscureConfirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(Icons.lock_reset_outlined, color: Color(0xFF64748B)),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: const Color(0xFF64748B),
                              ),
                              onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.8),
                            ),
                          ),
                          validator: (val) => AppValidators.validateConfirmPassword(
                            val,
                            _passwordController.text,
                            isSubmitted: _hasSubmitted,
                          ),
                          onChanged: (_) {
                            // Remove mismatch error immediately once it matches
                            if (_hasSubmitted || _confirmPasswordController.text.isNotEmpty) {
                              _formKey.currentState?.validate();
                            }
                          },
                        ),
                        const SizedBox(height: 28),

                        // ─── SUBMIT BUTTON: Sign Up ────────────────────────────
                        ElevatedButton(
                          onPressed: isLoading ? null : _submitSignUp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(
                                  'Sign Up',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                        ),
                        const SizedBox(height: 18),

                        // ─── ALREADY HAVE AN ACCOUNT LINK ───────────────────────
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Already have an account? ',
                              style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: const Text(
                                'Sign In',
                                style: TextStyle(
                                  color: Color(0xFF2563EB),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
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
