import 'package:flutter/material.dart';
import 'package:workshop2/core/utils/dates.dart';

/// Statut officiel d'une présence. Les valeurs suivent l'enum PostgreSQL
/// public.attendance_status.
enum AttendanceStatus {
  pendingValidation('pending_validation', 'En attente'),
  present('present', 'Présent'),
  absent('absent', 'Absent'),
  lateArrival('late', 'Retard'),
  contested('contested', 'Contesté'),
  justified('justified', 'Justifié'),
  unjustified('unjustified', 'Injustifié');

  const AttendanceStatus(this.value, this.label);

  final String value;
  final String label;

  static AttendanceStatus? tryParse(Object? raw) {
    for (final status in values) {
      if (status.value == raw) return status;
    }
    return null;
  }

  static AttendanceStatus parse(Object? raw) =>
      tryParse(raw) ?? AttendanceStatus.pendingValidation;

  /// Statuts qu'un enseignant pose pendant l'appel.
  static const callStatuses = [present, absent, lateArrival];

  bool get isFinal =>
      this == present ||
      this == absent ||
      this == lateArrival ||
      this == justified ||
      this == unjustified;

  Color color(ColorScheme scheme) => switch (this) {
    AttendanceStatus.pendingValidation => Colors.orange.shade700,
    AttendanceStatus.present => Colors.green.shade700,
    AttendanceStatus.absent => scheme.error,
    AttendanceStatus.lateArrival => Colors.amber.shade800,
    AttendanceStatus.contested => Colors.purple.shade400,
    AttendanceStatus.justified => Colors.teal.shade600,
    AttendanceStatus.unjustified => Colors.red.shade900,
  };

  IconData get icon => switch (this) {
    AttendanceStatus.pendingValidation => Icons.hourglass_top,
    AttendanceStatus.present => Icons.check_circle_outline,
    AttendanceStatus.absent => Icons.cancel_outlined,
    AttendanceStatus.lateArrival => Icons.schedule,
    AttendanceStatus.contested => Icons.gavel_outlined,
    AttendanceStatus.justified => Icons.verified_outlined,
    AttendanceStatus.unjustified => Icons.block,
  };
}

/// Une ligne de la vue attendance_overview.
class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.status,
    required this.sessionDate,
    required this.startTime,
    required this.endTime,
    this.declaredStatus,
    this.source,
    this.comment,
    this.validatedAt,
    this.updatedAt,
    this.subjectName,
    this.subjectColor,
    this.groupName,
    this.className,
    this.studentName,
    this.studentNumber,
    this.teacherName,
    this.teacherId,
    this.groupId,
    this.subjectId,
    this.classId,
  });

  final String id;
  final String sessionId;
  final String studentId;
  final AttendanceStatus status;
  final String? declaredStatus;
  final String? source;
  final String? comment;
  final DateTime? validatedAt;
  final DateTime? updatedAt;
  final DateTime sessionDate;
  final String startTime;
  final String endTime;
  final String? subjectName;
  final String? subjectColor;
  final String? groupName;
  final String? className;
  final String? studentName;
  final String? studentNumber;
  final String? teacherName;
  final String? teacherId;
  final String? groupId;
  final String? subjectId;
  final String? classId;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      studentId: json['student_id'] as String,
      status: AttendanceStatus.parse(json['status']),
      declaredStatus: json['declared_status'] as String?,
      source: json['source'] as String?,
      comment: json['comment'] as String?,
      validatedAt: Dates.tryParseDateTime(json['validated_at']),
      updatedAt: Dates.tryParseDateTime(json['updated_at']),
      sessionDate: Dates.parseDate(json['session_date'] as String),
      startTime: Dates.shortTime(json['start_time'] as String? ?? ''),
      endTime: Dates.shortTime(json['end_time'] as String? ?? ''),
      subjectName: json['subject_name'] as String?,
      subjectColor: json['subject_color'] as String?,
      groupName: json['group_name'] as String?,
      className: json['class_name'] as String?,
      studentName: json['student_name'] as String?,
      studentNumber: json['student_number'] as String?,
      teacherName: json['teacher_name'] as String?,
      teacherId: json['teacher_id'] as String?,
      groupId: json['group_id'] as String?,
      subjectId: json['subject_id'] as String?,
      classId: json['class_id'] as String?,
    );
  }

  String get declaredLabel => switch (declaredStatus) {
    'present' => 'présent',
    'absent' => 'absent',
    _ => '—',
  };
}

/// Une ligne de la liste d'appel (fonction session_roster).
class RosterEntry {
  const RosterEntry({
    required this.studentId,
    required this.fullName,
    this.studentNumber,
    this.attendanceId,
    this.status,
    this.declaredStatus,
    this.source,
    this.comment,
    this.updatedAt,
  });

  final String studentId;
  final String fullName;
  final String? studentNumber;
  final String? attendanceId;
  final AttendanceStatus? status;
  final String? declaredStatus;
  final String? source;
  final String? comment;
  final DateTime? updatedAt;

  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    return RosterEntry(
      studentId: json['student_id'] as String,
      fullName: json['full_name'] as String? ?? 'Étudiant',
      studentNumber: json['student_number'] as String?,
      attendanceId: json['attendance_id'] as String?,
      status: AttendanceStatus.tryParse(json['status']),
      declaredStatus: json['declared_status'] as String?,
      source: json['source'] as String?,
      comment: json['comment'] as String?,
      updatedAt: Dates.tryParseDateTime(json['updated_at']),
    );
  }

  /// Statut d'appel qui valide la déclaration telle quelle.
  AttendanceStatus? get declaredAsStatus => switch (declaredStatus) {
    'present' => AttendanceStatus.present,
    'absent' => AttendanceStatus.absent,
    _ => null,
  };
}
