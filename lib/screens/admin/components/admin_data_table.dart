import 'dart:math' show max;
import 'package:flutter/material.dart';

class AdminDataTableCard<T> extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? headerAction;
  final List<Widget> filterWidgets;
  final VoidCallback? onRefresh;
  final bool isLoading;
  final String? errorMessage;
  final List<String> columnHeaders;
  final List<T> items;
  final List<Widget> Function(T item) rowBuilder;
  final String emptyMessage;
  final String? emptyTitle;
  final String? emptySubtitle;
  final Widget? emptyAction;
  final IconData emptyIcon;

  const AdminDataTableCard({
    super.key,
    required this.title,
    this.subtitle,
    this.headerAction,
    this.filterWidgets = const [],
    this.onRefresh,
    this.isLoading = false,
    this.errorMessage,
    required this.columnHeaders,
    required this.items,
    required this.rowBuilder,
    this.emptyMessage = 'No records found',
    this.emptyTitle,
    this.emptySubtitle,
    this.emptyAction,
    this.emptyIcon = Icons.inbox_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header & Toolbar
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title + Top Action
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ],
                    ),
                    ?headerAction,
                  ],
                ),


                // Filter & Search Toolbar
                if (filterWidgets.isNotEmpty || onRefresh != null) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ...filterWidgets,
                      if (onRefresh != null)
                        Tooltip(
                          message: 'Refresh Table Data',
                          child: OutlinedButton.icon(
                            onPressed: isLoading ? null : onRefresh,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF475569),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Refresh', style: TextStyle(fontSize: 13)),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Table Content
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.error_outline, size: 36, color: Color(0xFFEF4444)),
                    const SizedBox(height: 8),
                    Text(errorMessage!, style: const TextStyle(color: Color(0xFFEF4444))),
                    const SizedBox(height: 12),
                    if (onRefresh != null)
                      ElevatedButton(
                        onPressed: onRefresh,
                        child: const Text('Try Again'),
                      ),
                  ],
                ),
              ),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(emptyIcon, size: 36, color: const Color(0xFF94A3B8)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      emptyTitle ?? emptyMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    if (emptySubtitle != null) ...[
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Text(
                          emptySubtitle!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                        ),
                      ),
                    ],
                    if (emptyAction != null) ...[
                      const SizedBox(height: 18),
                      emptyAction!,
                    ],
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: max(800, constraints.maxWidth - 2)),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 72,
                      headingRowHeight: 48,
                      dataRowColor: WidgetStateProperty.resolveWith<Color>((states) {
                        if (states.contains(WidgetState.hovered)) {
                          return const Color(0xFFF1F5F9);
                        }
                        return Colors.white;
                      }),
                      headingTextStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                        letterSpacing: 0.5,
                      ),
                      dataTextStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF1E293B),
                      ),
                      columns: columnHeaders
                          .map((h) => DataColumn(label: Text(h.toUpperCase())))
                          .toList(),
                      rows: items.map((item) {
                        final cells = rowBuilder(item);
                        return DataRow(
                          cells: cells.map((w) => DataCell(w)).toList(),
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),

          if (!isLoading && items.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                '${items.length} record${items.length == 1 ? '' : 's'}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
