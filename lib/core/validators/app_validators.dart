class AppValidators {
  /// Checks if password has at least 8 characters.
  static bool hasMinLength(String val) => val.length >= 8;

  /// Checks if password contains both uppercase and lowercase letters.
  static bool hasUpperAndLower(String val) {
    final hasUpper = val.contains(RegExp(r'[A-Z]'));
    final hasLower = val.contains(RegExp(r'[a-z]'));
    return hasUpper && hasLower;
  }

  /// Checks if password contains at least one letter and at least one number.
  static bool hasLettersAndNumbers(String val) {
    final hasLetter = val.contains(RegExp(r'[a-zA-Z]'));
    final hasDigit = val.contains(RegExp(r'[0-9]'));
    return hasLetter && hasDigit;
  }

  /// Checks if at least one of the combination alternatives is satisfied:
  /// - Both uppercase and lowercase letters, OR
  /// - At least one letter and at least one number.
  static bool hasValidCombination(String val) {
    return hasUpperAndLower(val) || hasLettersAndNumbers(val);
  }

  /// Complete password validation policy:
  /// 1. Minimum 8 characters.
  /// 2. Satisfies [hasValidCombination].
  static bool isPasswordValid(String val) {
    return hasMinLength(val) && hasValidCombination(val);
  }

  /// Validates password according to the standard policy:
  /// - Minimum 8 characters.
  /// - Must contain either:
  ///   - Both uppercase and lowercase letters, OR
  ///   - A combination of letters and at least one number.
  ///
  /// Examples:
  /// Valid: 'abc12345', 'Abcwwwww', 'Abc12345', 'student2026'
  /// Invalid: 'abcdefgh' (only lowercase), 'ABCDEFGH' (only uppercase),
  ///          '12345678' (only digits), 'Abc123' (too short)
  static String? validatePassword(String? val, {bool isSubmitted = true}) {
    if (val == null || val.isEmpty) {
      return isSubmitted ? 'Password is required.' : null;
    }
    if (!hasMinLength(val)) {
      return 'Password must be at least 8 characters.';
    }
    if (!hasValidCombination(val)) {
      return 'Use uppercase and lowercase letters, or a combination of letters and numbers.';
    }
    return null;
  }

  /// Validates email address format
  static bool isValidEmailFormat(String email) {
    final emailRegex = RegExp(r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$');
    return emailRegex.hasMatch(email.trim());
  }

  /// Checks if an email is an authorized institutional email
  /// (@student.tarc.edu.my for students, @tarc.edu.my or @gmail.com for lecturers).
  static bool isInstitutionalEmail(String email) {
    final lower = email.trim().toLowerCase();
    return lower.endsWith('@student.tarc.edu.my') || lower.endsWith('@tarc.edu.my') || lower.endsWith('@gmail.com');
  }

  /// Checks if an email is eligible for lecturer registration
  static bool isLecturerEmail(String email) {
    final lower = email.trim().toLowerCase();
    return lower.endsWith('@tarc.edu.my') || lower.endsWith('@gmail.com');
  }

  /// Validates standard email address
  static String? validateEmail(String? val, {bool isSubmitted = true}) {
    final email = val?.trim() ?? '';
    if (email.isEmpty) {
      return isSubmitted ? 'Email address is required.' : null;
    }
    if (!isValidEmailFormat(email)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  /// Validates lecturer email (@tarc.edu.my or @gmail.com)
  static String? validateLecturerEmail(String? val, {bool isSubmitted = true}) {
    final email = val?.trim() ?? '';
    if (email.isEmpty) {
      return isSubmitted ? 'Lecturer email is required.' : null;
    }
    if (!isValidEmailFormat(email)) {
      return 'Please enter a valid email address.';
    }
    final lower = email.toLowerCase();
    if (!lower.endsWith('@tarc.edu.my') && !lower.endsWith('@gmail.com')) {
      return 'Must be an official staff email (@tarc.edu.my) or authorized email (@gmail.com).';
    }
    return null;
  }

  /// Validates institutional university email according to TAR UMT specifications.
  /// Allowed domains:
  /// - Student: @student.tarc.edu.my
  /// - Staff/Lecturer: @tarc.edu.my or authorized @gmail.com
  /// Validation timing:
  /// - Real-time error for invalid format/domain when text is non-empty.
  /// - Required error only when submitted.
  static String? validateInstitutionalEmail(String? val, {bool isSubmitted = true}) {
    final email = val?.trim() ?? '';
    if (email.isEmpty) {
      return isSubmitted ? 'University email is required.' : null;
    }
    if (!isValidEmailFormat(email)) {
      return 'Please enter a valid email address.';
    }
    final lower = email.toLowerCase();
    if (!lower.endsWith('@student.tarc.edu.my') && !lower.endsWith('@tarc.edu.my') && !lower.endsWith('@gmail.com')) {
      return 'Please use your official TAR UMT student email (@student.tarc.edu.my) or lecturer email (@tarc.edu.my / @gmail.com).';
    }
    return null;
  }

  /// Validates exactly 7-digit Student ID format (YYNNNNN).
  static String? validateStudentIdFormat(
    String? val, {
    int? registrationYear,
    bool isSubmitted = true,
  }) {
    final id = val?.trim() ?? '';
    if (id.isEmpty) {
      return isSubmitted ? 'Student ID is required.' : null;
    }
    final regex = RegExp(r'^\d{7}$');
    if (!regex.hasMatch(id)) {
      return 'Student ID must be exactly 7 numeric digits (YYNNNNN, e.g. 2500001).';
    }
    if (registrationYear != null) {
      final expectedPrefix = (registrationYear % 100).toString().padLeft(2, '0');
      if (!id.startsWith(expectedPrefix)) {
        return "Student ID prefix must match intake year '$expectedPrefix' (e.g. ${expectedPrefix}00001).";
      }
    }
    return null;
  }

  /// Validates confirm password against the original password
  static String? validateConfirmPassword(
    String? val,
    String originalPassword, {
    bool isSubmitted = true,
  }) {
    final confirm = val ?? '';
    if (confirm.isEmpty) {
      return isSubmitted ? 'Please confirm your password.' : null;
    }
    if (confirm != originalPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  /// Validates required text fields
  static String? validateRequired(
    String? val,
    String fieldName, {
    bool isSubmitted = true,
  }) {
    if (!isSubmitted) return null;
    if (val == null || val.trim().isEmpty) {
      return '$fieldName is required.';
    }
    return null;
  }
}
