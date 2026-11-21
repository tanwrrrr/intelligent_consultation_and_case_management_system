import 'package:flutter/material.dart';

class AdminTableColumn {
  final String title;
  final int flex;
  final double? fixedWidth;
  final Alignment alignment;
  final bool showSort;

  const AdminTableColumn({
    required this.title,
    this.flex = 1,
    this.fixedWidth,
    this.alignment = Alignment.centerLeft,
    this.showSort = true,
  });
}

/// Compact, responsive Saas table card matching Image 2
class AdminCompactTable<T> extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget> headerActions;
  final TextEditingController? searchController;
  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final List<Widget> filterDropdowns;
  final List<AdminTableColumn> columns;
  final List<T> items;
  final List<Widget> Function(T item, int index) rowBuilder;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRefresh;
  final String emptyTitle;
  final String emptySubtitle;
  final Widget? emptyAction;
  final IconData emptyIcon;
  final String? sortColumnTitle;
  final bool sortAscending;
  final void Function(String columnTitle, bool ascending)? onSort;

  const AdminCompactTable({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.headerActions = const [],
    this.searchController,
    this.searchHint = 'Search by name, ID, or email...',
    this.onSearchChanged,
    this.filterDropdowns = const [],
    required this.columns,
    required this.items,
    required this.rowBuilder,
    this.isLoading = false,
    this.errorMessage,
    this.onRefresh,
    this.emptyTitle = 'No records found',
    this.emptySubtitle = 'Try another search or adjust your filters.',
    this.emptyAction,
    this.emptyIcon = Icons.school_rounded,
    this.sortColumnTitle,
    this.sortAscending = true,
    this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ─── Header & Action Buttons (matching Image 2) ───────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: const Color(0xFF2563EB), size: 28),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle!,
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (headerActions.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: headerActions,
                  ),
                ],
              ],
            ),
          ),

          // ─── Search & Filter Bar (matching Image 2: exact 1-row layout) ───────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 700;

                final searchField = SizedBox(
                  height: 38,
                  child: TextField(
                    controller: searchController,
                    onChanged: onSearchChanged,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: searchHint,
                      hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1), width: 1),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.4),
                      ),
                    ),
                  ),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      if (filterDropdowns.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: filterDropdowns,
                        ),
                      ],
                    ],
                  );
                }

                // Normal Desktop: Single row with search flexible and filters beside it
                return Row(
                  children: [
                    Expanded(child: searchField),
                    for (final filter in filterDropdowns) ...[
                      const SizedBox(width: 10),
                      filter,
                    ],
                  ],
                );
              },
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // ─── Table Content ────────────────────────────────────────────────────────
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(strokeWidth: 2.5),
                    SizedBox(height: 14),
                    Text('Loading records...', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
            )
          else if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 40, color: Color(0xFFEF4444)),
                    const SizedBox(height: 10),
                    Text(errorMessage!, style: const TextStyle(color: Color(0xFFEF4444), fontSize: 13.5)),
                    if (onRefresh != null) ...[
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: onRefresh,
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                        child: const Text('Try Again'),
                      ),
                    ],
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
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(emptyIcon, size: 30, color: const Color(0xFF2563EB)),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      emptyTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Text(
                        emptySubtitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
                      ),
                    ),
                    if (emptyAction != null) ...[
                      const SizedBox(height: 16),
                      emptyAction!,
                    ],
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                const double minTableWidth = 1080;
                final double tableWidth = constraints.maxWidth < minTableWidth ? minTableWidth : constraints.maxWidth;

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ─── Header Row (matching Image 2) ──────────────────────────────
                        Container(
                          height: 50,
                          color: const Color(0xFFF8FAFC),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: [
                              for (int i = 0; i < columns.length; i++)
                                _buildColumnHeader(columns[i], i == columns.length - 1),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),

                        // ─── Data Rows (matching Image 2: compact 48-52px) ───────────────
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          itemBuilder: (context, idx) {
                            final cells = rowBuilder(items[idx], idx);
                            return _AdminTableRow(
                              cells: cells,
                              columns: columns,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

          // ─── Footer Count Bar ─────────────────────────────────────────────────────
          if (!isLoading && items.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                'Showing ${items.length} record${items.length == 1 ? '' : 's'}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildColumnHeader(AdminTableColumn col, bool isLast) {
    final isActive = sortColumnTitle != null &&
        sortColumnTitle!.toUpperCase() == col.title.toUpperCase();

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            col.title.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isActive ? const Color(0xFF2563EB) : const Color(0xFF475569),
              letterSpacing: 0.4,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ),
        if (col.showSort) ...[
          const SizedBox(width: 4),
          Icon(
            isActive
                ? (sortAscending
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded)
                : Icons.unfold_more_rounded,
            size: 14,
            color: isActive ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
          ),
        ],
      ],
    );

    Widget headerWidget;
    if (col.showSort && onSort != null) {
      headerWidget = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: () {
            final nextAscending = isActive ? !sortAscending : true;
            onSort!(col.title, nextAscending);
          },
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: content,
          ),
        ),
      );
    } else {
      headerWidget = content;
    }

    final padding = EdgeInsets.only(right: isLast ? 0 : 20);

    if (col.fixedWidth != null) {
      return Padding(
        padding: padding,
        child: SizedBox(
          width: col.fixedWidth,
          child: Align(alignment: col.alignment, child: headerWidget),
        ),
      );
    }

    return Expanded(
      flex: col.flex,
      child: Padding(
        padding: padding,
        child: Align(alignment: col.alignment, child: headerWidget),
      ),
    );
  }
}

