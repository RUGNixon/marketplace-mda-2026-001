/// Validation and password strength evaluation logic for the customer
/// Sign In / Sign Up authentication flow.
library;

enum PasswordStrengthLevel { none, weak, fair, good, strong }

class PasswordChecklistStatus {
  const PasswordChecklistStatus({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasNumber,
    required this.hasSpecialChar,
  });

  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasNumber;
  final bool hasSpecialChar;

  int get satisfiedCount =>
      (hasMinLength ? 1 : 0) +
      (hasUppercase ? 1 : 0) +
      (hasLowercase ? 1 : 0) +
      (hasNumber ? 1 : 0) +
      (hasSpecialChar ? 1 : 0);

  bool get isAllSatisfied => satisfiedCount == 5;
}

class PasswordEvaluation {
  const PasswordEvaluation({
    required this.checklist,
    required this.level,
    required this.label,
    required this.activeSegments,
    required this.showTip,
  });

  final PasswordChecklistStatus checklist;
  final PasswordStrengthLevel level;
  final String label;
  final int activeSegments;
  final bool showTip;

  bool get isStrong => level == PasswordStrengthLevel.strong;

  static const String smartTip =
      "Tip: Combine 3 random words with a number and symbol for a password that's easy to remember and hard to crack.";
}

class AuthValidators {
  AuthValidators._();

  static final RegExp _nameRegex = RegExp(r'^[A-Za-zÀ-ÿ\s]+$');
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _uppercaseRegex = RegExp(r'[A-Z]');
  static final RegExp _lowercaseRegex = RegExp(r'[a-z]');
  static final RegExp _numberRegex = RegExp(r'[0-9]');
  static final RegExp _specialCharRegex = RegExp(r'[!@#$%^&*]');

  /// Full Name (Sign Up): Required, min 2 characters, letters and spaces only.
  static String? validateFullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length < 2 || !_nameRegex.hasMatch(trimmed)) {
      return 'Please enter your full name (at least 2 characters)';
    }
    return null;
  }

  /// Email Address: Required, valid name@domain.com format.
  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty || !_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address (e.g., alex@example.com)';
    }
    return null;
  }

  /// Password (Sign In): Required, non-empty.
  static String? validateSignInPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required to sign in';
    }
    return null;
  }

  /// Evaluates live password strength and rule checklist for Sign Up.
  static PasswordEvaluation evaluatePassword(String value) {
    final checklist = PasswordChecklistStatus(
      hasMinLength: value.length >= 8,
      hasUppercase: _uppercaseRegex.hasMatch(value),
      hasLowercase: _lowercaseRegex.hasMatch(value),
      hasNumber: _numberRegex.hasMatch(value),
      hasSpecialChar: _specialCharRegex.hasMatch(value),
    );

    if (value.isEmpty) {
      return PasswordEvaluation(
        checklist: checklist,
        level: PasswordStrengthLevel.none,
        label: '',
        activeSegments: 0,
        showTip: true,
      );
    }

    final count = checklist.satisfiedCount;
    if (count <= 2) {
      return PasswordEvaluation(
        checklist: checklist,
        level: PasswordStrengthLevel.weak,
        label: 'Weak',
        activeSegments: 1,
        showTip: true,
      );
    }
    if (count == 3) {
      return PasswordEvaluation(
        checklist: checklist,
        level: PasswordStrengthLevel.fair,
        label: 'Fair',
        activeSegments: 2,
        showTip: true,
      );
    }
    if (count == 4) {
      return PasswordEvaluation(
        checklist: checklist,
        level: PasswordStrengthLevel.good,
        label: 'Good',
        activeSegments: 3,
        showTip: true,
      );
    }
    return PasswordEvaluation(
      checklist: checklist,
      level: PasswordStrengthLevel.strong,
      label: 'Strong',
      activeSegments: 4,
      showTip: false,
    );
  }

  /// Password (Sign Up): All checklist rules must be satisfied.
  static String? validateSignUpPassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Please create a password to secure your account';
    }
    final eval = evaluatePassword(raw);
    if (!eval.checklist.hasMinLength) {
      return 'Password must be at least 8 characters long';
    }
    if (!eval.checklist.hasUppercase) {
      return 'Include at least 1 uppercase letter (A–Z)';
    }
    if (!eval.checklist.hasLowercase) {
      return 'Include at least 1 lowercase letter (a–z)';
    }
    if (!eval.checklist.hasNumber) {
      return 'Include at least 1 number (0–9)';
    }
    if (!eval.checklist.hasSpecialChar) {
      return 'Include at least 1 special character (!@#\$%^&*)';
    }
    return null;
  }

  /// Confirm Password (Sign Up): Must match password exactly.
  static String? validateConfirmPassword(String? confirm, String password) {
    final raw = confirm ?? '';
    if (raw.isEmpty || raw != password) {
      return 'Passwords do not match';
    }
    return null;
  }
}

