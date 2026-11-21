import 'package:flutter/material.dart';

enum AdminStatusVariant {
  success,
  warning,
  danger,
  neutral,
  info,
}

/// Compact Role & Status Badge matching Image 1 & Image 2
class AdminStatusBadge extends StatelessWidget {
  final String status;
  final AdminStatusVariant? variant;

  const AdminStatusBadge({
    super.key,
    required this.status,
    this.variant,
  });

  @override
  Widget build(BuildContext context) {
    final s = status.toUpperCase().trim();

    // ── ROLE BADGES (Image 2 style) ──────────────────────────────────────────
    if (s == 'STUDENT') {
      return _buildBadge(
        label: 'Student',
        bg: const Color(0xFFEFF6FF),
        border: const Color(0xFFBFDBFE),
        fg: const Color(0xFF2563EB),
        icon: Icons.school_rounded,
      );
    } else if (s == 'LECTURER') {
      return _buildBadge(
        label: 'Lecturer',
        bg: const Color(0xFFFFFBEB),
        border: const Color(0xFFFDE68A),
        fg: const Color(0xFFD97706),
        icon: Icons.person_rounded,
      );
    } else if (s == 'ADMIN') {
      return _buildBadge(
        label: 'Admin',
        bg: const Color(0xFFF5F3FF),
        border: const Color(0xFFDDD6FE),
        fg: const Color(0xFF7C3AED),
        icon: Icons.shield_rounded,
      );
    }

    // ── STATUS BADGES (Image 2 style with dot indicator) ─────────────────────
    Color bg;
    Color fg;
    Color border;
    Color dotColor;
    String displayLabel;

    switch (s) {
      case 'ACTIVE':
        displayLabel = 'Active';
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
        border = const Color(0xFFA7F3D0);
        dotColor = const Color(0xFF10B981);
        break;

      case 'ELIGIBLE':
        displayLabel = 'Eligible';
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
        border = const Color(0xFFA7F3D0);
        dotColor = const Color(0xFF10B981);
        break;

      case 'REGISTERED':
      case 'LINKED':
        displayLabel = 'Registered';
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF2563EB);
        border = const Color(0xFFBFDBFE);
        dotColor = const Color(0xFF3B82F6);
        break;

      case 'APPROVED':
      case 'COMPLETED':
      case 'RESOLVED':
      case 'ATTENDED':
        displayLabel = s[0] + s.substring(1).toLowerCase();
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF059669);
        border = const Color(0xFFA7F3D0);
        dotColor = const Color(0xFF10B981);
        break;

      case 'PENDING':
      case 'PENDING_APPROVAL':
        displayLabel = 'Pending';
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        border = const Color(0xFFFDE68A);
        dotColor = const Color(0xFFF59E0B);
        break;

      case 'INVITED':
        displayLabel = 'Invited';
        bg = const Color(0xFFF0FDFF);
        fg = const Color(0xFF0369A1);
        border = const Color(0xFFBAE6FD);
        dotColor = const Color(0xFF0EA5E9);
        break;

      case 'PENDING_VERIFICATION':
        displayLabel = 'Verifying Email';
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        border = const Color(0xFFBFDBFE);
        dotColor = const Color(0xFF3B82F6);
        break;

      case 'OPEN':
      case 'IN_PROGRESS':
        displayLabel = s.replaceAll('_', ' ').toLowerCase();
        displayLabel = displayLabel[0].toUpperCase() + displayLabel.substring(1);
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        border = const Color(0xFFFDE68A);
        dotColor = const Color(0xFFF59E0B);
        break;

      case 'INACTIVE':
      case 'DISABLED':
        displayLabel = s == 'DISABLED' ? 'Disabled' : 'Inactive';
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFDC2626);
        border = const Color(0xFFFECACA);
        dotColor = const Color(0xFFEF4444);
        break;

      case 'SUSPENDED':
      case 'REJECTED':
      case 'CANCELLED':
      case 'CLOSED':
        displayLabel = s[0] + s.substring(1).toLowerCase();
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFDC2626);
        border = const Color(0xFFFECACA);
        dotColor = const Color(0xFFEF4444);
        break;

      default:
        displayLabel = s.replaceAll('_', ' ');
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        border = const Color(0xFFCBD5E1);
        dotColor = const Color(0xFF94A3B8);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            displayLabel,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