class _AdminTableRow extends StatefulWidget {
  final List<Widget> cells;
  final List<AdminTableColumn> columns;

  const _AdminTableRow({
    required this.cells,
    required this.columns,
  });

  @override
  State<_AdminTableRow> createState() => _AdminTableRowState();
}

class _AdminTableRowState extends State<_AdminTableRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: _isHovered ? const Color(0xFFF8FAFC) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(
          children: [
            for (int i = 0; i < widget.cells.length && i < widget.columns.length; i++)
              _buildCell(widget.cells[i], widget.columns[i], i == widget.columns.length - 1),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(Widget cell, AdminTableColumn col, bool isLast) {
    final padding = EdgeInsets.only(right: isLast ? 0 : 20);

    if (col.fixedWidth != null) {
      return Padding(
        padding: padding,
        child: SizedBox(
          width: col.fixedWidth,
          child: Align(alignment: col.alignment, child: cell),
        ),
      );
    }

    return Expanded(
      flex: col.flex,
      child: Padding(
        padding: padding,
        child: Align(alignment: col.alignment, child: cell),
      ),
    );
  }
}

/// Helper for building compact direct row action buttons: [👁] [✏] [🚫 / ✅]
/// No more-options (...) popup menu — all actions are visible directly in the row.
class AdminTableActions extends StatelessWidget {
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback? onToggleActive;
  final bool isCurrentlyActive;
  final String status;
  final VoidCallback? onApproveLecturer;
  final VoidCallback? onRejectLecturer;
  final VoidCallback? onResendInvite;
  final String? activateTooltip;
  final String? deactivateTooltip;

  const AdminTableActions({
    super.key,
    required this.onView,
    required this.onEdit,
    this.onToggleActive,
    this.isCurrentlyActive = true,
    this.status = 'ACTIVE',
    this.onApproveLecturer,
    this.onRejectLecturer,
    this.onResendInvite,
    this.activateTooltip,
    this.deactivateTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isPendingApproval = status == 'PENDING_APPROVAL';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // View Button
        _buildActionIconBtn(
          icon: Icons.visibility_outlined,
          tooltip: 'View Details',
          iconColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
          borderColor: const Color(0xFFBFDBFE),
          onTap: onView,
        ),
        const SizedBox(width: 6),

        // Edit Button
        _buildActionIconBtn(
          icon: Icons.edit_outlined,
          tooltip: 'Edit Details',
          iconColor: const Color(0xFF475569),
          bgColor: Colors.white,
          borderColor: const Color(0xFFE2E8F0),
          onTap: onEdit,
        ),

        // Resend Invite Button (for INVITED or PENDING_VERIFICATION users)
        if (onResendInvite != null) ...[
          const SizedBox(width: 6),
          _buildActionIconBtn(
            icon: Icons.mark_email_unread_outlined,
            tooltip: 'Resend Invitation Email',
            iconColor: const Color(0xFF0284C7),
            bgColor: const Color(0xFFF0F9FF),
            borderColor: const Color(0xFFBAE6FD),
            onTap: onResendInvite!,
          ),
        ],

        // Direct Toggle Active / Eligibility Button
        if (onToggleActive != null && !isPendingApproval) ...[
          const SizedBox(width: 6),
          _buildActionIconBtn(
            icon: isCurrentlyActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
            tooltip: isCurrentlyActive
                ? (deactivateTooltip ?? 'Deactivate Account')
                : (activateTooltip ?? 'Activate Account'),
            iconColor: isCurrentlyActive ? const Color(0xFFDC2626) : const Color(0xFF059669),
            bgColor: isCurrentlyActive ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
            borderColor: isCurrentlyActive ? const Color(0xFFFECACA) : const Color(0xFFA7F3D0),
            onTap: onToggleActive!,
          ),
        ],

        // Direct Approve / Reject Buttons (if pending approval)
        if (isPendingApproval) ...[
          if (onApproveLecturer != null) ...[
            const SizedBox(width: 6),
            _buildActionIconBtn(
              icon: Icons.check_circle_outline_rounded,
              tooltip: 'Approve Lecturer',
              iconColor: const Color(0xFF059669),
              bgColor: const Color(0xFFECFDF5),
              borderColor: const Color(0xFFA7F3D0),
              onTap: onApproveLecturer!,
            ),
          ],
          if (onRejectLecturer != null) ...[
            const SizedBox(width: 6),
            _buildActionIconBtn(
              icon: Icons.cancel_outlined,
              tooltip: 'Reject Application',
              iconColor: const Color(0xFFDC2626),
              bgColor: const Color(0xFFFEF2F2),
              borderColor: const Color(0xFFFECACA),
              onTap: onRejectLecturer!,
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildActionIconBtn({
    required IconData icon,
    required String tooltip,
    required Color iconColor,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: Icon(icon, size: 15, color: iconColor),
          ),
        ),
      ),
    );
  }
}

/// Compact Anchored Dropdown Filter for Table Toolbar matching Image 2.
/// Always opens directly BELOW the field with aligned left edges and max-height scrolling.
class AdminTableDropdownFilter extends StatelessWidget {
  final String label;
  final IconData? icon;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;
  final double? width;

  const AdminTableDropdownFilter({
    super.key,
    required this.label,
    this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    DropdownMenuItem<String>? currentItem;
    for (final it in items) {
      if (it.value == value) {
        currentItem = it;
        break;
      }
    }
    currentItem ??= items.isNotEmpty ? items.first : null;

    return Theme(
      data: Theme.of(context).copyWith(
        hoverColor: const Color(0xFFF1F5F9),
        highlightColor: const Color(0xFFEFF6FF),
      ),
      child: PopupMenuButton<String>(
        tooltip: '',
        position: PopupMenuPosition.under,
        offset: const Offset(0, 4),
        elevation: 6,
        color: Colors.white,
        constraints: BoxConstraints(
          minWidth: width ?? 140,
          maxHeight: 280,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        onSelected: (val) => onChanged(val),
        itemBuilder: (ctx) {
          return items.map((item) {
            final isSelected = item.value == value;
            return PopupMenuItem<String>(
              value: item.value,
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFEFF6FF) : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: DefaultTextStyle(
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1E293B),
                        ),
                        overflow: TextOverflow.ellipsis,
                        child: item.child,
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.check_rounded, size: 14, color: Color(0xFF2563EB)),
                    ],
                  ],
                ),
              ),
            );
          }).toList();
        },
        child: Container(
          height: 38,
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: const Color(0xFF64748B)),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: currentItem != null
                    ? DefaultTextStyle(
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                        overflow: TextOverflow.ellipsis,
                        child: currentItem.child,
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF64748B)),
            ],
          ),
        ),
      ),
    );
  }
}

