import 'package:flutter/material.dart';
import 'package:workshop2/core/utils/dates.dart';

enum ComplaintStatus {
  submitted('submitted', 'Envoyée'),
  accepted('accepted', 'Acceptée'),
  rejected('rejected', 'Refusée'),
  escalated('escalated', 'Transmise au directeur'),
  directorAccepted('director_accepted', 'Acceptée par le directeur'),
  directorRejected('director_rejected', 'Refusée par le directeur');

  const ComplaintStatus(this.value, this.label);

  final String value;
  final String label;

  static ComplaintStatus parse(Object? raw) {
    for (final status in values) {
      if (status.value == raw) return status;
    }
    return ComplaintStatus.submitted;
  }

  bool get open => this == submitted || this == escalated;

  Color color(ColorScheme scheme) => switch (this) {
    ComplaintStatus.submitted => Colors.orange.shade700,
    ComplaintStatus.escalated => Colors.purple.shade400,
    ComplaintStatus.accepted ||
    ComplaintStatus.directorAccepted => Colors.green.shade700,
    ComplaintStatus.rejected || ComplaintStatus.directorRejected => scheme.error,
  };
}

class ComplaintAttachment {
  const ComplaintAttachment({
    required this.id,
    required this.storagePath,
    required this.fileName,
  });

  final String id;
  final String storagePath;
  final String fileName;

  factory ComplaintAttachment.fromJson(Map<String, dynamic> json) {
    return ComplaintAttachment(
      id: json['id'] as String,
      storagePath: json['storage_path'] as String,
      fileName: json['file_name'] as String? ?? 'justificatif',
    );
  }
}

class Complaint {
  const Complaint({
    required this.id,
    required this.attendanceId,
    required this.studentId,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.teacherResponse,
    this.directorDecision,
    this.studentName,
    this.subjectName,
    this.sessionDate,
    this.sessionTime,
    this.sessionId,
    this.attachments = const [],
  });

  final String id;
  final String attendanceId;
  final String studentId;
  final String reason;
  final ComplaintStatus status;
  final String? teacherResponse;
  final String? directorDecision;
  final DateTime createdAt;
  final String? studentName;
  final String? subjectName;
  final DateTime? sessionDate;
  final String? sessionTime;
  final String? sessionId;
  final List<ComplaintAttachment> attachments;

  String get sessionLabel {
    final subject = subjectName ?? 'Séance';
    final date = sessionDate;
    if (date == null) return subject;
    final time = sessionTime == null ? '' : ' · $sessionTime';
    return '$subject · ${Dates.date(date)}$time';
  }

  /// Ligne lue avec :
  /// complaints(*, complaint_attachments(*),
  ///   students(student_number, profiles(full_name)),
  ///   attendance(session_id, sessions(session_date, start_time, subjects(name))))
  factory Complaint.fromJson(Map<String, dynamic> json) {
    String? studentName;
    final student = json['students'];
    if (student is Map && student['profiles'] is Map) {
      studentName = student['profiles']['full_name'] as String?;
    }

    String? subjectName;
    DateTime? sessionDate;
    String? sessionTime;
    String? sessionId;
    final attendance = json['attendance'];
    if (attendance is Map) {
      sessionId = attendance['session_id'] as String?;
      final session = attendance['sessions'];
      if (session is Map) {
        final rawDate = session['session_date'];
        if (rawDate is String) sessionDate = DateTime.tryParse(rawDate);
        final rawTime = session['start_time'];
        if (rawTime is String) sessionTime = Dates.shortTime(rawTime);
        if (session['subjects'] is Map) {
          subjectName = session['subjects']['name'] as String?;
        }
      }
    }

    final rawAttachments = json['complaint_attachments'];
    return Complaint(
      id: json['id'] as String,
      attendanceId: json['attendance_id'] as String,
      studentId: json['student_id'] as String,
      reason: json['reason'] as String? ?? '',
      status: ComplaintStatus.parse(json['status']),
      teacherResponse: json['teacher_response'] as String?,
      directorDecision: json['director_decision'] as String?,
      createdAt:
          Dates.tryParseDateTime(json['created_at']) ?? DateTime.now(),
      studentName: studentName,
      subjectName: subjectName,
      sessionDate: sessionDate,
      sessionTime: sessionTime,
      sessionId: sessionId,
      attachments: rawAttachments is List
          ? [
              for (final item in rawAttachments)
                if (item is Map<String, dynamic>)
                  ComplaintAttachment.fromJson(item),
            ]
          : const [],
    );
  }
}
