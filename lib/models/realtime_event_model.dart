import 'dart:convert';

class RealtimeEvent {
  final String event;
  final String section;
  final dynamic entityId;
  final DateTime timestamp;
  final Map<String, dynamic> data;

  RealtimeEvent({
    required this.event,
    required this.section,
    this.entityId,
    required this.timestamp,
    required this.data,
  });

  factory RealtimeEvent.fromJson(Map<String, dynamic> json) {
    return RealtimeEvent(
      event: json['event'] as String? ?? 'unknown',
      section: json['section'] as String? ?? 'general',
      entityId: json['entity_id'],
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      data: json['data'] is Map<String, dynamic>
          ? json['data'] as Map<String, dynamic>
          : {},
    );
  }

  factory RealtimeEvent.fromRawData(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      return RealtimeEvent.fromJson(decoded);
    } catch (_) {
      return RealtimeEvent(
        event: 'raw',
        section: 'general',
        timestamp: DateTime.now(),
        data: {'raw': rawJson},
      );
    }
  }

  @override
  String toString() => 'RealtimeEvent($event, section: $section, entityId: $entityId)';
}
