import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/repositories/admin_repository.dart';

class SupabaseAdminRepository implements AdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<SchoolClass>> fetchClasses() async {
    final rows = await _client
        .from('classes')
        .select('id, name, level, academic_year, is_active')
        .order('academic_year')
        .order('name');
    return [for (final row in rows) SchoolClass.fromJson(row)];
  }

  @override
  Future<void> createClass({
    required String name,
    required String level,
    required String academicYear,
  }) {
    return _client.from('classes').insert({
      'name': name.trim(),
      'level': level.trim(),
      'academic_year': academicYear.trim(),
    });
  }

  @override
  Future<void> updateClass(SchoolClass schoolClass) {
    return _client
        .from('classes')
        .update({
          'name': schoolClass.name.trim(),
          'level': schoolClass.level.trim(),
          'academic_year': schoolClass.academicYear.trim(),
        })
        .eq('id', schoolClass.id);
  }

  @override
  Future<void> deleteClass(String id) {
    return _client.from('classes').delete().eq('id', id);
  }

  @override
  Future<List<StudentGroup>> fetchGroups() async {
    final rows = await _client
        .from('groups')
        .select('id, name, class_id, is_active, classes(name, academic_year)')
        .order('name');
    return [for (final row in rows) StudentGroup.fromJson(row)];
  }

  @override
  Future<void> createGroup({required String classId, required String name}) {
    return _client.from('groups').insert({
      'class_id': classId,
      'name': name.trim(),
    });
  }

  @override
  Future<void> updateGroup({required String id, required String name}) {
    return _client.from('groups').update({'name': name.trim()}).eq('id', id);
  }

  @override
  Future<void> deleteGroup(String id) {
    return _client.from('groups').delete().eq('id', id);
  }

  @override
  Future<List<SubjectItem>> fetchSubjects() async {
    final rows = await _client
        .from('subjects')
        .select('id, name, code, color, is_active')
        .order('name');
    return [for (final row in rows) SubjectItem.fromJson(row)];
  }

  @override
  Future<void> createSubject({
    required String name,
    required String code,
    required String color,
  }) {
    return _client.from('subjects').insert({
      'name': name.trim(),
      'code': code.trim().toUpperCase(),
      'color': color,
    });
  }

  @override
  Future<void> updateSubject(SubjectItem subject) {
    return _client
        .from('subjects')
        .update({
          'name': subject.name.trim(),
          'code': subject.code.trim().toUpperCase(),
          'color': subject.color,
        })
        .eq('id', subject.id);
  }

  @override
  Future<void> deleteSubject(String id) {
    return _client.from('subjects').delete().eq('id', id);
  }

  @override
  Future<List<RoomItem>> fetchRooms() async {
    final rows = await _client.from('rooms').select().order('name');
    return [for (final row in rows) RoomItem.fromJson(row)];
  }

  @override
  Future<void> createRoom({
    required String name,
    required int capacity,
    String? building,
  }) {
    return _client.from('rooms').insert({
      'name': name.trim(),
      'capacity': capacity,
      'building': _blankToNull(building),
    });
  }

  @override
  Future<void> updateRoom(RoomItem room) {
    return _client
        .from('rooms')
        .update({
          'name': room.name.trim(),
          'capacity': room.capacity,
          'building': _blankToNull(room.building),
        })
        .eq('id', room.id);
  }

  @override
  Future<void> deleteRoom(String id) {
    return _client.from('rooms').delete().eq('id', id);
  }

  @override
  Future<List<AccountRecord>> fetchAccounts() async {
    final profiles = await _client
        .from('profiles')
        .select('id, role, full_name, email, is_active')
        .order('full_name');
    final students = await _client
        .from('students')
        .select('profile_id, student_number, group_id');
    final teachers = await _client
        .from('teachers')
        .select('profile_id, employee_number');

    final studentById = {
      for (final row in students) row['profile_id'] as String: row,
    };
    final teacherById = {
      for (final row in teachers) row['profile_id'] as String: row,
    };

    return [
      for (final row in profiles)
        AccountRecord(
          id: row['id'] as String,
          role: row['role'] as String,
          fullName: row['full_name'] as String,
          email: row['email'] as String,
          isActive: row['is_active'] as bool? ?? true,
          studentNumber: studentById[row['id']]?['student_number'] as String?,
          employeeNumber: teacherById[row['id']]?['employee_number'] as String?,
          groupId: studentById[row['id']]?['group_id'] as String?,
        ),
    ];
  }

  @override
  Future<void> createAccount(NewAccount account) async {
    final response = await _client.functions.invoke(
      'admin-create-user',
      body: {
        'full_name': account.fullName.trim(),
        'email': account.email.trim(),
        'password': account.password,
        'role': account.role,
        'student_number': account.studentNumber,
        'employee_number': account.employeeNumber,
        'group_id': account.groupId,
        'academic_year': account.academicYear,
      },
    );
    final data = response.data;
    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }
  }

  @override
  Future<void> setAccountActive({required String id, required bool isActive}) {
    return _client
        .from('profiles')
        .update({'is_active': isActive})
        .eq('id', id);
  }

  @override
  Future<List<EnrollmentRecord>> fetchEnrollments() async {
    final rows = await _client
        .from('enrollments')
        .select(
          'id, student_id, group_id, academic_year, status, '
          'groups(name, classes(name))',
        )
        .order('academic_year', ascending: false);
    final accounts = await fetchAccounts();
    final names = {
      for (final account in accounts) account.id: account.fullName,
    };

    return [
      for (final row in rows)
        EnrollmentRecord(
          id: row['id'] as String,
          studentId: row['student_id'] as String,
          studentName: names[row['student_id']] ?? 'Étudiant',
          groupId: row['group_id'] as String,
          groupLabel: _groupLabel(row['groups']),
          academicYear: row['academic_year'] as String,
          status: row['status'] as String,
        ),
    ];
  }

  @override
  Future<void> createEnrollment({
    required String studentId,
    required String groupId,
    required String academicYear,
  }) {
    return _client.from('enrollments').insert({
      'student_id': studentId,
      'group_id': groupId,
      'academic_year': academicYear.trim(),
      'status': 'active',
    });
  }

  @override
  Future<void> setEnrollmentActive({
    required String id,
    required bool isActive,
  }) {
    return _client
        .from('enrollments')
        .update({'status': isActive ? 'active' : 'inactive'})
        .eq('id', id);
  }

  @override
  Future<List<AssignmentRecord>> fetchAssignments() async {
    final rows = await _client
        .from('teacher_subjects')
        .select(
          'id, teacher_id, subject_id, group_id, subjects(name), groups(name, classes(name))',
        );
    final accounts = await fetchAccounts();
    final names = {
      for (final account in accounts) account.id: account.fullName,
    };

    return [
      for (final row in rows)
        AssignmentRecord(
          id: row['id'] as String,
          teacherId: row['teacher_id'] as String,
          teacherName: names[row['teacher_id']] ?? 'Enseignant',
          subjectId: row['subject_id'] as String,
          subjectName: row['subjects'] is Map
              ? row['subjects']['name'] as String? ?? ''
              : '',
          groupId: row['group_id'] as String,
          groupLabel: _groupLabel(row['groups']),
        ),
    ];
  }

  @override
  Future<void> createAssignment({
    required String teacherId,
    required String subjectId,
    required String groupId,
  }) {
    return _client.from('teacher_subjects').insert({
      'teacher_id': teacherId,
      'subject_id': subjectId,
      'group_id': groupId,
    });
  }

  @override
  Future<void> deleteAssignment(String id) {
    return _client.from('teacher_subjects').delete().eq('id', id);
  }

  @override
  Future<void> setActive({
    required String table,
    required String id,
    required bool isActive,
  }) {
    const allowed = {'classes', 'groups', 'subjects', 'rooms'};
    if (!allowed.contains(table)) {
      throw ArgumentError('Table non gérée : $table');
    }
    return _client.from(table).update({'is_active': isActive}).eq('id', id);
  }

  String? _blankToNull(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  String _groupLabel(Object? group) {
    if (group is! Map) return '';
    final className = group['classes'] is Map
        ? group['classes']['name'] as String? ?? ''
        : '';
    final name = group['name'] as String? ?? '';
    if (className.isEmpty) return name;
    return '$className · $name';
  }
}
