import 'package:flutter/material.dart';

class AdminStatusBadge extends StatelessWidget {
  final String status;

  const AdminStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toUpperCase().trim();
    Color bg;
    Color fg;
    Color border;
    IconData icon;

    switch (s) {
      case 'ACTIVE':
      case 'APPROVED':
      case 'COMPLETED':
      case 'RESOLVED':
      case 'ATTENDED':
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF047857);
        border = const Color(0xFFA7F3D0);
        icon = Icons.check_circle_rounded;
        break;

      case 'PENDING':
      case 'OPEN':
      case 'IN_PROGRESS':
      case 'WAITING':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        border = const Color(0xFFFDE68A);
        icon = Icons.hourglass_top_rounded;
        break;

      case 'INACTIVE':
      case 'CLOSED':
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        border = const Color(0xFFCBD5E1);
        icon = Icons.remove_circle_outline_rounded;
        break;

      case 'SUSPENDED':
      case 'REJECTED':
      case 'CANCELLED':
      case 'NO_SHOW':
      case 'ABSENT':
        bg = const Color(0xFFFEF2F2);
        fg = const Color(0xFFB91C1C);
        border = const Color(0xFFFECACA);
        icon = Icons.cancel_rounded;
        break;

      default:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        border = const Color(0xFFBFDBFE);
        icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 5),
          Text(
            s.replaceAll('_', ' '),
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
