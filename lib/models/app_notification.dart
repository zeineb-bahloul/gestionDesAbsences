import 'package:flutter/material.dart';
import 'package:workshop2/core/utils/dates.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.payload = const {},
    this.readAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get unread => readAt == null;

  String? get sessionId => payload['session_id'] as String?;

  IconData get icon => switch (type) {
    'new_declaration' => Icons.how_to_reg_outlined,
    'attendance_validated' => Icons.check_circle_outline,
    'attendance_corrected' => Icons.edit_note,
    'absence_recorded' => Icons.event_busy_outlined,
    'new_complaint' => Icons.report_outlined,
    'complaint_accepted' => Icons.thumb_up_alt_outlined,
    'complaint_rejected' => Icons.thumb_down_alt_outlined,
    'director_decision' => Icons.gavel_outlined,
    'timetable_changed' => Icons.calendar_month_outlined,
    _ => Icons.notifications_outlined,
  };

  AppNotification markedRead() => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    payload: payload,
    readAt: DateTime.now(),
    createdAt: createdAt,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final payload = json['payload'];
    return AppNotification(
      id: json['id'] as String,
      type: json['type'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      payload: payload is Map<String, dynamic> ? payload : const {},
      readAt: Dates.tryParseDateTime(json['read_at']),
      createdAt: Dates.tryParseDateTime(json['created_at']) ?? DateTime.now(),
    );
  }
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.tableName,
    required this.recordId,
    required this.createdAt,
    this.actorName,
    this.oldData,
    this.newData,
  });

  final String id;
  final String action;
  final String tableName;
  final String recordId;
  final String? actorName;
  final Map<String, dynamic>? oldData;
  final Map<String, dynamic>? newData;
  final DateTime createdAt;

  static const _ignored = {'created_at', 'updated_at'};

  /// Colonnes modifiées : nom → (ancienne valeur, nouvelle valeur).
  Map<String, (Object?, Object?)> get changes {
    final keys = <String>{...?oldData?.keys, ...?newData?.keys}
      ..removeAll(_ignored);
    final result = <String, (Object?, Object?)>{};
    for (final key in keys) {
      final before = oldData?[key];
      final after = newData?[key];
      if (action == 'update' && '$before' == '$after') continue;
      result[key] = (before, after);
    }
    return result;
  }

  String get actionLabel => switch (action) {
    'insert' => 'Création',
    'update' => 'Modification',
    'delete' => 'Suppression',
    _ => action,
  };

  factory AuditEntry.fromJson(Map<String, dynamic> json) {
    final actor = json['profiles'];
    final oldData = json['old_data'];
    final newData = json['new_data'];
    return AuditEntry(
      id: json['id'] as String,
      action: json['action'] as String? ?? '',
      tableName: json['table_name'] as String? ?? '',
      recordId: json['record_id'] as String? ?? '',
      actorName: actor is Map ? actor['full_name'] as String? : null,
      oldData: oldData is Map<String, dynamic> ? oldData : null,
      newData: newData is Map<String, dynamic> ? newData : null,
      createdAt: Dates.tryParseDateTime(json['created_at']) ?? DateTime.now(),
    );
  }
}
