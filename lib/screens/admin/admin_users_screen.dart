import 'package:flutter/services.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/academic_directory.dart';
import '../../core/utils/name_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/phone_utils.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/my_phone_input_field.dart';
import 'components/admin_compact_table.dart';
import 'components/admin_confirm_dialog.dart';
import 'components/admin_edit_account_modal.dart';
import 'components/admin_modal_card.dart';
import 'components/admin_status_badge.dart';
import 'components/admin_toast.dart';
import 'components/admin_user_detail_modal.dart';
import 'admin_directory_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  int _activeTab = 0; // 0: Registered Accounts, 1: Institutional Pre-Registration Directory
  String _selectedRole = 'ALL';
  String _selectedStatus = 'ALL';
  String _sortColumn = 'CREATED DATE';
  bool _sortAscending = false;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  final _scrollController = ScrollController();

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

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _loadUsers);
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedRole = 'ALL';
      _selectedStatus = 'ALL';
    });
    _loadUsers();
  }

  bool get _isUsersFiltered =>
      _searchController.text.trim().isNotEmpty ||
      _selectedRole != 'ALL' ||
      _selectedStatus != 'ALL';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ─── ADD USER MODAL CARD ───────────────────────────────────────────────────

  void _showAddUserDialog() {
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(); // holds national part only (digits after +60)
    final idNumberCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? phoneError;

    String role = 'STUDENT';
    int yearOfStudy = 1;
    int intakeYear = DateTime.now().year;
    String campus = AcademicDirectory.campuses.first;

    // Academic structure initialization
    List<Map<String, dynamic>> availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
    String selectedFaculty = availableFaculties.isNotEmpty
        ? availableFaculties.first['name'] as String
        : AcademicDirectory.faculties.first['name'] as String;

    List<String> availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
    String selectedProgram = availablePrograms.isNotEmpty ? availablePrograms.first : '';

    List<String> availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
    String selectedDept = availableDepts.isNotEmpty ? availableDepts.first : '';

    AdminModalCard.show(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void updateCampus(String newCampus) {
            campus = newCampus;
            availableFaculties = AcademicDirectory.getFacultiesForCampus(campus);
            final hasFaculty = availableFaculties.any((f) => f['name'] == selectedFaculty);
            if (!hasFaculty && availableFaculties.isNotEmpty) {
              selectedFaculty = availableFaculties.first['name'] as String;
            }
            availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
            if (!availablePrograms.contains(selectedProgram) && availablePrograms.isNotEmpty) {
              selectedProgram = availablePrograms.first;
            }
            availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
            if (!availableDepts.contains(selectedDept) && availableDepts.isNotEmpty) {
              selectedDept = availableDepts.first;
            }
          }

          void updateFaculty(String newFaculty) {
            selectedFaculty = newFaculty;
            availablePrograms = AcademicDirectory.getProgrammesForCampusAndFaculty(campus, selectedFaculty);
            if (!availablePrograms.contains(selectedProgram) && availablePrograms.isNotEmpty) {
              selectedProgram = availablePrograms.first;
            }
            availableDepts = AcademicDirectory.getDepartmentsForFaculty(selectedFaculty);
            if (!availableDepts.contains(selectedDept) && availableDepts.isNotEmpty) {
              selectedDept = availableDepts.first;
            }
          }

          return AdminModalCard(
            title: 'Add New User Account',
            subtitle: 'Send an invitation email so the user can set their own password and activate their account.',
            icon: Icons.person_add_rounded,
            iconColor: const Color(0xFF2563EB),
            iconBgColor: const Color(0xFFEFF6FF),
            content: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Informational Notice on Institutional Alignment
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.verified_user_rounded, color: Color(0xFF16A34A), size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            role == 'ADMIN'
                                ? 'Administrator accounts are strictly provisioned by authorized admins and do not require directory pre-registration.'
                                : 'An invitation email will be sent to the $role\'s university email. They will set their own password via the link.',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Role Selection
                  AppDropdownFormField<String>(
                    key: ValueKey('role_$role'),
                    labelText: 'Account System Role *',
                    initialValue: role,
                    items: const [
                      AppDropdownItem(value: 'STUDENT', label: 'Student'),
                      AppDropdownItem(value: 'LECTURER', label: 'Lecturer (Academic Staff / Consultant)'),
                      AppDropdownItem(value: 'ADMIN', label: 'Administrator (Institutional Operations)'),
                    ],
                    onSelectionChanged: (val) {
                      setDialogState(() {
                        role = val;
                        if (role == 'STUDENT') {
                          emailCtrl.text = '';
                        } else if (role == 'LECTURER') {
                          emailCtrl.text = '';
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 18),

                  // ─── STUDENT FIELDS ───────────────────────────────────────────
                  if (role == 'STUDENT') ...[
                    ResponsiveFormFieldRow(
                      first: TextFormField(
                        controller: fullNameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Student Full Name *',
                          hintText: 'e.g. Tan Wei Ren',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                      ),
                      second: AppDropdownFormField<int>(
                        key: ValueKey('stu_intake_$intakeYear'),
                        labelText: 'Admission / Intake Year *',
                        initialValue: intakeYear,
                        items: [2026, 2025, 2024, 2023, 2022].map((y) {
                          return AppDropdownItem(value: y, label: '$y Intake');
                        }).toList(),
                        onSelectionChanged: (val) => setDialogState(() => intakeYear = val),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: TextFormField(
                        controller: emailCtrl,
                        decoration: InputDecoration(
                          labelText: 'Student University Email *',
                          hintText: 'e.g. tanwr-wm23@student.tarc.edu.my',
                          helperText: 'Must end with @student.tarc.edu.my',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) {
                          final email = v?.trim().toLowerCase() ?? '';
                          if (email.isEmpty) return 'Email is required';
                          if (!email.endsWith('@student.tarc.edu.my')) {
                            return "Student email must end with '@student.tarc.edu.my'";
                          }
                          return null;
                        },
                      ),
                      second: StatefulBuilder(
                        builder: (ctx2, setPhoneState) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Contact Phone Number', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                            const SizedBox(height: 6),
                            MyPhoneInputField(
                              controller: phoneCtrl,
                              errorText: phoneError,
                              onChanged: (_) { if (phoneError != null) setPhoneState(() => phoneError = null); },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: AppDropdownFormField<String>(
                        key: ValueKey('stu_campus_$campus'),
                        labelText: 'Campus *',
                        initialValue: campus,
                        items: AcademicDirectory.campuses.map((c) => AppDropdownItem(value: c, label: c)).toList(),
                        onSelectionChanged: (val) => setDialogState(() => updateCampus(val)),
                      ),
                      second: AppDropdownFormField<String>(
                        key: ValueKey('stu_fac_${campus}_$selectedFaculty'),
                        labelText: 'Faculty *',
                        initialValue: selectedFaculty,
                        items: availableFaculties.map((f) {
                          final name = f['name'] as String;
                          return AppDropdownItem(value: name, label: name);
                        }).toList(),
                        onSelectionChanged: (val) => setDialogState(() => updateFaculty(val)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: AppDropdownFormField<String>(
                        key: ValueKey('stu_prog_${campus}_${selectedFaculty}_$selectedProgram'),
                        labelText: 'Programme *',
                        initialValue: selectedProgram,
                        items: availablePrograms.map((p) {
                          return AppDropdownItem(value: p, label: AcademicDirectory.formatProgrammeDisplay(p));
                        }).toList(),
                        onSelectionChanged: (val) => setDialogState(() => selectedProgram = val),
                      ),
                      second: AppDropdownFormField<int>(
                        key: ValueKey('stu_yos_$yearOfStudy'),
                        labelText: 'Year of Study *',
                        initialValue: yearOfStudy,
                        items: const [
                          AppDropdownItem(value: 1, label: 'Year 1'),
                          AppDropdownItem(value: 2, label: 'Year 2'),
                          AppDropdownItem(value: 3, label: 'Year 3'),
                        ],
                        onSelectionChanged: (val) => setDialogState(() => yearOfStudy = val),
                      ),
                    ),
                  ],

                  // ─── LECTURER FIELDS ──────────────────────────────────────────
                  if (role == 'LECTURER') ...[
                    TextFormField(
                      controller: fullNameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Lecturer Full Name *',
                        hintText: 'e.g. Sarah Tan Mei Ling',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: TextFormField(
                        controller: emailCtrl,
                        decoration: InputDecoration(
                          labelText: 'Lecturer Email *',
                          hintText: 'e.g. sarahtan@tarc.edu.my or lecturer@gmail.com',
                          helperText: 'Accepts @tarc.edu.my or @gmail.com',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) {
                          final email = v?.trim().toLowerCase() ?? '';
                          if (email.isEmpty) return 'Email is required';
                          if (!email.endsWith('@tarc.edu.my') && !email.endsWith('@gmail.com')) {
                            return "Must end with '@tarc.edu.my' or '@gmail.com'";
                          }
                          return null;
                        },
                      ),
                      second: TextFormField(
                        controller: idNumberCtrl,
                        decoration: InputDecoration(
                          labelText: 'Staff ID Number *',
                          hintText: 'e.g. STF0891',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Staff ID is required' : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: AppDropdownFormField<String>(
                        key: ValueKey('lec_campus_$campus'),
                        labelText: 'Campus *',
                        initialValue: campus,
                        items: AcademicDirectory.campuses.map((c) => AppDropdownItem(value: c, label: c)).toList(),
                        onSelectionChanged: (val) => setDialogState(() => updateCampus(val)),
                      ),
                      second: AppDropdownFormField<String>(
                        key: ValueKey('lec_fac_${campus}_$selectedFaculty'),
                        labelText: 'Faculty *',
                        initialValue: selectedFaculty,
                        items: availableFaculties.map((f) {
                          final name = f['name'] as String;
                          return AppDropdownItem(value: name, label: name);
                        }).toList(),
                        onSelectionChanged: (val) => setDialogState(() => updateFaculty(val)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ResponsiveFormFieldRow(
                      first: AppDropdownFormField<String>(
                        key: ValueKey('lec_dept_${selectedFaculty}_$selectedDept'),
                        labelText: 'Department *',
                        initialValue: selectedDept,
                        items: availableDepts.map((d) {
                          return AppDropdownItem(value: d, label: d);
                        }).toList(),
                        onSelectionChanged: (val) => setDialogState(() => selectedDept = val),
                      ),
                      second: StatefulBuilder(
                        builder: (ctx2, setPhoneState) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Contact Phone Number', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                            const SizedBox(height: 6),
                            MyPhoneInputField(
                              controller: phoneCtrl,
                              errorText: phoneError,
                              onChanged: (_) { if (phoneError != null) setPhoneState(() => phoneError = null); },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // ─── ADMIN FIELDS ─────────────────────────────────────────────
                  if (role == 'ADMIN') ...[
                    ResponsiveFormFieldRow(
                      first: TextFormField(
                        controller: fullNameCtrl,
                        decoration: InputDecoration(
                          labelText: 'Administrator Full Name *',
                          hintText: 'e.g. Admin Officer',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Full name is required' : null,
                      ),
                      second: TextFormField(
                        controller: emailCtrl,
                        decoration: InputDecoration(
                          labelText: 'Administrator Email *',
                          hintText: 'e.g. admin@tarc.edu.my',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        validator: (v) => v == null || !v.contains('@') ? 'Valid email is required' : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    StatefulBuilder(
                      builder: (ctx2, setPhoneState) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Contact Phone Number', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                          const SizedBox(height: 6),
                          MyPhoneInputField(
                            controller: phoneCtrl,
                            errorText: phoneError,
                            onChanged: (_) { if (phoneError != null) setPhoneState(() => phoneError = null); },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.email_outlined, color: Color(0xFFB45309), size: 16),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'An invitation email will be sent with a link to set their password. '
                              'The Firebase identity is provisioned automatically — no manual UID entry needed.',
                              style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(dialogCtx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF475569),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;

                  // Validate phone if provided (national digits only from MyPhoneInputField)
                  final nationalPart = phoneCtrl.text.trim();
                  String? normalizedPhone;
                  if (nationalPart.isNotEmpty) {
                    normalizedPhone = normalizeMalaysianPhone(nationalPart);
                    if (!isValidMalaysianPhone(normalizedPhone)) {
                      setDialogState(() => phoneError = 'Enter valid MY number (e.g. 128889999)');
                      return;
                    }
                  }

                  final profileProv = Provider.of<ProfileProvider>(context, listen: false);

                  final navigator = Navigator.of(dialogCtx);

                  final payload = {
                    'full_name': fullNameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    'phone_number': normalizedPhone,
                    'role': role,
                    'campus': campus,
                    if (role == 'STUDENT') ...{
                      'registration_year': intakeYear,
                      'intake_year': intakeYear,
                      'faculty': AcademicDirectory.getFacultyCode(selectedFaculty),
                      'program': AcademicDirectory.getProgrammeCode(selectedProgram),
                      'year_of_study': yearOfStudy,
                      'faculty_or_department': AcademicDirectory.getFacultyCode(selectedFaculty),
                    },
                    if (role == 'LECTURER') ...{
                      'id_number': idNumberCtrl.text.trim().isNotEmpty ? idNumberCtrl.text.trim() : null,
                      'faculty': selectedFaculty,
                      'department': selectedDept,
                      'faculty_or_department': selectedDept,
                    },
                    if (role == 'ADMIN') ...{
                      'department': 'Administration Office',
                    },
                  };

                  final success = await profileProv.adminCreateUser(payload);
                navigator.pop();
                if (!mounted) return;
                if (success) {
                  AdminToast.showSuccess(context, 'Invitation sent! The user will receive an email to set their password.');
                } else {
                  AdminToast.showError(context, profileProv.errorMessage ?? 'Failed to create user');
                }
                _loadUsers();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Send Invitation'),
            ),
          ],
        );
        },
      ),
    );
  }

  void _showEditUserDialog(Map<String, dynamic> user) {
    AdminEditAccountModal.show(
      context,
      user: user,
      onUserUpdated: _loadUsers,
    );
  }

  void _showToggleStatusDialog(Map<String, dynamic> user) {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;
    final currentStatus = user['status'] ?? 'ACTIVE';
    final isCurrentlyActive = currentStatus == 'ACTIVE';

    // Safety rule: prevent admin from disabling their own active account
    final authProv = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProv.currentUser?.id;
    final currentUserEmail = authProv.currentUser?.email.toLowerCase();
    final targetEmail = user['email']?.toString().toLowerCase();

    final isSelf = (currentUserId != null && userId == currentUserId) ||
        (currentUserEmail != null && targetEmail == currentUserEmail);

    if (isSelf && isCurrentlyActive) {
      AdminToast.showWarning(
        context,
        'You cannot deactivate your own active administrator account.',
        title: 'Action Prohibited',
      );
      return;
    }

    if (isCurrentlyActive) {
      AdminConfirmDialog.showDeactivate(
        context,
        userName: user['full_name'] ?? 'User',
        onConfirm: () => _executeToggleStatus(userId, 'INACTIVE', 'deactivated'),
      );
    } else {
      AdminConfirmDialog.showActivate(
        context,
        userName: user['full_name'] ?? 'User',
        onConfirm: () => _executeToggleStatus(userId, 'ACTIVE', 'activated'),
      );
    }
  }

  Future<void> _executeToggleStatus(int userId, String targetStatus, String actionDesc) async {
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);
    final success = await profileProv.updateUserStatus(userId, targetStatus);
    if (!mounted) return;
    if (success) {
      final isActivating = targetStatus == 'ACTIVE';
      AdminToast.showSuccess(
        context,
        isActivating
            ? 'Account access has been restored. The user can now log in.'
            : 'Account has been deactivated. The user will be unable to log in.',
        title: isActivating ? 'Account Activated' : 'Account Deactivated',
      );
    } else {
      AdminToast.showError(context, profileProv.errorMessage ?? 'Status update failed.');
    }
    // Note: Do not call _loadUsers() here, as profileProv.updateUserStatus already
    // updates the user status in-place in _adminUsers without resetting scroll position.
  }

  void _showViewDetailsDialog(Map<String, dynamic> user) {
    AdminUserDetailModal.show(
      context,
      user: user,
      onEditPressed: () => _showEditUserDialog(user),
    );
  }

  void _showApproveDialog(Map<String, dynamic> user) {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;

    showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Approve Lecturer Account',
        message: 'Approve "${user['full_name']}" (${user['email']}) as an active university lecturer? They will be granted full access immediately.',
        confirmLabel: 'Approve',
        confirmColor: const Color(0xFF059669),
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF059669),
        iconBgColor: const Color(0xFFECFDF5),
        onConfirm: () async {
          Navigator.pop(ctx, true);
          final profileProv = Provider.of<ProfileProvider>(context, listen: false);
          final success = await profileProv.updateUserStatus(userId, 'ACTIVE');
          if (!mounted) return;
          if (success) {
            AdminToast.showSuccess(context, 'Lecturer "${user['full_name']}" approved successfully!');
          } else {
            AdminToast.showError(context, profileProv.errorMessage ?? 'Approval failed.');
          }
        },
      ),
    );
  }

  void _showRejectDialog(Map<String, dynamic> user) {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;

    showDialog<bool>(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) => AdminConfirmDialog(
        title: 'Reject Application',
        message: 'Reject lecturer application for "${user['full_name']}" (${user['email']})? They will be unable to access the system.',
        confirmLabel: 'Reject',
        confirmColor: const Color(0xFFDC2626),
        icon: Icons.cancel_outlined,
        iconColor: const Color(0xFFDC2626),
        iconBgColor: const Color(0xFFFEF2F2),
        onConfirm: () async {
          Navigator.pop(ctx, true);
          final profileProv = Provider.of<ProfileProvider>(context, listen: false);
          final success = await profileProv.updateUserStatus(userId, 'REJECTED');
          if (!mounted) return;
          if (success) {
            AdminToast.showWarning(context, 'Application rejected for "${user['full_name']}".');
          } else {
            AdminToast.showError(context, profileProv.errorMessage ?? 'Rejection failed.');
          }
        },
      ),
    );
  }

  Future<void> _resendInvitation(Map<String, dynamic> user) async {
    final userId = user['id'] is int ? user['id'] : int.tryParse(user['id'].toString()) ?? 0;
    final profileProv = Provider.of<ProfileProvider>(context, listen: false);
    final success = await profileProv.resendInvitation(userId);
    if (!mounted) return;
    if (success) {
      AdminToast.showSuccess(
        context,
        'Invitation resent to ${user['email']}. The user will receive a new password-setup link.',
        title: 'Invitation Resent',
      );
    } else {
      AdminToast.showError(context, profileProv.errorMessage ?? 'Failed to resend invitation.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final users = profileProvider.adminUsers;
    final pendingCount = users.where((u) => u['status'] == 'PENDING_APPROVAL').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Navigation Switcher (Registered Accounts vs Institutional Directory)
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    _buildTabButton(
                      index: 0,
                      label: 'Registered Accounts',
                      icon: Icons.people_alt_rounded,
                      badgeCount: pendingCount > 0 ? pendingCount : null,
                    ),
                    const SizedBox(width: 4),
                    _buildTabButton(
                      index: 1,
                      label: 'Institutional Directory',
                      icon: Icons.account_balance_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // Tab Content
        Expanded(
          child: _activeTab == 1
              ? const AdminDirectoryScreen()
              : SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Context Explanation Card
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, color: Color(0xFF2563EB), size: 22),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Activated User Accounts',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E40AF)),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Users listed below have activated their accounts via university sign-up or administrative provisioning. Every student and lecturer is verified against the Institutional Directory.',
                                    style: TextStyle(fontSize: 12, color: Color(0xFF1E3A8A)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (pendingCount > 0 && _selectedStatus != 'PENDING_APPROVAL')
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.pending_actions_rounded, color: Color(0xFFB45309), size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '$pendingCount lecturer registration application(s) awaiting review and administrator approval.',
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF92400E), fontSize: 13),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() => _selectedStatus = 'PENDING_APPROVAL');
                                  _loadUsers();
                                },
                                icon: const Icon(Icons.filter_alt, size: 16, color: Color(0xFFB45309)),
                                label: const Text('Filter Pending', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFB45309))),
                              ),
                            ],
                          ),
                        ),

                      // 4 KPI Summary Cards (Part 1: Total Users, Students, Lecturers, Disabled Access)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final double cardWidth = (constraints.maxWidth - (3 * 14)) / 4;
                          final totalUsers = users.length;
                          final studentUsers = users.where((u) => u['role_name'] == 'STUDENT').length;
                          final lecturerUsers = users.where((u) => u['role_name'] == 'LECTURER').length;
                          final disabledUsers = users.where((u) => u['status'] == 'INACTIVE').length;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 20),
                            child: Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              children: [
                                SizedBox(
                                  width: cardWidth > 200 ? cardWidth : (constraints.maxWidth - 14) / 2 > 160 ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth,
                                  child: _buildSummaryKpiCard('Total Users', '$totalUsers', Icons.people_alt_rounded, const Color(0xFF2563EB)),
                                ),
                                SizedBox(
                                  width: cardWidth > 200 ? cardWidth : (constraints.maxWidth - 14) / 2 > 160 ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth,
                                  child: _buildSummaryKpiCard('Students', '$studentUsers', Icons.school_rounded, const Color(0xFF10B981)),
                                ),
                                SizedBox(
                                  width: cardWidth > 200 ? cardWidth : (constraints.maxWidth - 14) / 2 > 160 ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth,
                                  child: _buildSummaryKpiCard('Lecturers', '$lecturerUsers', Icons.psychology_rounded, const Color(0xFF8B5CF6)),
                                ),
                                SizedBox(
                                  width: cardWidth > 200 ? cardWidth : (constraints.maxWidth - 14) / 2 > 160 ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth,
                                  child: _buildSummaryKpiCard('Disabled Access', '$disabledUsers', Icons.block_rounded, const Color(0xFFEF4444)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      AdminCompactTable<Map<String, dynamic>>(
                        title: 'Registered User Accounts',
                        subtitle: 'Overview of activated student, lecturer, and administrator system credentials',
                        icon: Icons.people_alt_rounded,
                        isLoading: profileProvider.isLoading,
                        errorMessage: profileProvider.errorMessage,
                        onRefresh: _loadUsers,
                        searchController: _searchController,
                        searchHint: 'Search by name, user ID, or email...',
                        onSearchChanged: _onSearchChanged,
                        emptyTitle: _isUsersFiltered ? 'No records found' : 'No users registered yet',
                        emptySubtitle: _isUsersFiltered
                            ? 'No users match your search or filters.'
                            : 'Get started by adding student and lecturer accounts or pre-registering them in the Institutional Directory.',
                        emptyAction: _isUsersFiltered
                            ? OutlinedButton.icon(
                                onPressed: _clearFilters,
                                icon: const Icon(Icons.clear_all_rounded, size: 16),
                                label: const Text('Clear Filters'),
                              )
                            : ElevatedButton.icon(
                                onPressed: _showAddUserDialog,
                                icon: const Icon(Icons.person_add_rounded, size: 16),
                                label: const Text('Add User'),
                              ),
                        headerActions: [
                          ElevatedButton.icon(
                            onPressed: _showAddUserDialog,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.person_add_rounded, size: 17),
                            label: const Text('Add User', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ],
                        filterDropdowns: [
                          AdminTableDropdownFilter(
                            label: 'Role',
                            icon: Icons.people_outline_rounded,
                            value: _selectedRole,
                            items: const [
                              DropdownMenuItem(value: 'ALL', child: Text('Role: All')),
                              DropdownMenuItem(value: 'STUDENT', child: Text('Role: Student')),
                              DropdownMenuItem(value: 'LECTURER', child: Text('Role: Lecturer')),
                              DropdownMenuItem(value: 'ADMIN', child: Text('Role: Admin')),
                            ],
                            onChanged: (val) {
                              setState(() => _selectedRole = val ?? 'ALL');
                              _loadUsers();
                            },
                          ),
                          const SizedBox(width: 8),
                          AdminTableDropdownFilter(
                            label: 'Status',
                            icon: Icons.fiber_manual_record_rounded,
                            value: _selectedStatus,
                            items: const [
                              DropdownMenuItem(value: 'ALL', child: Text('Status: All')),
                              DropdownMenuItem(value: 'ACTIVE', child: Text('Status: Active')),
                              DropdownMenuItem(value: 'INVITED', child: Text('Status: Invited')),
                              DropdownMenuItem(value: 'PENDING_APPROVAL', child: Text('Status: Pending Approval')),
                              DropdownMenuItem(value: 'INACTIVE', child: Text('Status: Inactive')),
                              DropdownMenuItem(value: 'REJECTED', child: Text('Status: Rejected')),
                            ],
                            onChanged: (val) {
                              setState(() => _selectedStatus = val ?? 'ALL');
                              _loadUsers();
                            },
                          ),
                        ],
                        columns: const [
                          AdminTableColumn(title: 'Student ID /\nStaff ID', fixedWidth: 130, showSort: true),
                          AdminTableColumn(title: 'IDENTITY', flex: 2, showSort: true),
                          AdminTableColumn(title: 'ROLE', flex: 1, showSort: true),
                          AdminTableColumn(title: 'STATUS', flex: 1, showSort: true),
                          AdminTableColumn(title: 'CREATED DATE', flex: 1, showSort: true),
                          AdminTableColumn(title: 'ACTIONS', fixedWidth: 120, alignment: Alignment.centerLeft, showSort: false),
                        ],
                        sortColumnTitle: _sortColumn,
                        sortAscending: _sortAscending,
                        onSort: (col, asc) {
                          setState(() {
                            _sortColumn = col;
                            _sortAscending = asc;
                          });
                        },
                        items: () {
                          final sorted = List<Map<String, dynamic>>.from(users);
                          sorted.sort((a, b) {
                            int cmp = 0;
                            final colKey = _sortColumn.toUpperCase();
                            if (colKey.contains('ID')) {
                              final idA = (a['student_id'] ?? a['staff_id'] ?? a['student_id_number'] ?? a['id'] ?? '').toString();
                              final idB = (b['student_id'] ?? b['staff_id'] ?? b['student_id_number'] ?? b['id'] ?? '').toString();
                              cmp = idA.compareTo(idB);
                            } else {
                              switch (colKey) {
                                case 'IDENTITY':
                                case 'NAME':
                                  cmp = (a['full_name'] ?? '').toString().toLowerCase().compareTo((b['full_name'] ?? '').toString().toLowerCase());
                                  break;
                                case 'EMAIL':
                                  cmp = (a['email'] ?? '').toString().toLowerCase().compareTo((b['email'] ?? '').toString().toLowerCase());
                                  break;
                                case 'ROLE':
                                  cmp = (a['role_name'] ?? '').toString().toLowerCase().compareTo((b['role_name'] ?? '').toString().toLowerCase());
                                  break;
                                case 'STATUS':
                                  cmp = (a['status'] ?? '').toString().toLowerCase().compareTo((b['status'] ?? '').toString().toLowerCase());
                                  break;
                                case 'CREATED DATE':
                                default:
                                  final dtA = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
                                  final dtB = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
                                  cmp = dtA.compareTo(dtB);
                                  break;
                              }
                            }
                            return _sortAscending ? cmp : -cmp;
                          });
                          return sorted;
                        }(),
                        rowBuilder: (user, index) {
                          final role = user['role_name'] ?? 'STUDENT';
                          final status = user['status'] ?? 'ACTIVE';
                          final isCurrentlyActive = status == 'ACTIVE';
                          final isPendingApproval = status == 'PENDING_APPROVAL';
                          final isInvited = status == 'INVITED' || status == 'PENDING_VERIFICATION';

                          final cleanName = NameFormatter.stripAcademicTitle(user['full_name']?.toString());
                          final studentId = (user['student_id'] ?? user['student_id_number'] ?? user['institutional_id'])?.toString();
                          final staffId = (user['staff_id'] ?? user['staff_id_number'])?.toString();
                          final instId = (studentId != null && studentId.trim().isNotEmpty)
                              ? studentId.trim()
                              : ((staffId != null && staffId.trim().isNotEmpty) ? staffId.trim() : null);
                          return [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Text(
                                instId ?? '#${user['id']}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: const Color(0xFFEFF6FF),
                                  child: Text(
                                    (cleanName.isNotEmpty ? cleanName[0] : 'U').toUpperCase(),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        cleanName.isNotEmpty ? cleanName : '—',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                          color: Color(0xFF0F172A),
                                          height: 1.2,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                      const SizedBox(height: 3),
                                      Tooltip(
                                        message: '${user['email'] ?? '—'} (Click to copy)',
                                        child: InkWell(
                                          onTap: () {
                                            final email = user['email']?.toString() ?? '';
                                            if (email.isNotEmpty) {
                                              Clipboard.setData(ClipboardData(text: email));
                                              AdminToast.showSuccess(context, 'Email copied to clipboard');
                                            }
                                          },
                                          borderRadius: BorderRadius.circular(4),
                                          child: Text(
                                            user['email'] ?? '—',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Color(0xFF64748B),
                                              height: 1.2,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            AdminStatusBadge(status: role),
                            AdminStatusBadge(status: status),
                            Text(
                              user['created_at']?.toString().substring(0, 10) ?? '—',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            AdminTableActions(
                              onView: () => _showViewDetailsDialog(user),
                              onEdit: () => _showEditUserDialog(user),
                              onToggleActive: () => _showToggleStatusDialog(user),
                              isCurrentlyActive: isCurrentlyActive,
                              status: status,
                              activateTooltip: 'Activate Account',
                              deactivateTooltip: 'Deactivate Account',
                              onApproveLecturer: isPendingApproval ? () => _showApproveDialog(user) : null,
                              onRejectLecturer: isPendingApproval ? () => _showRejectDialog(user) : null,
                              onResendInvite: isInvited ? () => _resendInvitation(user) : null,
                            ),
                          ];
                        },
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required IconData icon,
    int? badgeCount,
  }) {
    final isSelected = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
              ),
            ),
            if (badgeCount != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryKpiCard(String title, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  count,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A), letterSpacing: -0.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
