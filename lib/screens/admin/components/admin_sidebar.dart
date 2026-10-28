import 'package:flutter/material.dart';

class AdminSidebarItem {
  final IconData icon;
  final String title;
  final int index;
  final String? badge;

  const AdminSidebarItem({
    required this.icon,
    required this.title,
    required this.index,
    this.badge,
  });
}

class AdminSidebar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;

  const AdminSidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.isCollapsed,
    required this.onToggleCollapse,
  });

  @override
  State<AdminSidebar> createState() => _AdminSidebarState();
}

class _AdminSidebarState extends State<AdminSidebar> {
  int? _hoveredIndex;

  static const List<AdminSidebarItem> _menuItems = [
    AdminSidebarItem(icon: Icons.dashboard_rounded, title: 'Dashboard', index: 0),
    AdminSidebarItem(icon: Icons.people_alt_rounded, title: 'User Management', index: 1),
    AdminSidebarItem(icon: Icons.event_note_rounded, title: 'Consultation Management', index: 2),
    AdminSidebarItem(icon: Icons.folder_shared_rounded, title: 'Case Monitoring', index: 3),
    AdminSidebarItem(icon: Icons.star_half_rounded, title: 'Feedback & Ratings', index: 4),
    AdminSidebarItem(icon: Icons.analytics_rounded, title: 'Analytics & Reports', index: 5),
  ];

  @override
  Widget build(BuildContext context) {
    final double width = widget.isCollapsed ? 76.0 : 250.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      width: width,
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A), // Modern Dark Slate
        border: Border(
          right: BorderSide(color: Color(0xFF1E293B), width: 1.2),
        ),
      ),
      child: Column(
        children: [
          // Sidebar Brand Header
          _buildBrandHeader(),
          const Divider(color: Color(0xFF1E293B), height: 1),
          const SizedBox(height: 12),

          // Menu Items List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              itemCount: _menuItems.length,
              itemBuilder: (context, i) {
                final item = _menuItems[i];
                final isSelected = widget.selectedIndex == item.index;
                final isHovered = _hoveredIndex == item.index;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hoveredIndex = item.index),
                    onExit: (_) => setState(() => _hoveredIndex = null),
                    child: Tooltip(
                      message: widget.isCollapsed ? item.title : '',
                      waitDuration: const Duration(milliseconds: 300),
                      child: InkWell(
                        onTap: () => widget.onItemSelected(item.index),
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: EdgeInsets.symmetric(
                            horizontal: widget.isCollapsed ? 12 : 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF2563EB) // Royal Blue Active
                                : isHovered
                                    ? const Color(0xFF1E293B) // Slate-800 Hover
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: widget.isCollapsed
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              Icon(
                                item.icon,
                                size: 20,
                                color: isSelected
                                    ? Colors.white
                                    : isHovered
                                        ? const Color(0xFF93C5FD)
                                        : const Color(0xFF94A3B8),
                              ),
                              if (!widget.isCollapsed) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : isHovered
                                              ? Colors.white
                                              : const Color(0xFF94A3B8),
                                      fontSize: 13.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.badge != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      item.badge!,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Collapse / Expand Toggle Button
          const Divider(color: Color(0xFF1E293B), height: 1),
          _buildCollapseFooter(),
        ],
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(
        horizontal: widget.isCollapsed ? 12 : 18,
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisAlignment: widget.isCollapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          if (!widget.isCollapsed) ...[
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'UniConsult',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Admin Portal',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCollapseFooter() {
    return InkWell(
      onTap: widget.onToggleCollapse,
      hoverColor: const Color(0xFF1E293B),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: widget.isCollapsed
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          children: [
            if (!widget.isCollapsed)
              const Text(
                'Collapse Sidebar',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            Icon(
              widget.isCollapsed
                  ? Icons.keyboard_double_arrow_right_rounded
                  : Icons.keyboard_double_arrow_left_rounded,
              color: const Color(0xFF94A3B8),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
