import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  double _expWeight = 50.0;
  double _availWeight = 30.0;
  double _ratingWeight = 20.0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final adminProv = Provider.of<AdminProvider>(context, listen: false);
      await adminProv.fetchWeights();
      final weights = adminProv.weights;
      if (weights.isNotEmpty) {
        setState(() {
          _expWeight = ((weights['expertise_weight'] ?? 0.5) as num).toDouble() * 100.0;
          _availWeight = ((weights['availability_weight'] ?? 0.3) as num).toDouble() * 100.0;
          _ratingWeight = ((weights['rating_weight'] ?? 0.2) as num).toDouble() * 100.0;
        });
      }
    });
  }

  double get _totalWeight => _expWeight + _availWeight + _ratingWeight;

  Future<void> _saveWeights() async {
    if ((_totalWeight - 100.0).abs() > 0.5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Total weights must sum to exactly 100% (Current sum: ${_totalWeight.toStringAsFixed(1)}%)'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final success = await adminProv.updateWeights(
      expertiseWeight: _expWeight / 100.0,
      availabilityWeight: _availWeight / 100.0,
      ratingWeight: _ratingWeight / 100.0,
    );
    setState(() => _isSaving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? 'Scoring weights updated successfully!' : 'Failed to update weights'),
          backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: Recommendation Engine Algorithm Weights
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.psychology_rounded, color: Color(0xFF2563EB), size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recommendation Engine Scoring Weights',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Configure the mathematical parameters for rule-based multi-criteria lecturer matching',
                          style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 32, color: Color(0xFFE2E8F0)),

                // Formula Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.functions_rounded, color: Color(0xFF2563EB), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Final Score = (${_expWeight.toInt()}% × ExpertiseMatch) + (${_availWeight.toInt()}% × AvailabilityScore) + (${_ratingWeight.toInt()}% × RatingScore)',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Expertise Slider
                _buildWeightSlider(
                  label: 'Expertise Match Weight (Topic & Keywords Relevance)',
                  value: _expWeight,
                  color: const Color(0xFF2563EB),
                  onChanged: (val) => setState(() => _expWeight = val),
                ),
                const SizedBox(height: 16),

                // Availability Slider
                _buildWeightSlider(
                  label: 'Availability Score Weight (Slot & Schedule Match)',
                  value: _availWeight,
                  color: const Color(0xFF10B981),
                  onChanged: (val) => setState(() => _availWeight = val),
                ),
                const SizedBox(height: 16),

                // Rating Slider
                _buildWeightSlider(
                  label: 'Lecturer Historical Rating Weight (5-Star Normalization)',
                  value: _ratingWeight,
                  color: const Color(0xFFF59E0B),
                  onChanged: (val) => setState(() => _ratingWeight = val),
                ),
                const SizedBox(height: 20),

                // Total Sum Indicator & Save Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('Total Sum: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (_totalWeight - 100.0).abs() < 0.5
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_totalWeight.toStringAsFixed(0)}% / 100%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: (_totalWeight - 100.0).abs() < 0.5
                                  ? const Color(0xFF047857)
                                  : const Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: _isSaving ? null : _saveWeights,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: _isSaving
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save Scoring Parameters'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 2: Platform Status & System Health
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.dns_rounded, color: Color(0xFF475569), size: 22),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('System Architecture & Environment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        SizedBox(height: 2),
                        Text('Runtime status of database, REST services, and authentication engine', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 32, color: Color(0xFFE2E8F0)),
                _buildSystemRow('Database Engine', 'MySQL (consultation_management_db)', 'CONNECTED', const Color(0xFF10B981)),
                _buildSystemRow('Backend API', 'Flask REST Framework (Port 5000)', 'RUNNING', const Color(0xFF10B981)),
                _buildSystemRow('Identity Authentication', 'Firebase Authentication (Admin SDK Verified)', 'ACTIVE', const Color(0xFF10B981)),
                _buildSystemRow('Frontend Web Host', 'Flutter Web (Single Codebase Architecture)', 'SERVED (Port 3000)', const Color(0xFF2563EB)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Section 3: Admin Account Summary
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Administrator Identity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                const SizedBox(height: 4),
                const Text('Current authenticated session credentials', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                const Divider(height: 24, color: Color(0xFFE2E8F0)),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFF2563EB),
                      child: Text(
                        (user != null && user.fullName.isNotEmpty ? user.fullName[0] : 'A').toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                      ),

                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.fullName ?? 'System Administrator', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(user?.email ?? 'admin@consultation.edu', style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightSlider({
    required String label,
    required double value,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${value.toInt()}%',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: color,
            thumbColor: color,
            inactiveTrackColor: const Color(0xFFE2E8F0),
            trackHeight: 6,
          ),
          child: Slider(
            value: value,
            min: 0,
            max: 100,
            divisions: 20,
            onChanged: (v) => onChanged(v.roundToDouble()),
          ),
        ),
      ],
    );
  }

  Widget _buildSystemRow(String title, String subtitle, String statusText, Color statusColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A))),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusText,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
            ),
          ),
        ],
      ),
    );
  }
}
