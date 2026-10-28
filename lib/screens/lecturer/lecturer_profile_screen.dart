import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';

class LecturerProfileScreen extends StatefulWidget {
  const LecturerProfileScreen({super.key});

  @override
  State<LecturerProfileScreen> createState() => _LecturerProfileScreenState();
}

class _LecturerProfileScreenState extends State<LecturerProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _departmentController = TextEditingController();
  final _officeController = TextEditingController();
  final _biographyController = TextEditingController();
  String _title = 'Dr.';
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
    await profileProvider.fetchCategories();
    await profileProvider.fetchLecturerProfile();

    final profile = profileProvider.lecturerProfile;
    if (profile != null) {
      _nameController.text = profile.fullName;
      _phoneController.text = profile.phoneNumber ?? '';
      _departmentController.text = profile.department;
      _officeController.text = profile.officeLocation;
      _biographyController.text = profile.biography ?? '';
      _title = profile.title;
      setState(() {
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
    _biographyController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    final profileProvider = Provider.of<ProfileProvider>(context, listen: false);

    final success = await profileProvider.updateLecturerProfile({
      'full_name': _nameController.text.trim(),
      'phone_number': _phoneController.text.trim(),
      'title': _title,
      'department': _departmentController.text.trim(),
      'office_location': _officeController.text.trim(),
      'biography': _biographyController.text.trim(),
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

    int selectedCategoryId = categories.first.id;
    final expertiseNameController = TextEditingController();
    String proficiency = 'EXPERT';

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.workspace_premium, color: AppColors.roleLecturer),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Add Expertise Tag',
                      softWrap: true,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Consultation Category:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: selectedCategoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      items: categories.map((c) {
                        return DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) => setDialogState(() => selectedCategoryId = val ?? selectedCategoryId),
                    ),
                    const SizedBox(height: 14),
                    const Text('Expertise / Skill Name:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: expertiseNameController,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Flutter Mobile Apps, Database Tuning, FYP Defense',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Proficiency Level:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: proficiency,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                      items: const [
                        DropdownMenuItem(value: 'EXPERT', child: Text('Expert (Primary Focus)')),
                        DropdownMenuItem(value: 'INTERMEDIATE', child: Text('Intermediate (Competent)')),
                        DropdownMenuItem(value: 'BEGINNER', child: Text('Beginner / General Knowledge')),
                      ],
                      onChanged: (val) => setDialogState(() => proficiency = val ?? 'EXPERT'),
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
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.roleLecturer),
                  onPressed: () async {
                    final name = expertiseNameController.text.trim();
                    if (name.isEmpty) return;
                    Navigator.pop(dialogCtx);
                    await profileProvider.addExpertise(
                      categoryId: selectedCategoryId,
                      expertiseName: name,
                      proficiencyLevel: proficiency,
                    );
                  },
                  child: const Text('Add Tag'),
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
                          child: const Icon(Icons.psychology, size: 40, color: AppColors.roleLecturer),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${profile?.title ?? 'Dr.'} ${profile?.fullName ?? authProvider.currentUser?.fullName ?? 'Lecturer'}',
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
                                    children: [
                                      const Icon(Icons.star, color: Colors.amber, size: 16),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${profile?.averageRating.toStringAsFixed(1) ?? '5.0'} (${profile?.totalReviews ?? 0} reviews)',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: (profile?.expertise ?? []).map((exp) {
                              return Chip(
                                avatar: CircleAvatar(
                                  backgroundColor: exp.proficiencyLevel == 'EXPERT'
                                      ? AppColors.roleLecturer
                                      : AppColors.primary,
                                  child: Text(
                                    exp.proficiencyLevel[0],
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                label: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 250),
                                  child: Text(
                                    '${exp.expertiseName} (${exp.categoryName})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                deleteIcon: const Icon(Icons.close, size: 16),
                                onDeleted: () => profileProvider.deleteExpertise(exp.id),
                                backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.1),
                                labelStyle: const TextStyle(color: AppColors.roleLecturer, fontSize: 12),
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
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isNarrow = constraints.maxWidth < 420;

                              final titleField = DropdownButtonFormField<String>(
                                initialValue: _title,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: 'Title'),
                                items: const [
                                  DropdownMenuItem(value: 'Dr.', child: Text('Dr.')),
                                  DropdownMenuItem(value: 'Prof.', child: Text('Prof.')),
                                  DropdownMenuItem(
                                    value: 'Assoc. Prof.',
                                    child: Text(
                                      'Assoc. Prof.',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  DropdownMenuItem(value: 'Mr.', child: Text('Mr.')),
                                  DropdownMenuItem(value: 'Ms.', child: Text('Ms.')),
                                ],
                                onChanged: (val) => setState(
                                      () => _title = val ?? 'Dr.',
                                ),
                              );

                              final nameField = TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                                validator: (val) =>
                                val == null || val.trim().isEmpty
                                    ? 'Full name is required'
                                    : null,
                              );

                              if (isNarrow) {
                                return Column(
                                  children: [
                                    titleField,
                                    const SizedBox(height: 14),
                                    nameField,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: titleField,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 4,
                                    child: nameField,
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _phoneController,
                            decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined)),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _departmentController,
                            decoration: const InputDecoration(labelText: 'Department', prefixIcon: Icon(Icons.account_balance_outlined)),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _officeController,
                            decoration: const InputDecoration(labelText: 'Office Location / Venue', prefixIcon: Icon(Icons.room_outlined)),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _biographyController,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Biography & Research Background',
                              hintText: 'Describe your academic background, office consultation rules, and FYP topics...',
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
