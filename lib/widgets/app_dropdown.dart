  import 'package:flutter/material.dart';

class AppDropdownItem<T> {
  final T value;
  final String label;
  final Widget? leading;

  const AppDropdownItem({
    required this.value,
    required this.label,
    this.leading,
  });
}

/// A modern, compact, anchored dropdown widget that ALWAYS opens directly
/// BELOW its field (never centering the selected item vertically).
///
/// Features:
/// 1. Anchored cleanly beneath the input field with [PopupMenuPosition.under].
/// 2. Left-aligned with field width or minimum width constraints.
/// 3. Highlights the active selection without shifting popup menu vertically.
/// 4. Built-in max height scrolling when option lists are long.
/// 5. Automatically flips upwards if insufficient space exists near bottom of viewport.
/// 6. Multi-line wrapping for long names (e.g. academic programmes).
class AppDropdown<T> extends StatelessWidget {
  final T value;
  final List<AppDropdownItem<T>> items;
  final ValueChanged<T> onChanged;
  final double? width;
  final double? minWidth;
  final double height;
  final Widget? prefixIcon;
  final EdgeInsetsGeometry? padding;
  final BoxDecoration? decoration;
  final TextStyle? textStyle;

  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.width,
    this.minWidth,
    this.height = 38,
    this.prefixIcon,
    this.padding,
    this.decoration,
    this.textStyle,
  });

  AppDropdownItem<T>? get _selectedItem {
    for (final item in items) {
      if (item.value == value) return item;
    }
    return items.isNotEmpty ? items.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedItem;

    final defaultDecoration = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
    );

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final parentWidth = constraints.maxWidth;
        final resolvedFieldWidth = (width != null && width!.isFinite && width! > 0)
            ? width!
            : (parentWidth.isFinite && parentWidth > 0 ? parentWidth : 180.0);

        final resolvedMinWidth = (minWidth != null && minWidth!.isFinite)
            ? minWidth!
            : resolvedFieldWidth;

        final resolvedMaxWidth = (width != null && width!.isFinite)
            ? width!
            : (parentWidth.isFinite && parentWidth > 0 ? parentWidth : 480.0);

        return Theme(
          data: Theme.of(context).copyWith(
            hoverColor: const Color(0xFFF1F5F9),
            highlightColor: const Color(0xFFEFF6FF),
          ),
          child: PopupMenuButton<T>(
            tooltip: selected?.label ?? '',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 4),
            elevation: 4,
            color: Colors.white,
            constraints: BoxConstraints(
              minWidth: resolvedMinWidth,
              maxWidth: resolvedMaxWidth < resolvedMinWidth ? resolvedMinWidth : resolvedMaxWidth,
              maxHeight: 280,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            onSelected: onChanged,
            itemBuilder: (ctx) {
              return items.map((item) {
                final isSelected = item.value == value;
                return PopupMenuItem<T>(
                  value: item.value,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (item.leading != null) ...[
                          item.leading!,
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1E293B),
                              height: 1.35,
                            ),
                            softWrap: true,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.check_rounded, size: 16, color: Color(0xFF2563EB)),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList();
            },
            child: Container(
              width: width,
              height: height,
              constraints: minWidth != null && minWidth!.isFinite ? BoxConstraints(minWidth: minWidth!) : null,
              padding: padding ?? const EdgeInsets.symmetric(horizontal: 10),
              decoration: decoration ?? defaultDecoration,
              child: Row(
                mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (prefixIcon != null) ...[
                    prefixIcon!,
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      selected?.label ?? '',
                      style: textStyle ??
                          const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Color(0xFF64748B),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Form-field variant of [AppDropdown] designed specifically for modal forms.
///
/// Features:
/// 1. Integrates with Flutter's [Form] validation (`validator`, `onSaved`).
/// 2. Always opens directly BELOW the field with [PopupMenuPosition.under].
/// 3. Wraps long names (such as academic programmes) across 2-3 lines cleanly.
/// 4. Displays full item name as hover tooltip over the field trigger.
/// 5. Highlights the selected option without shifting the menu around it.
/// 6. Bounded height (320px) with internal smooth scrolling.
class AppDropdownFormField<T> extends FormField<T> {
  final List<AppDropdownItem<T>> items;
  final ValueChanged<T>? onSelectionChanged;
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final Widget? prefixIcon;
  final double? popupMinWidth;
  final double? popupMaxWidth;

  AppDropdownFormField({
    super.key,
    super.initialValue,
    required this.items,
    this.onSelectionChanged,
    this.labelText,
    this.hintText,
    this.helperText,
    this.prefixIcon,
    this.popupMinWidth,
    this.popupMaxWidth,
    super.validator,
    super.onSaved,
    super.enabled = true,
    super.autovalidateMode = AutovalidateMode.disabled,
  }) : super(
          builder: (FormFieldState<T> state) {
            final context = state.context;
            final currentValue = state.value;

            AppDropdownItem<T>? selectedItem;
            for (final it in items) {
              if (it.value == currentValue) {
                selectedItem = it;
                break;
              }
            }

            final hasError = state.hasError;
            final errorText = state.errorText;

            return LayoutBuilder(
              builder: (ctx, constraints) {
                final fieldWidth = constraints.maxWidth;
                final resolvedMinWidth = popupMinWidth ?? (fieldWidth.isFinite && fieldWidth > 0 ? fieldWidth : 280.0);
                final resolvedMaxWidth = popupMaxWidth ?? (fieldWidth.isFinite && fieldWidth > 0 ? fieldWidth : 560.0);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (labelText != null) ...[
                      Text(
                        labelText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Theme(
                      data: Theme.of(context).copyWith(
                        hoverColor: const Color(0xFFF1F5F9),
                        highlightColor: const Color(0xFFEFF6FF),
                      ),
                      child: PopupMenuButton<T>(
                        tooltip: selectedItem?.label ?? hintText ?? '',
                        position: PopupMenuPosition.under,
                        offset: const Offset(0, 4),
                        elevation: 6,
                        color: Colors.white,
                        constraints: BoxConstraints(
                          minWidth: resolvedMinWidth,
                          maxWidth: resolvedMaxWidth,
                          maxHeight: 300,
                        ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    onSelected: enabled
                        ? (val) {
                            state.didChange(val);
                            onSelectionChanged?.call(val);
                          }
                        : null,
                    itemBuilder: (ctx) {
                      return items.map((item) {
                        final isSelected = item.value == currentValue;
                        return PopupMenuItem<T>(
                          value: item.value,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (item.leading != null) ...[
                                  item.leading!,
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    item.label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1E293B),
                                      height: 1.35,
                                    ),
                                    softWrap: true,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isSelected) ...[
                                  const SizedBox(width: 8),
                                  const Icon(Icons.check_rounded, size: 16, color: Color(0xFF2563EB)),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList();
                    },
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: enabled ? Colors.white : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: hasError ? const Color(0xFFDC2626) : const Color(0xFFCBD5E1),
                          width: hasError ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (prefixIcon != null) ...[
                            prefixIcon,
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              selectedItem?.label ?? hintText ?? 'Select an option...',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selectedItem != null ? FontWeight.w500 : FontWeight.w400,
                                color: selectedItem != null
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFF94A3B8),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasError && errorText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    errorText,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFDC2626),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ] else if (helperText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    helperText,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
}
