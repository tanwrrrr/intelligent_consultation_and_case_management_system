import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/name_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/my_phone_input_field.dart';
import '../../utils/phone_utils.dart';

class LecturerProfileScreen extends StatefulWidget {
  const LecturerProfileScreen({super.key});

  @override
  State<LecturerProfileScreen> createState() => _LecturerProfileScreenState();
}

class _LecturerProfileScreenState extends State<LecturerProfileScreen> with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _departmentController = TextEditingController();
  final _officeController = TextEditingController();
  bool _isInitialized = false;
  String? _phoneError;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

    // Proactively refresh Firebase token before API calls to avoid 401
    await authProvider.refreshToken(forceRefresh: true);

    await profileProvider.fetchCategories();
    await profileProvider.fetchLecturerProfile();

    final profile = profileProvider.lecturerProfile;
    if (profile != null && mounted) {
      setState(() {
        _nameController.text = profile.fullName;
        _phoneController.text = extractNationalPart(profile.phoneNumber ?? '');
        _departmentController.text = profile.department;
        _officeController.text = profile.officeLocation;
        _isInitialized = true;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _departmentController.dispose();
    _officeController.dispose();
    super.dispose();
  }

  // ─── Expertise helpers ──────────────────────────────────────────────────────
  Map<String, List<dynamic>> _groupExpertiseByCategory(List<dynamic> expertise) {
    final map = <String, List<dynamic>>{};
    for (final exp in expertise) {
      final key = exp.categoryName ?? 'General';
      map.putIfAbsent(key, () => []).add(exp);
    }
    return map;
  }

  Color _proficiencyColor(String level) {
    switch (level) {
      case 'EXPERT': return const Color(0xFF7C3AED);
      case 'ADVANCED': return const Color(0xFF0F766E);
      case 'INTERMEDIATE': return const Color(0xFF1D4ED8);
      default: return const Color(0xFF6B7280);
    }
  }

  String _proficiencyLabel(String level) {
    switch (level) {
      case 'EXPERT': return 'Expert';
      case 'ADVANCED': return 'Advanced';
      case 'INTERMEDIATE': return 'Intermediate';
      default: return 'Beginner';
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

    final rawPhone = _phoneController.text.trim();
    String? normalizedPhone;
    if (rawPhone.isNotEmpty) {
      normalizedPhone = normalizeMalaysianPhone(rawPhone);
      if (!isValidMalaysianPhone(normalizedPhone)) {
        setState(() => _phoneError = 'Enter a valid Malaysian mobile number (e.g. 128889999)');
        return;
      }
    }

    final success = await profileProvider.updateLecturerProfile({
      'full_name': _nameController.text.trim(),
      'phone_number': normalizedPhone ?? '',
      'department': _departmentController.text.trim(),
      'office_location': _officeController.text.trim(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? 'Lecturer profile updated successfully' : 'Failed to update profile'),
          backgroundColor: success ? AppColors.success : AppColors.error,
        ),
      );
    }
  }

  void _showAddExpertiseDialog() {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    final categories = profileProvider.categories;
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Loading categories... Please try again in a moment.')),
      );
      return;
    }

    String? selectedFaculty;
    int? selectedCategoryId;
    int? selectedTopicId;
    final customNameController = TextEditingController();
    String proficiency = 'EXPERT';
    bool isSaving = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final filteredCategories = selectedFaculty == null || selectedFaculty == 'ALL'
                ? categories
                : categories.where((c) => c.facultyCode == selectedFaculty || c.facultyCode == 'GENERAL').toList();

            final currentCat = selectedCategoryId != null
                ? categories.firstWhere((c) => c.id == selectedCategoryId, orElse: () => categories.first)
                : null;
            final availableTopics = currentCat?.topics ?? [];

            return AlertDialog(
              alignment: const Alignment(0, -0.3),
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: const [
                  Icon(Icons.workspace_premium, color: AppColors.roleLecturer, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Add Expertise / Specialization',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (dialogError != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFCA5A5)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, size: 16, color: Color(0xFFDC2626)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(dialogError!, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // 1. Academic Faculty Area
                        const Text('1. Academic Faculty Area:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String?>(
                          value: selectedFaculty,
                          isExpanded: true,
                          menuMaxHeight: 220,
                          alignment: AlignmentDirectional.centerStart,
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          hint: const Text('Select Faculty Area...', style: TextStyle(color: Colors.black45, fontSize: 13)),
                          decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                          items: const [
                            DropdownMenuItem(value: 'ALL', child: Text('All Faculties / Interdisciplinary', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FOCS', child: Text('FOCS — Computing & IT', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FAFB', child: Text('FAFB — Accountancy & Business', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FOET', child: Text('FOET — Engineering & Technology', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FOAS', child: Text('FOAS — Applied Sciences', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FOBE', child: Text('FOBE — Built Environment', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FCCI', child: Text('FCCI — Communication & Creative', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'FSSH', child: Text('FSSH — Social Science & Humanities', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'CPUS', child: Text('CPUS — Pre-University Studies', maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: isSaving ? null : (val) {
                            setDialogState(() {
                              selectedFaculty = val;
                              selectedCategoryId = null;
                              selectedTopicId = null;
                            });
                          },
                        ),
                        const SizedBox(height: 12),

                        // 2. Consultation Category
                        const Text('2. Consultation Category:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int?>(
                          value: selectedCategoryId,
                          isExpanded: true,
                          menuMaxHeight: 220,
                          alignment: AlignmentDirectional.centerStart,
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          hint: const Text('Select Consultation Category...', style: TextStyle(color: Colors.black45, fontSize: 13)),
                          decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                          items: filteredCategories.map((c) {
                            return DropdownMenuItem<int?>(
                              value: c.id,
                              child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: isSaving ? null : (val) {
                            setDialogState(() {
                              selectedCategoryId = val;
                              selectedTopicId = null;
                            });
                          },
                        ),
                        const SizedBox(height: 12),

                        // 3. Specialization / Topic from 107 standardized academic topics
                        const Text('3. Standardized Topic / Specialization:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        if (availableTopics.isNotEmpty) ...[
                          DropdownButtonFormField<int?>(
                            value: selectedTopicId,
                            isExpanded: true,
                            itemHeight: null,
                            menuMaxHeight: 300,
                            alignment: AlignmentDirectional.centerStart,
                            dropdownColor: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                            hint: const Text('Select a standardized topic...', maxLines: 1, overflow: TextOverflow.ellipsis),
                            items: availableTopics.map((t) {
                              final cleanName = t.topicName.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
                              return DropdownMenuItem<int?>(
                                value: t.id,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Text(
                                    cleanName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: true,
                                    style: const TextStyle(fontSize: 13, height: 1.25),
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: isSaving ? null : (val) => setDialogState(() => selectedTopicId = val),
                          ),
                        ] else ...[
                          TextField(
                            controller: customNameController,
                            enabled: !isSaving,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'Enter specific skill or research specialization...',
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // 4. Proficiency Level (all 4 levels supported)
                        const Text('4. Proficiency Level:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: proficiency,
                          isExpanded: true,
                          menuMaxHeight: 220,
                          alignment: AlignmentDirectional.centerStart,
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                          items: const [
                            DropdownMenuItem(value: 'EXPERT', child: Text('Expert (Primary Focus / Teaching)', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'ADVANCED', child: Text('Advanced (High Competence & Practical)', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'INTERMEDIATE', child: Text('Intermediate (Competent / Secondary)', maxLines: 1, overflow: TextOverflow.ellipsis)),
                            DropdownMenuItem(value: 'BEGINNER', child: Text('Beginner (Foundational Academic)', maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: isSaving ? null : (val) => setDialogState(() => proficiency = val ?? 'EXPERT'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.roleLecturer),
                  onPressed: isSaving ? null : () async {
                    if (selectedCategoryId == null) {
                      setDialogState(() => dialogError = 'Please select a consultation category.');
                      return;
                    }

                    String finalName = '';
                    if (availableTopics.isNotEmpty) {
                      if (selectedTopicId == null) {
                        setDialogState(() => dialogError = 'Please select a standardized topic.');
                        return;
                      }
                      final matchedT = availableTopics.firstWhere((t) => t.id == selectedTopicId);
                      finalName = matchedT.topicName;
                    } else {
                      finalName = customNameController.text.trim();
                    }

                    if (finalName.isEmpty) {
                      setDialogState(() => dialogError = 'Please select or enter an expertise name.');
                      return;
                    }

                    setDialogState(() {
                      isSaving = true;
                      dialogError = null;
                    });

                    final success = await profileProvider.addExpertise(
                      categoryId: selectedCategoryId!,
                      expertiseName: finalName,
                      proficiencyLevel: proficiency,
                      topicId: selectedTopicId,
                    );

                    if (success) {
                      Navigator.pop(dialogCtx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Expertise tag added successfully'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      }
                    } else {
                      setDialogState(() {
                        isSaving = false;
                        dialogError = profileProvider.errorMessage ?? 'Failed to add expertise. Please check connection.';
                      });
                    }
                  },
                  child: isSaving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save Expertise'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final profileProvider = Provider.of<ProfileProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final profile = profileProvider.lecturerProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Lecturer Profile'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout, color: AppColors.error),
            onPressed: () => authProvider.logout(),
          ),
        ],
      ),
      body: profileProvider.isLoading && !_isInitialized
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Card with Rating stats
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.2),
                          child: const Icon(Icons.person, size: 40, color: AppColors.roleLecturer),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                NameFormatter.formatLecturerName(
                                  title: profile?.title ?? 'Dr.',
                                  fullName: profile?.fullName ?? authProvider.currentUser?.fullName ?? 'Lecturer',
                                ),
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                profile?.department ?? 'Department of Computer Science',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.roleLecturer.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Staff ID: ${profile?.staffIdNumber ?? 'STF-1001'}',
                                      style: const TextStyle(color: AppColors.roleLecturer, fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: (profile?.totalReviews ?? 0) > 0
                                        ? [
                                            const Icon(Icons.star, color: Colors.amber, size: 16),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${profile!.averageRating.toStringAsFixed(1)} (${profile.totalReviews} reviews)',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                            ),
                                          ]
                                        : [
                                            const Icon(Icons.star_border, color: Color(0xFF94A3B8), size: 16),
                                            const SizedBox(width: 4),
                                            const Text(
                                              'Not rated (0 reviews)',
                                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                                            ),
                                          ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Section 1: Areas of Specialization / Expertise Tags
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.workspace_premium_outlined,
                              color: AppColors.roleLecturer,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Areas of Specialization & Expertise',
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: _showAddExpertiseDialog,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text(
                                'Add Tag',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'These tags are used by the rule-based recommendation engine to recommend you to students with matching consultation topics.',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                        const SizedBox(height: 16),

                        if (profile?.expertise.isEmpty ?? true) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: const Center(
                              child: Text(
                                'No expertise tags added yet. Click "+ Add Tag" above to add your specializations.',
                                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                              ),
                            ),
                          ),
                        ] else ...[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _groupExpertiseByCategory(profile!.expertise).entries.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.roleLecturer.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        entry.key,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.roleLecturer,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...entry.value.map((exp) => Padding(
                                      padding: const EdgeInsets.only(left: 4, bottom: 4),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              exp.expertiseName,
                                              style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: _proficiencyColor(exp.proficiencyLevel).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              _proficiencyLabel(exp.proficiencyLevel),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: _proficiencyColor(exp.proficiencyLevel),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          IconButton(
                                            icon: const Icon(Icons.close, size: 15, color: Color(0xFF94A3B8)),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                            tooltip: 'Remove',
                                            onPressed: () => profileProvider.deleteExpertise(exp.id),
                                          ),
                                        ],
                                      ),
                                    )),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Section 2: Editable Profile Details
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Profile Details & Office Information',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Full Name *',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF475569))),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  hintText: 'Your official name',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                        ? 'Full name is required'
                                        : null,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text('Phone Number', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                          const SizedBox(height: 6),
                          MyPhoneInputField(
                            controller: _phoneController,
                            errorText: _phoneError,
                            onChanged: (_) {
                              if (_phoneError != null) setState(() => _phoneError = null);
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _departmentController,
                            minLines: 1,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Department',
                              prefixIcon: Icon(Icons.account_balance_outlined),
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _officeController,
                            minLines: 1,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Office Location / Venue',
                              prefixIcon: Icon(Icons.room_outlined),
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: profileProvider.isLoading ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.roleLecturer),
                            icon: const Icon(Icons.save_outlined),
                            label: profileProvider.isLoading
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Save Profile Changes'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
