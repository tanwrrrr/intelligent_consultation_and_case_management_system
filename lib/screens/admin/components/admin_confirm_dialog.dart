import 'package:flutter/material.dart';

/// Compact, centered confirmation card matching the UniConsult design system.
/// Uses a compact vertical layout (max width 380px) to prevent oversized horizontal stretching.
class AdminConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final Color confirmColor;
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final VoidCallback onConfirm;

  const AdminConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmColor,
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.onConfirm,
  });

  /// Deactivate an activated user account
  static Future<bool?> showDeactivate(
    BuildContext context, {
    required String userName,
    required VoidCallback onConfirm,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Deactivate Account',
        message: 'Deactivate user "$userName"? They will be unable to log in until reactivated.',
        confirmLabel: 'Deactivate',
        confirmColor: const Color(0xFFDC2626),
        icon: Icons.block_rounded,
        iconColor: const Color(0xFFDC2626),
        iconBgColor: const Color(0xFFFEF2F2),
        onConfirm: () {
          Navigator.pop(ctx, true);
          onConfirm();
        },
      ),
    );
  }

  /// Activate an inactive user account
  static Future<bool?> showActivate(
    BuildContext context, {
    required String userName,
    required VoidCallback onConfirm,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Activate Account',
        message: 'Restore access for "$userName"? They will be permitted to log in immediately.',
        confirmLabel: 'Activate',
        confirmColor: const Color(0xFF059669),
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF059669),
        iconBgColor: const Color(0xFFECFDF5),
        onConfirm: () {
          Navigator.pop(ctx, true);
          onConfirm();
        },
      ),
    );
  }

  /// Disable institutional sign-up eligibility for a directory member
  static Future<bool?> showDisableEligibility(
    BuildContext context, {
    required String name,
    required VoidCallback onConfirm,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Disable Eligibility',
        message: 'Disable university sign-up eligibility for "$name"? They will not be able to activate an account.',
        confirmLabel: 'Disable',
        confirmColor: const Color(0xFFDC2626),
        icon: Icons.block_rounded,
        iconColor: const Color(0xFFDC2626),
        iconBgColor: const Color(0xFFFEF2F2),
        onConfirm: () {
          Navigator.pop(ctx, true);
          onConfirm();
        },
      ),
    );
  }

  /// Re-enable institutional sign-up eligibility for a directory member
  static Future<bool?> showEnableEligibility(
    BuildContext context, {
    required String name,
    required VoidCallback onConfirm,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Enable Eligibility',
        message: 'Re-enable university sign-up eligibility for "$name"? They can proceed to sign up with their university email.',
        confirmLabel: 'Enable',
        confirmColor: const Color(0xFF059669),
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF059669),
        iconBgColor: const Color(0xFFECFDF5),
        onConfirm: () {
          Navigator.pop(ctx, true);
          onConfirm();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 380,
          constraints: const BoxConstraints(
            minWidth: 320,
            maxWidth: 380,
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Title + Icon Badge
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: iconColor, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Short Supporting Message
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.42,
                  color: Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 18),

              // Bottom Actions aligned neatly at the bottom-right
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: confirmColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                    ),
                    child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
