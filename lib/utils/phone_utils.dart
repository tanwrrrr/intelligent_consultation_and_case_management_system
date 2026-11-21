library;

/// Malaysian phone number utilities for UniConsult.
///
/// Canonical storage format: +60XXXXXXXXX
/// National part (for display/input): digits after +60 (e.g. "128889999")

/// Normalize any Malaysian phone string to +60XXXXXXXXX.
String normalizeMalaysianPhone(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[^\d]'), '');
  if (raw.startsWith('+60')) {
    // already has +60 country code — strip it and re-attach cleanly
    return '+60${cleaned.substring(2)}';
  } else if (cleaned.startsWith('60')) {
    return '+$cleaned';
  } else if (cleaned.startsWith('0')) {
    return '+6$cleaned';
  }
  return '+60$cleaned';
}

/// Extract the national part (without +60) for display in a controller.
///
/// e.g. "+60128889999" → "128889999"
String extractNationalPart(String normalized) {
  if (normalized.startsWith('+60')) return normalized.substring(3);
  if (normalized.startsWith('60')) return normalized.substring(2);
  if (normalized.startsWith('0')) return normalized.substring(1);
  return normalized;
}

/// Validate a normalized Malaysian phone number.
///
/// Accepts: +60 followed by a non-zero leading digit and 7-9 more digits.
/// Total digits after +60: 8-10, matching mobile (01x) and landline (03-09) formats.
bool isValidMalaysianPhone(String normalized) {
  return RegExp(r'^\+60[1-9]\d{7,9}$').hasMatch(normalized);
}
