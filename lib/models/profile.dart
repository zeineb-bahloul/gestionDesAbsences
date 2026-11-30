import 'package:workshop2/models/user_role.dart';

class Profile {
  const Profile({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    required this.isActive,
    this.phone,
    this.studentNumber,
    this.employeeNumber,
    this.className,
    this.groupName,
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String email;
  final String? phone;
  final bool isActive;
  final String? studentNumber;
  final String? employeeNumber;
  final String? className;
  final String? groupName;

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] as String,
      role: UserRole.parse(json['role'] as String),
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  /// Copie locale du profil (cache hors ligne).
  Map<String, dynamic> toCache() => {
    'id': id,
    'role': role.name,
    'full_name': fullName,
    'email': email,
    'phone': phone,
    'is_active': isActive,
    'student_number': studentNumber,
    'employee_number': employeeNumber,
    'class_name': className,
    'group_name': groupName,
  };

  factory Profile.fromCache(Map<String, dynamic> json) {
    return Profile(
      id: json['id'] as String,
      role: UserRole.parse(json['role'] as String),
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      studentNumber: json['student_number'] as String?,
      employeeNumber: json['employee_number'] as String?,
      className: json['class_name'] as String?,
      groupName: json['group_name'] as String?,
    );
  }

  Profile withStudent(Map<String, dynamic>? row) {
    if (row == null) return this;
    final group = row['groups'];
    String? groupName;
    String? className;
    if (group is Map) {
      groupName = group['name'] as String?;
      final schoolClass = group['classes'];
      if (schoolClass is Map) {
        className = schoolClass['name'] as String?;
      }
    }
    return Profile(
      id: id,
      role: role,
      fullName: fullName,
      email: email,
      phone: phone,
      isActive: isActive,
      studentNumber: row['student_number'] as String?,
      employeeNumber: employeeNumber,
      className: className,
      groupName: groupName,
    );
  }

  Profile withEmployeeNumber(String? number) {
    return Profile(
      id: id,
      role: role,
      fullName: fullName,
      email: email,
      phone: phone,
      isActive: isActive,
      studentNumber: studentNumber,
      employeeNumber: number,
      className: className,
      groupName: groupName,
    );
  }
}
