import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/consultation_models.dart';
import '../../providers/consultation_provider.dart';

class LecturerSlotsScreen extends StatefulWidget {
  const LecturerSlotsScreen({super.key});

  @override
  State<LecturerSlotsScreen> createState() => _LecturerSlotsScreenState();
}

class _LecturerSlotsScreenState extends State<LecturerSlotsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ConsultationProvider>(context, listen: false).fetchMySlots();
    });
  }

  void _showAddSlotDialog() {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay startTime = const TimeOfDay(hour: 10, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 11, minute: 0);
    String recurrence = 'NONE';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Add Availability Slot'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date selector
                  const Text('Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) setDialogState(() => selectedDate = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.cardBorder),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(DateFormat('EEEE, d MMM yyyy').format(selectedDate)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Time range selectors
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Start Time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () async {
                                final t = await showTimePicker(context: ctx, initialTime: startTime);
                                if (t != null) setDialogState(() => startTime = t);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.cardBorder),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Text(startTime.format(ctx)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('End Time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () async {
                                final t = await showTimePicker(context: ctx, initialTime: endTime);
                                if (t != null) setDialogState(() => endTime = t);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.cardBorder),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Text(endTime.format(ctx)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Recurrence
                  const Text('Recurrence', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: recurrence,
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                    items: const [
                      DropdownMenuItem(value: 'NONE', child: Text('One-time slot')),
                      DropdownMenuItem(value: 'WEEKLY', child: Text('Repeat weekly')),
                    ],
                    onChanged: (val) => setDialogState(() => recurrence = val ?? 'NONE'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
                  final startStr = '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}:00';
                  final endStr = '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}:00';

                  if (endTime.hour < startTime.hour || (endTime.hour == startTime.hour && endTime.minute <= startTime.minute)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('End time must be after start time'), backgroundColor: AppColors.error),
                    );
                    return;
                  }

                  Navigator.pop(ctx);
                  final provider = Provider.of<ConsultationProvider>(context, listen: false);
                  final ok = await provider.createSlot(
                    slotDate: dateStr,
                    startTime: startStr,
                    endTime: endStr,
                    recurrenceType: recurrence,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok ? 'Slot added successfully' : (provider.errorMessage ?? 'Failed to add slot')),
                        backgroundColor: ok ? AppColors.success : AppColors.error,
                      ),
                    );
                  }
                },
                child: const Text('Add Slot'),
              ),
            ],
          );
        });
      },
    );
  }

  Future<void> _deleteSlot(ConsultationSlotModel slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Slot'),
        content: Text('Remove availability slot on ${slot.slotDate} (${slot.formattedTimeRange})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final provider = Provider.of<ConsultationProvider>(context, listen: false);
      final ok = await provider.deleteSlot(slot.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Slot removed' : 'Failed to remove slot'),
            backgroundColor: ok ? AppColors.success : AppColors.error,
          ),
        );
      }
    }
  }

  // Group slots by date for display
  Map<String, List<ConsultationSlotModel>> _groupByDate(List<ConsultationSlotModel> slots) {
    final map = <String, List<ConsultationSlotModel>>{};
    for (final slot in slots) {
      map.putIfAbsent(slot.slotDate, () => []).add(slot);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ConsultationProvider>(context);
    final slots = provider.mySlots;
    final grouped = _groupByDate(slots);
    final sortedDates = grouped.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Availability Slots'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => provider.fetchMySlots()),
          IconButton(icon: const Icon(Icons.add_alarm), onPressed: _showAddSlotDialog),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddSlotDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Slot'),
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : slots.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_available, size: 64, color: AppColors.roleLecturer.withValues(alpha: 0.4)),
                      const SizedBox(height: 16),
                      const Text('No availability slots yet.', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      const Text(
                        'Add your available consultation time slots so students can book with you.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: _showAddSlotDialog,
                        icon: const Icon(Icons.add_alarm),
                        label: const Text('Add First Slot'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: sortedDates.length,
                  itemBuilder: (ctx, dateIdx) {
                    final date = sortedDates[dateIdx];
                    final daySlots = grouped[date]!;
                    DateTime? parsedDate;
                    try {
                      parsedDate = DateTime.parse(date);
                    } catch (_) {}

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            parsedDate != null
                                ? DateFormat('EEEE, d MMMM yyyy').format(parsedDate)
                                : date,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary),
                          ),
                        ),
                        ...daySlots.map((slot) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: slot.isAvailable
                                      ? AppColors.success.withValues(alpha: 0.15)
                                      : AppColors.warning.withValues(alpha: 0.15),
                                  child: Icon(
                                    slot.isAvailable ? Icons.event_available : Icons.event_busy,
                                    color: slot.isAvailable ? AppColors.success : AppColors.warning,
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  slot.formattedTimeRange,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Row(
                                  children: [
                                    Text(
                                      slot.isAvailable ? 'Available' : 'Booked',
                                      style: TextStyle(
                                        color: slot.isAvailable ? AppColors.success : AppColors.warning,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (slot.recurrenceType != 'NONE') ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Weekly',
                                          style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                trailing: slot.isAvailable
                                    ? IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppColors.error),
                                        onPressed: () => _deleteSlot(slot),
                                      )
                                    : null,
                              ),
                            )),
                        const SizedBox(height: 8),
                      ],
                    );
                  },
                ),
    );
  }
}
