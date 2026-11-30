class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.name,
    required this.level,
    required this.academicYear,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String level;
  final String academicYear;
  final bool isActive;

  factory SchoolClass.fromJson(Map<String, dynamic> json) {
    return SchoolClass(
      id: json['id'] as String,
      name: json['name'] as String,
      level: json['level'] as String,
      academicYear: json['academic_year'] as String,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  String get label => '$name · $level · $academicYear';
}

class StudentGroup {
  const StudentGroup({
    required this.id,
    required this.name,
    required this.classId,
    required this.className,
    required this.academicYear,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String classId;
  final String className;
  final String academicYear;
  final bool isActive;

  factory StudentGroup.fromJson(Map<String, dynamic> json) {
    final schoolClass = json['classes'];
    return StudentGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      classId: json['class_id'] as String,
      className: schoolClass is Map ? schoolClass['name'] as String? ?? '' : '',
      academicYear: schoolClass is Map
          ? schoolClass['academic_year'] as String? ?? ''
          : '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  String get label => '$className · $name';
}

class SubjectItem {
  const SubjectItem({
    required this.id,
    required this.name,
    required this.code,
    required this.color,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String code;
  final String color;
  final bool isActive;

  factory SubjectItem.fromJson(Map<String, dynamic> json) {
    return SubjectItem(
      id: json['id'] as String,
      name: json['name'] as String,
      code: json['code'] as String,
      color: json['color'] as String? ?? '#1F4B99',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class RoomItem {
  const RoomItem({
    required this.id,
    required this.name,
    required this.capacity,
    this.building,
    this.isActive = true,
  });

  final String id;
  final String name;
  final int capacity;
  final String? building;
  final bool isActive;

  factory RoomItem.fromJson(Map<String, dynamic> json) {
    return RoomItem(
      id: json['id'] as String,
      name: json['name'] as String,
      capacity: json['capacity'] as int,
      building: json['building'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class AccountRecord {
  const AccountRecord({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    required this.isActive,
    this.studentNumber,
    this.employeeNumber,
    this.groupId,
  });

  final String id;
  final String role;
  final String fullName;
  final String email;
  final bool isActive;
  final String? studentNumber;
  final String? employeeNumber;
  final String? groupId;

  String get roleLabel => switch (role) {
    'student' => 'Étudiant',
    'teacher' => 'Enseignant',
    'director' => 'Directeur',
    _ => role,
  };
}

class EnrollmentRecord {
  const EnrollmentRecord({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.groupId,
    required this.groupLabel,
    required this.academicYear,
    required this.status,
  });

  final String id;
  final String studentId;
  final String studentName;
  final String groupId;
  final String groupLabel;
  final String academicYear;
  final String status;

  bool get isActive => status == 'active';
}

class AssignmentRecord {
  const AssignmentRecord({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.subjectId,
    required this.subjectName,
    required this.groupId,
    required this.groupLabel,
  });

  final String id;
  final String teacherId;
  final String teacherName;
  final String subjectId;
  final String subjectName;
  final String groupId;
  final String groupLabel;
}

class NewAccount {
  const NewAccount({
    required this.fullName,
    required this.email,
    required this.password,
    required this.role,
    this.studentNumber,
    this.employeeNumber,
    this.groupId,
    this.academicYear,
  });

  final String fullName;
  final String email;
  final String password;
  final String role;
  final String? studentNumber;
  final String? employeeNumber;
  final String? groupId;
  final String? academicYear;
}
