import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A Malaysian phone number input widget.
///
/// Shows a fixed "🇲🇾 +60" prefix badge on the left and an editable
/// [TextField] on the right.  The [controller] holds ONLY the national
/// part — digits after "+60" (e.g. "128889999").
///
/// Usage:
/// ```dart
/// MyPhoneInputField(
///   controller: _phoneController,
///   errorText: _phoneError,
/// )
/// ```
class MyPhoneInputField extends StatelessWidget {
  final TextEditingController controller;
  final String? errorText;
  final String? hintText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;

  const MyPhoneInputField({
    super.key,
    required this.controller,
    this.errorText,
    this.hintText = 'e.g. 128889999',
    this.enabled = true,
    this.onChanged,
    this.focusNode,
  });

  // Design tokens matching UniConsult blue/white palette
  static const _borderRadius = 10.0;
  static const _borderColor = Color(0xFFCBD5E1); // Slate-300
  static const _errorColor = Color(0xFFDC2626);
  static const _primaryBlue = Color(0xFF2563EB);
  static const _prefixBg = Color(0xFFEFF6FF); // Blue-50

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            color: enabled ? Colors.white : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(_borderRadius),
            border: Border.all(
              color: hasError ? _errorColor : _borderColor,
              width: hasError ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Fixed "+60" prefix badge ─────────────────────────────────
              Container(
                decoration: const BoxDecoration(
                  color: _prefixBg,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(_borderRadius - 1),
                    bottomLeft: Radius.circular(_borderRadius - 1),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: const Text(
                  '🇲🇾  +60',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _primaryBlue,
                    letterSpacing: 0.3,
                  ),
                ),
              ),

              // ── Divider ───────────────────────────────────────────────────
              Container(
                width: 1,
                height: 28,
                color: hasError ? _errorColor.withValues(alpha: 0.4) : _borderColor,
              ),

              // ── Editable national number field ───────────────────────────
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10), // max 10 national digits
                  ],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.w400,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    isDense: true,
                  ),
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ),

        // ── Inline error text ─────────────────────────────────────────────
        if (hasError) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              errorText!,
              style: const TextStyle(
                fontSize: 11.5,
                color: _errorColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
