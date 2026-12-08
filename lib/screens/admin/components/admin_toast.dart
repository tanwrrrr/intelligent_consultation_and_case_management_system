import 'package:flutter/material.dart';

/// Toast notification category.
enum AdminToastType { success, error, warning, info }

/// Polished, compact floating toast card for the Admin portal.
/// Restores clear, visible semantic card backgrounds (especially the mint/teal-green success card)
/// with matching borders, rich typography, and soft elevation.
class AdminToast {
  static OverlayEntry? _currentEntry;

  static void show(
    BuildContext context, {
    required String message,
    String? title,
    AdminToastType type = AdminToastType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    _currentEntry?.remove();
    _currentEntry = null;

    final overlay = Overlay.maybeOf(context, rootOverlay: true) ??
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _AdminToastWidget(
        message: message,
        title: title,
        type: type,
        duration: duration,
        onDismiss: () {
          entry.remove();
          if (_currentEntry == entry) _currentEntry = null;
        },
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }

  static void showSuccess(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title ?? 'Success', type: AdminToastType.success);
  }

  static void showError(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title ?? 'Error', type: AdminToastType.error, duration: const Duration(seconds: 5));
  }

  static void showWarning(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title ?? 'Warning', type: AdminToastType.warning, duration: const Duration(seconds: 4));
  }

  static void showInfo(BuildContext context, String message, {String? title}) {
    show(context, message: message, title: title ?? 'Info', type: AdminToastType.info);
  }
}

class _AdminToastWidget extends StatefulWidget {
  final String message;
  final String? title;
  final AdminToastType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const _AdminToastWidget({
    required this.message,
    required this.title,
    required this.type,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_AdminToastWidget> createState() => _AdminToastWidgetState();
}

class _AdminToastWidgetState extends State<_AdminToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0.2, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();

    Future.delayed(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted) return;
    await _controller.reverse();
    if (mounted) widget.onDismiss();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  _ToastConfig get _config {
    switch (widget.type) {
      case AdminToastType.success:
        return const _ToastConfig(
          icon: Icons.check_circle_rounded,
          iconColor: Color(0xFF059669),
          iconBgColor: Color(0xFFD1FAE5),
          cardBgColor: Color(0xFFECFDF5),
          borderColor: Color(0xFF6EE7B7),
          titleColor: Color(0xFF065F46),
          messageColor: Color(0xFF047857),
          closeIconColor: Color(0xFF059669),
        );
      case AdminToastType.error:
        return const _ToastConfig(
          icon: Icons.error_rounded,
          iconColor: Color(0xFFDC2626),
          iconBgColor: Color(0xFFFEE2E2),
          cardBgColor: Color(0xFFFEF2F2),
          borderColor: Color(0xFFFECACA),
          titleColor: Color(0xFF991B1B),
          messageColor: Color(0xFFB91C1C),
          closeIconColor: Color(0xFFDC2626),
        );
      case AdminToastType.warning:
        return const _ToastConfig(
          icon: Icons.warning_rounded,
          iconColor: Color(0xFFD97706),
          iconBgColor: Color(0xFFFEF3C7),
          cardBgColor: Color(0xFFFFFBEB),
          borderColor: Color(0xFFFDE68A),
          titleColor: Color(0xFF92400E),
          messageColor: Color(0xFFB45309),
          closeIconColor: Color(0xFFD97706),
        );
      case AdminToastType.info:
        return const _ToastConfig(
          icon: Icons.info_rounded,
          iconColor: Color(0xFF2563EB),
          iconBgColor: Color(0xFFDBEAFE),
          cardBgColor: Color(0xFFEFF6FF),
          borderColor: Color(0xFFBFDBFE),
          titleColor: Color(0xFF1E40AF),
          messageColor: Color(0xFF1D4ED8),
          closeIconColor: Color(0xFF2563EB),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return SafeArea(
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.only(top: 20, right: 24),
          child: FadeTransition(
            opacity: _fadeAnim,
            child: SlideTransition(
              position: _slideAnim,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 320,
                    maxWidth: 380,
                  ),
                  decoration: BoxDecoration(
                    color: config.cardBgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: config.borderColor, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Soft Icon Badge
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: config.iconBgColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(config.icon, color: config.iconColor, size: 17),
                          ),
                        ),
                        const SizedBox(width: 11),

                        // Title + Message Stack
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.title != null) ...[
                                Text(
                                  widget.title!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: config.titleColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(
                                widget.message,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: config.messageColor,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Dismiss Cross
                        GestureDetector(
                          onTap: _dismiss,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: config.closeIconColor.withValues(alpha: 0.8),
                            ),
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

class _ToastConfig {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final Color cardBgColor;
  final Color borderColor;
  final Color titleColor;
  final Color messageColor;
  final Color closeIconColor;

  const _ToastConfig({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.cardBgColor,
    required this.borderColor,
    required this.titleColor,
    required this.messageColor,
    required this.closeIconColor,
  });
}
