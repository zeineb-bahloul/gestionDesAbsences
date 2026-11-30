import 'package:workshop2/core/utils/dates.dart';

/// Séance datée (vue session_overview).
class SessionItem {
  const SessionItem({
    required this.id,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.subjectName,
    required this.subjectColor,
    required this.groupName,
    required this.className,
    required this.roomName,
    required this.teacherName,
    this.timetableId,
    this.subjectId,
    this.groupId,
    this.classId,
    this.roomId,
    this.teacherId,
  });

  final String id;
  final String? timetableId;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String status;
  final String? subjectId;
  final String subjectName;
  final String subjectColor;
  final String? groupId;
  final String groupName;
  final String? classId;
  final String className;
  final String? roomId;
  final String roomName;
  final String? teacherId;
  final String teacherName;

  bool get cancelled => status == 'cancelled';

  DateTime get startsAt {
    final time = Dates.parseTime(startTime);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  DateTime get endsAt {
    final time = Dates.parseTime(endTime);
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  /// L'étudiant peut se déclarer le jour de la séance ou après.
  bool get canDeclare => !cancelled && !Dates.dateOnly(DateTime.now()).isBefore(date);

  String get timeRange => '$startTime – $endTime';

  String get groupLabel =>
      className.isEmpty ? groupName : '$className · $groupName';

  factory SessionItem.fromJson(Map<String, dynamic> json) {
    return SessionItem(
      id: json['id'] as String,
      timetableId: json['timetable_id'] as String?,
      date: Dates.parseDate(json['session_date'] as String),
      startTime: Dates.shortTime(json['start_time'] as String? ?? ''),
      endTime: Dates.shortTime(json['end_time'] as String? ?? ''),
      status: json['status'] as String? ?? 'scheduled',
      subjectId: json['subject_id'] as String?,
      subjectName: json['subject_name'] as String? ?? 'Matière',
      subjectColor: json['subject_color'] as String? ?? '#1F4B99',
      groupId: json['group_id'] as String?,
      groupName: json['group_name'] as String? ?? '',
      classId: json['class_id'] as String?,
      className: json['class_name'] as String? ?? '',
      roomId: json['room_id'] as String?,
      roomName: json['room_name'] as String? ?? '',
      teacherId: json['teacher_id'] as String?,
      teacherName: json['teacher_name'] as String? ?? '',
    );
  }
}

/// Créneau hebdomadaire (table timetable).
class TimetableSlot {
  const TimetableSlot({
    required this.id,
    required this.teacherId,
    required this.subjectId,
    required this.groupId,
    required this.roomId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.academicYear,
    required this.isActive,
    this.teacherName = '',
    this.subjectName = '',
    this.subjectColor = '#1F4B99',
    this.groupLabel = '',
    this.roomName = '',
  });

  final String id;
  final String teacherId;
  final String subjectId;
  final String groupId;
  final String roomId;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final String academicYear;
  final bool isActive;
  final String teacherName;
  final String subjectName;
  final String subjectColor;
  final String groupLabel;
  final String roomName;

  factory TimetableSlot.fromJson(Map<String, dynamic> json) {
    final subject = json['subjects'];
    final group = json['groups'];
    final room = json['rooms'];
    final teacher = json['teachers'];
    String teacherName = '';
    if (teacher is Map && teacher['profiles'] is Map) {
      teacherName = teacher['profiles']['full_name'] as String? ?? '';
    }
    String groupLabel = '';
    if (group is Map) {
      final className = group['classes'] is Map
          ? group['classes']['name'] as String? ?? ''
          : '';
      final name = group['name'] as String? ?? '';
      groupLabel = className.isEmpty ? name : '$className · $name';
    }
    return TimetableSlot(
      id: json['id'] as String,
      teacherId: json['teacher_id'] as String,
      subjectId: json['subject_id'] as String,
      groupId: json['group_id'] as String,
      roomId: json['room_id'] as String,
      dayOfWeek: (json['day_of_week'] as num).toInt(),
      startTime: Dates.shortTime(json['start_time'] as String),
      endTime: Dates.shortTime(json['end_time'] as String),
      academicYear: json['academic_year'] as String,
      isActive: json['is_active'] as bool? ?? true,
      teacherName: teacherName,
      subjectName: subject is Map ? subject['name'] as String? ?? '' : '',
      subjectColor: subject is Map
          ? subject['color'] as String? ?? '#1F4B99'
          : '#1F4B99',
      groupLabel: groupLabel,
      roomName: room is Map ? room['name'] as String? ?? '' : '',
    );
  }
}
