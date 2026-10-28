import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/profile_provider.dart';
import 'components/admin_data_table.dart';
import 'components/admin_status_badge.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  String _selectedRole = 'ALL';
  String _selectedStatus = 'ALL';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUsers();
    });
  }

  void _loadUsers() {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    profileProvider.fetchAdminUsers(
      role: _selectedRole == 'ALL' ? null : _selectedRole,
      status: _selectedStatus == 'ALL' ? null : _selectedStatus,
      search: _searchController.text.trim(),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddUserDialog() {
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final idNumberCtrl = TextEditingController();
    final deptFacultyCtrl = TextEditingController();
    String role = 'STUDENT';
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.person_add_rounded, color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 12),
              const Text('Add New User Account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Account Role', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'STUDENT', child: Text('Student')),
                        DropdownMenuItem(value: 'LECTURER', child: Text('Lecturer')),
                        DropdownMenuItem(value: 'ADMIN', child: Text('Administrator')),
                      ],
                      onChanged: (val) => setDialogState(() => role = val ?? 'STUDENT'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: fullNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Full Name *',
                        hintText: 'e.g. John Doe / Dr. Sarah Tan',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please enter full name' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: emailCtrl,
                      decoration: InputDecoration(
                        labelText: 'Email Address *',
                        hintText: 'e.g. user@university.edu',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (val) => val == null || !val.contains('@') ? 'Valid email is required' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: phoneCtrl,
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        hintText: '+60123456789',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (role == 'STUDENT')
                      TextFormField(
                        controller: idNumberCtrl,
                        decoration: InputDecoration(
                          labelText: 'Student ID Number *',
                          hintText: 'e.g. STU-2026-001',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    if (role == 'LECTURER')
                      TextFormField(
                        controller: idNumberCtrl,
                        decoration: InputDecoration(
                          labelText: 'Staff ID Number *',
                          hintText: 'e.g. STF-1001',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: deptFacultyCtrl,
                      decoration: InputDecoration(
                        labelText: role == 'STUDENT' ? 'Program / Faculty' : 'Department',
                        hintText: role == 'STUDENT' ? 'Bachelor of Computer Science' : 'Department of Software Engineering',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState?.validate() != true) return;
                final profileProv = Provider.of<ProfileProvider>(context, listen: false);
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(dialogCtx);

                final payload = {
                  'full_name': fullNameCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'phone_number': phoneCtrl.text.trim(),
                  'role': role,
                  'id_number': idNumberCtrl.text.trim().isNotEmpty ? idNumberCtrl.text.trim() : null,
                  'department': deptFacultyCtrl.text.trim().isNotEmpty ? deptFacultyCtrl.text.trim() : null,
                };

                final success = await profileProv.adminCreateUser(payload);
                navigator.pop();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(success ? 'User account created successfully!' : (profileProv.errorMessage ?? 'Failed to create user')),
                    backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              child: const Text('Create User'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditUserDialog(Map<String, dynamic> user) {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;
    final fullNameCtrl = TextEditingController(text: user['full_name'] ?? '');
    final phoneCtrl = TextEditingController(text: user['phone_number'] ?? '');
    String role = user['role_name'] ?? 'STUDENT';
    String status = user['status'] ?? 'ACTIVE';

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.edit_note_rounded, color: Color(0xFFD97706)),
              ),
              const SizedBox(width: 12),
              Text('Edit User Account #${user['id']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: fullNameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: phoneCtrl,
                  decoration: InputDecoration(
                    labelText: 'Phone Number',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: InputDecoration(
                    labelText: 'Change Role',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'STUDENT', child: Text('Student')),
                    DropdownMenuItem(value: 'LECTURER', child: Text('Lecturer')),
                    DropdownMenuItem(value: 'ADMIN', child: Text('Administrator')),
                  ],
                  onChanged: (val) => setDialogState(() => role = val ?? role),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: InputDecoration(
                    labelText: 'Account Status',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'ACTIVE', child: Text('Active (Normal Access)')),
                    DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive (Deactivated)')),
                    DropdownMenuItem(value: 'SUSPENDED', child: Text('Suspended (Restricted)')),
                  ],
                  onChanged: (val) => setDialogState(() => status = val ?? status),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final profileProv = Provider.of<ProfileProvider>(context, listen: false);
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(dialogCtx);
                final success = await profileProv.adminUpdateUser(userId, {
                  'full_name': fullNameCtrl.text.trim(),
                  'phone_number': phoneCtrl.text.trim(),
                  'role': role,
                  'status': status,
                });
                navigator.pop();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(success ? 'User updated successfully!' : 'Failed to update user'),
                    backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showToggleStatusDialog(Map<String, dynamic> user) {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;
    final currentStatus = user['status'] ?? 'ACTIVE';
    final isCurrentlyActive = currentStatus == 'ACTIVE';
    final targetStatus = isCurrentlyActive ? 'INACTIVE' : 'ACTIVE';
    final actionLabel = isCurrentlyActive ? 'Deactivate Account' : 'Activate Account';

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isCurrentlyActive ? Icons.block_outlined : Icons.check_circle_outline_rounded,
              color: isCurrentlyActive ? const Color(0xFFEF4444) : const Color(0xFF10B981),
              size: 26,
            ),
            const SizedBox(width: 10),
            Text('Confirm $actionLabel', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to ${isCurrentlyActive ? 'deactivate' : 'activate'} user "${user['full_name']}" (${user['email']})?',
              style: const TextStyle(fontSize: 13.5, height: 1.4, color: Color(0xFF0F172A)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFF64748B)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCurrentlyActive
                          ? 'Historical records (consultations, cases, attendance, and reviews) will remain preserved in the system.'
                          : 'The user will be able to log in and access system functions again.',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final profileProv = Provider.of<ProfileProvider>(context, listen: false);
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(dialogCtx);
              final success = await profileProv.updateUserStatus(userId, targetStatus);
              navigator.pop();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(success ? 'User $actionLabel completed successfully' : (profileProv.errorMessage ?? 'Status update failed')),
                  backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrentlyActive ? const Color(0xFFEF4444) : const Color(0xFF10B981),
              foregroundColor: Colors.white,
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }

  void _showViewDetailsDialog(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFEFF6FF),
              child: Text(
                (user['full_name']?.toString().isNotEmpty == true ? user['full_name'][0] : 'U').toUpperCase(),
                style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user['full_name'] ?? 'User Details', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text(user['email'] ?? '', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailItem('User ID', '#${user['id']}'),
              _buildDetailItem('Role', user['role_name'] ?? 'STUDENT'),
              _buildDetailItem('Account Status', user['status'] ?? 'ACTIVE'),
              _buildDetailItem('Phone Number', user['phone_number'] ?? 'Not provided'),
              _buildDetailItem('Registered Date', user['created_at']?.toString().substring(0, 10) ?? 'N/A'),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
            ),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final users = profileProvider.adminUsers;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: AdminDataTableCard<Map<String, dynamic>>(
        title: 'User Account Administration',
        subtitle: 'Manage student, lecturer, and administrator accounts, roles, and status',
        isLoading: profileProvider.isLoading,
        errorMessage: profileProvider.errorMessage,
        onRefresh: _loadUsers,
        headerAction: ElevatedButton.icon(
          onPressed: _showAddUserDialog,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.person_add_rounded, size: 18),
          label: const Text('Add User', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        filterWidgets: [
          // Search Input
          SizedBox(
            width: 240,
            height: 40,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search users...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
              ),
              onSubmitted: (_) => _loadUsers(),
            ),
          ),

          // Role Filter Dropdown
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedRole,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Roles', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'STUDENT', child: Text('Student', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'LECTURER', child: Text('Lecturer', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'ADMIN', child: Text('Admin', style: TextStyle(fontSize: 13))),
                ],
                onChanged: (val) {
                  setState(() => _selectedRole = val ?? 'ALL');
                  _loadUsers();
                },
              ),
            ),
          ),

          // Status Filter Dropdown
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Statuses', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'ACTIVE', child: Text('Active', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive', style: TextStyle(fontSize: 13))),
                  DropdownMenuItem(value: 'SUSPENDED', child: Text('Suspended', style: TextStyle(fontSize: 13))),
                ],
                onChanged: (val) {
                  setState(() => _selectedStatus = val ?? 'ALL');
                  _loadUsers();
                },
              ),
            ),
          ),
        ],
        columnHeaders: const [
          'User ID',
          'Name',
          'Email',
          'Role',
          'Status',
          'Created Date',
          'Actions',
        ],
        items: users,
        rowBuilder: (user) {
          final role = user['role_name'] ?? 'STUDENT';
          final status = user['status'] ?? 'ACTIVE';
          final isCurrentlyActive = status == 'ACTIVE';

          return [
            Text('#${user['id']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: const Color(0xFFEFF6FF),
                  child: Text(
                    (user['full_name']?.toString().isNotEmpty == true ? user['full_name'][0] : 'U').toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(user['full_name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            Text(user['email'] ?? '', style: const TextStyle(color: Color(0xFF475569))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: role == 'ADMIN'
                    ? const Color(0xFFFEF2F2)
                    : role == 'LECTURER'
                        ? const Color(0xFFF5F3FF)
                        : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                role,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: role == 'ADMIN'
                      ? const Color(0xFFB91C1C)
                      : role == 'LECTURER'
                          ? const Color(0xFF7C3AED)
                          : const Color(0xFF1D4ED8),
                ),
              ),
            ),
            AdminStatusBadge(status: status),
            Text(user['created_at']?.toString().substring(0, 10) ?? '—'),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF2563EB)),
                  tooltip: 'View Details',
                  onPressed: () => _showViewDetailsDialog(user),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFFD97706)),
                  tooltip: 'Edit User / Change Role',
                  onPressed: () => _showEditUserDialog(user),
                ),
                IconButton(
                  icon: Icon(
                    isCurrentlyActive ? Icons.block_outlined : Icons.check_circle_outline_rounded,
                    size: 18,
                    color: isCurrentlyActive ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                  ),
                  tooltip: isCurrentlyActive ? 'Deactivate Account' : 'Activate Account',
                  onPressed: () => _showToggleStatusDialog(user),
                ),
              ],
            ),
          ];
        },
      ),
    );
  }
}
