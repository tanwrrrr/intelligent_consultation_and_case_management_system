import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  UserRole _selectedRole = UserRole.student;

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();

  // Student-specific controllers
  final _studentIdController = TextEditingController();
  final _facultyController = TextEditingController();
  final _programController = TextEditingController();
  int _yearOfStudy = 1;
  final _interestsController = TextEditingController();

  // Lecturer-specific controllers
  final _staffIdController = TextEditingController();
  String _title = 'Dr.';
  final _departmentController = TextEditingController();
  final _officeController = TextEditingController();
  final _biographyController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _studentIdController.dispose();
    _facultyController.dispose();
    _programController.dispose();
    _interestsController.dispose();
    _staffIdController.dispose();
    _departmentController.dispose();
    _officeController.dispose();
    _biographyController.dispose();
    super.dispose();
  }

  Future<void> _submitRegister() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match'), backgroundColor: AppColors.error),
      );
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final success = await authProvider.register(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
      fullName: _fullNameController.text.trim(),
      role: _selectedRole,
      phoneNumber: _phoneController.text.trim(),
      studentOrStaffId: _selectedRole == UserRole.student
          ? _studentIdController.text.trim()
          : _staffIdController.text.trim(),
      facultyOrDepartment: _selectedRole == UserRole.student
          ? _facultyController.text.trim()
          : _departmentController.text.trim(),
      program: _selectedRole == UserRole.student ? _programController.text.trim() : null,
      yearOfStudy: _selectedRole == UserRole.student ? _yearOfStudy : null,
      officeLocation: _selectedRole == UserRole.lecturer ? _officeController.text.trim() : null,
      title: _selectedRole == UserRole.lecturer ? _title : null,
    );

    if (success && mounted) {
      Navigator.pop(context); // Return to login / auth gate
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Registration failed'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isRegistering = authProvider.status == AuthStatus.loading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppColors.cardBorder, width: 1.2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Join the Consultation System',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Select your academic role and fill in your details',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                        ),
                        const SizedBox(height: 24),

                        // Role Selector Toggle (Student vs Lecturer)
                        const Text(
                          'I am registering as:',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.person, size: 18),
                                        SizedBox(width: 8),
                                        Text('Student', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                ),
                                selected: _selectedRole == UserRole.student,
                                selectedColor: AppColors.roleStudent.withValues(alpha: 0.15),
                                labelStyle: TextStyle(
                                  color: _selectedRole == UserRole.student ? AppColors.roleStudent : AppColors.textSecondary,
                                ),
                                side: BorderSide(
                                  color: _selectedRole == UserRole.student ? AppColors.roleStudent : AppColors.cardBorder,
                                  width: 1.5,
                                ),
                                onSelected: (selected) {
                                  if (selected) setState(() => _selectedRole = UserRole.student);
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ChoiceChip(
                                label: const Center(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.psychology, size: 18),
                                        SizedBox(width: 8),
                                        Text('Lecturer', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                ),
                                selected: _selectedRole == UserRole.lecturer,
                                selectedColor: AppColors.roleLecturer.withValues(alpha: 0.15),
                                labelStyle: TextStyle(
                                  color: _selectedRole == UserRole.lecturer ? AppColors.roleLecturer : AppColors.textSecondary,
                                ),
                                side: BorderSide(
                                  color: _selectedRole == UserRole.lecturer ? AppColors.roleLecturer : AppColors.cardBorder,
                                  width: 1.5,
                                ),
                                onSelected: (selected) {
                                  if (selected) setState(() => _selectedRole = UserRole.lecturer);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 16),

                        // Basic Information
                        const Text(
                          'Account Information',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _fullNameController,
                          decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.badge_outlined)),
                          validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: Icon(Icons.email_outlined)),
                          validator: (val) => val == null || !val.contains('@') ? 'Valid email required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined)),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                          validator: (val) => val == null || val.length < 6 ? 'Password must be at least 6 characters' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscurePassword,
                          decoration: const InputDecoration(labelText: 'Confirm Password', prefixIcon: Icon(Icons.lock_reset_outlined)),
                          validator: (val) => val == null || val.isEmpty ? 'Please confirm your password' : null,
                        ),

                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 16),

                        // Role Specific Fields
                        if (_selectedRole == UserRole.student) ...[
                          const Text(
                            'Student Academic Details',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.roleStudent),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _studentIdController,
                            decoration: const InputDecoration(labelText: 'Student ID Number (e.g. STU-2024-001)'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Student ID is required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _facultyController,
                            decoration: const InputDecoration(labelText: 'Faculty (e.g. Faculty of Computing)'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Faculty is required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _programController,
                            decoration: const InputDecoration(labelText: 'Program / Major (e.g. Software Engineering)'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Program is required' : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: _yearOfStudy,
                            decoration: const InputDecoration(labelText: 'Year of Study'),
                            items: const [
                              DropdownMenuItem(value: 1, child: Text('Year 1')),
                              DropdownMenuItem(value: 2, child: Text('Year 2')),
                              DropdownMenuItem(value: 3, child: Text('Year 3')),
                              DropdownMenuItem(value: 4, child: Text('Year 4 / Postgrad')),
                            ],
                            onChanged: (val) => setState(() => _yearOfStudy = val ?? 1),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _interestsController,
                            decoration: const InputDecoration(
                              labelText: 'Academic Interests / Special Focus',
                              hintText: 'e.g. Mobile Apps, Machine Learning, Web Dev',
                            ),
                          ),
                        ] else ...[
                          const Text(
                            'Lecturer Academic Details',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.roleLecturer),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _title,

                                  // 加这个
                                  isExpanded: true,

                                  decoration: const InputDecoration(
                                    labelText: 'Title',
                                  ),

                                  items: const [
                                    DropdownMenuItem(
                                      value: 'Dr.',
                                      child: Text(
                                        'Dr.',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Prof.',
                                      child: Text(
                                        'Prof.',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Assoc. Prof.',
                                      child: Text(
                                        'Assoc. Prof.',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Mr.',
                                      child: Text(
                                        'Mr.',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'Ms.',
                                      child: Text(
                                        'Ms.',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],

                                  onChanged: (val) {
                                    setState(() => _title = val ?? 'Dr.');
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _staffIdController,
                                  decoration: const InputDecoration(labelText: 'Staff ID (e.g. STF-1001)'),
                                  validator: (val) => val == null || val.trim().isEmpty ? 'Staff ID required' : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _departmentController,
                            decoration: const InputDecoration(labelText: 'Department (e.g. Computer Science)'),
                            validator: (val) => val == null || val.trim().isEmpty ? 'Department is required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _officeController,
                            decoration: const InputDecoration(labelText: 'Office Location (e.g. Block B, Room 302)'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _biographyController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Short Biography & Teaching Focus',
                              hintText: 'Brief summary of academic background and focus areas...',
                            ),
                          ),
                        ],

                        const SizedBox(height: 28),

                        // Submit Button
                        ElevatedButton(
                          onPressed: isRegistering ? null : _submitRegister,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedRole == UserRole.student ? AppColors.roleStudent : AppColors.roleLecturer,
                          ),
                          child: isRegistering
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : Text('Register as ${_selectedRole == UserRole.student ? 'Student' : 'Lecturer'}'),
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
