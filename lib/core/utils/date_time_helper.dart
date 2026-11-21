import 'package:intl/intl.dart';

/// Parses backend UTC timestamp strings (e.g. "2026-11-20 18:30:00",
/// "2026-11-20T18:30:00", or ISO-8601 with Z/offset) and converts to local time.
class AppDateTimeHelper {
  static DateTime? parseUtcToLocal(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final normalized = raw.trim().replaceFirst(' ', 'T');
      final hasTz = normalized.endsWith('Z') ||
          RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(normalized);
      final dt = DateTime.parse(hasTz ? normalized : '${normalized}Z');
      return dt.toLocal();
    } catch (_) {
      return null;
    }
  }

  /// Formats backend UTC timestamp as local date "yyyy-MM-dd" (safe against short strings).
  static String formatLocalDate(String? raw, {String fallback = '—'}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final local = parseUtcToLocal(raw);
    if (local != null) {
      return DateFormat('yyyy-MM-dd').format(local);
    }
    final s = raw.trim();
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  /// Formats backend UTC timestamp as local "yyyy-MM-dd HH:mm".
  static String formatLocalDateTime(String? raw, {String fallback = '—'}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final local = parseUtcToLocal(raw);
    if (local != null) {
      return DateFormat('yyyy-MM-dd HH:mm').format(local);
    }
    final s = raw.trim();
    return s.length >= 16 ? s.substring(0, 16) : s;
  }

  /// Formats backend UTC timestamp as short local "MM-dd" (or "HH:mm" if today).
  static String formatShortChatListTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final local = parseUtcToLocal(raw);
    if (local != null) {
      final now = DateTime.now();
      if (local.year == now.year && local.month == now.month && local.day == now.day) {
        return DateFormat('HH:mm').format(local);
      }
      return DateFormat('MM-dd').format(local);
    }
    final s = raw.trim();
    return s.length >= 10 ? s.substring(5, 10) : s;
  }
}
