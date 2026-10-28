import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';
import '../../providers/profile_provider.dart';

class BookConsultationSheet extends StatefulWidget {
  final LecturerDiscoveryModel lecturer;

  const BookConsultationSheet({super.key, required this.lecturer});

  @override
  State<BookConsultationSheet> createState() => _BookConsultationSheetState();
}

class _BookConsultationSheetState extends State<BookConsultationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _venueOrLinkController = TextEditingController();

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  ConsultationSlotModel? _selectedSlot;
  int? _selectedCategoryId;
  String _mode = 'PHYSICAL'; // PHYSICAL, ONLINE
  bool _isLoadingSlots = false;

  @override
  void initState() {
    super.initState();
    _venueOrLinkController.text = widget.lecturer.officeLocation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSlots();
      final profileProvider = Provider.of<ProfileProvider>(context, listen: false);
      if (profileProvider.categories.isNotEmpty) {
        setState(() {
          _selectedCategoryId = profileProvider.categories.first.id;
        });
      }
    });
  }

  Future<void> _loadSlots() async {
    setState(() => _isLoadingSlots = true);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    await consultationProvider.fetchLecturerSlots(widget.lecturer.id, date: dateStr);
    setState(() {
      _isLoadingSlots = false;
      _selectedSlot = null;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _venueOrLinkController.dispose();
    super.dispose();
  }

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an available consultation time slot.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final consultationProvider = Provider.of<ConsultationProvider>(context, listen: false);
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final success = await consultationProvider.bookConsultation({
      'lecturer_profile_id': widget.lecturer.id,
      'slot_id': _selectedSlot!.id,
      'consultation_date': dateStr,
      'start_time': _selectedSlot!.startTime,
      'end_time': _selectedSlot!.endTime,
      'category_id': _selectedCategoryId,
      'title': _titleController.text.trim(),
      'description': _descriptionController.text.trim(),
      'mode': _mode,
      'meeting_link_or_venue': _venueOrLinkController.text.trim(),
    });

    if (mounted) {
      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Consultation request submitted! Awaiting lecturer approval.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(consultationProvider.errorMessage ?? 'Booking failed due to schedule conflict.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = Provider.of<ProfileProvider>(context);
    final consultationProvider = Provider.of<ConsultationProvider>(context);
    final slots = consultationProvider.lecturerSlots;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header & Lecturer Info
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.roleLecturer.withValues(alpha: 0.15),
                    child: const Icon(Icons.psychology, color: AppColors.roleLecturer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Book with ${widget.lecturer.title} ${widget.lecturer.fullName}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Text(
                          widget.lecturer.department,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 24),

              // 1. Select Date
              const Text('1. Select Consultation Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                    _loadSlots();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.cardBorder),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month, color: AppColors.primary, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        DateFormat('EEEE, d MMMM yyyy').format(_selectedDate),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      const Spacer(),
                      const Text('Change', style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Select Available Slot
              const Text('2. Select Available Time Slot', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              if (_isLoadingSlots)
                const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
              else if (slots.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: AppColors.warning, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No available slots for this date. Try choosing another date.',
                          style: TextStyle(color: Color(0xFF92400E), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: slots.map((slot) {
                    final isSelected = _selectedSlot?.id == slot.id;
                    return ChoiceChip(
                      label: Text(slot.formattedTimeRange),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (selected) {
                        setState(() => _selectedSlot = selected ? slot : null);
                      },
                    );
                  }).toList(),
                ),
              const SizedBox(height: 16),

              // 3. Consultation Category & Topic
              const Text('3. Consultation Topic / Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _selectedCategoryId,
                isExpanded: true,
                decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
                items: profileProvider.categories.map((cat) {
                  return DropdownMenuItem<int>(
                    value: cat.id,
                    child: Text(cat.name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedCategoryId = val),
              ),
              const SizedBox(height: 14),

              // 4. Title & Details
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Consultation Subject / Title',
                  hintText: 'e.g. FYP Method Review, State Management Bug',
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Detailed Questions / Specific Needs',
                  hintText: 'Provide context on the issue or topic you want to discuss with the lecturer...',
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Description is required' : null,
              ),
              const SizedBox(height: 14),

              // 5. Consultation Mode (Physical vs Online)
              const Text('5. Preferred Consultation Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'PHYSICAL', icon: Icon(Icons.room, size: 16), label: Text('Physical')),
                  ButtonSegment(value: 'ONLINE', icon: Icon(Icons.videocam, size: 16), label: Text('Online')),
                ],
                selected: {_mode},
                onSelectionChanged: (Set<String> newSelection) {
                  setState(() {
                    _mode = newSelection.first;
                    _venueOrLinkController.text = _mode == 'PHYSICAL'
                        ? widget.lecturer.officeLocation
                        : 'Online Google Meet / MS Teams';
                  });
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _venueOrLinkController,
                decoration: InputDecoration(
                  labelText: _mode == 'PHYSICAL' ? 'Consultation Venue / Office' : 'Online Meeting Link',
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              ElevatedButton.icon(
                onPressed: consultationProvider.isLoading ? null : _submitBooking,
                icon: const Icon(Icons.send),
                label: consultationProvider.isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Submit Consultation Request'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
