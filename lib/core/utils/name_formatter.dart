/// Centralized utility for normalizing display names without academic or honorific titles.
/// Part 3: Completely removes academic titles (Dr., Ts., Prof., Assoc. Prof., Ir., etc.)
/// and presents clean Full Names across the entire system.
class NameFormatter {
  static final List<String> _knownTitles = [
    'Assoc. Prof. Dr.',
    'Assoc. Prof. Dr',
    'Assoc. Prof.',
    'Assoc. Prof',
    'Assoc Prof Dr',
    'Assoc Prof',
    'Prof. Dr.',
    'Prof. Dr',
    'Prof Dr',
    'Prof.',
    'Prof',
    'Ts. Dr.',
    'Ts. Dr',
    'Ts Dr',
    'Ts.',
    'Ts',
    'Ir. Dr.',
    'Ir. Dr',
    'Ir Dr',
    'Ir.',
    'Ir',
    'Dr.',
    'Dr',
    'Mr.',
    'Mr',
    'Ms.',
    'Ms',
    'Mrs.',
    'Mrs',
    'Sr.',
    'Sr',
    'Mdm.',
    'Mdm',
  ];

  /// Strips all leading honorific and academic title prefixes from a name string,
  /// returning only the clean Full Name.
  /// Example:
  ///   "Dr. Sarah Tan Mei Ling" → "Sarah Tan Mei Ling"
  ///   "Ts. Dr. Evelyn Ng Jia Yi" → "Evelyn Ng Jia Yi"
  ///   "Assoc. Prof. Dr. Wong Choon Kit" → "Wong Choon Kit"
  static String stripAcademicTitle(String? name) {
    if (name == null || name.trim().isEmpty) return '';
    var s = name.trim();

    // Sort titles longest-first so compound titles (e.g. "Assoc. Prof. Dr.")
    // are stripped before single titles like "Prof." or "Dr."
    final sorted = List<String>.from(_knownTitles)
      ..sort((a, b) => b.length.compareTo(a.length));

    bool strippedAny = true;
    while (strippedAny && s.isNotEmpty) {
      strippedAny = false;
      for (final t in sorted) {
        final tLower = t.toLowerCase();
        final sLower = s.toLowerCase();

        // Exact match with trailing space or punctuation
        if (sLower.startsWith(tLower)) {
          final remainder = s.substring(t.length);
          if (remainder.isEmpty || remainder.startsWith(' ') || remainder.startsWith(',') || remainder.startsWith('.')) {
            s = remainder.replaceAll(RegExp(r'^[,\.\s]+'), '').trim();
            strippedAny = true;
            break;
          }
        }
      }
    }

    return s.isNotEmpty ? s : name.trim();
  }

  /// Backward-compatible alias for stripAcademicTitle.
  static String simplifyTitle(String? name) => stripAcademicTitle(name);

  /// Returns a clean Full Name for display in headers and app bars.
  /// Does NOT prepend any academic titles.
  static String formatShortLecturerName({String? title, String? fullName}) {
    final clean = stripAcademicTitle(fullName);
    if (clean.isNotEmpty) return clean;
    return 'Lecturer';
  }

  /// Formats lecturer name by completely removing academic titles.
  /// Returns only the clean Full Name.
  static String formatLecturerName({String? title, String? fullName}) {
    final clean = stripAcademicTitle(fullName);
    if (clean.isNotEmpty) return clean;
    return 'Lecturer';
  }
}
