import 'package:workshop2/models/school.dart';

abstract class AdminRepository {
  Future<List<SchoolClass>> fetchClasses();

  Future<void> createClass({
    required String name,
    required String level,
    required String academicYear,
  });

  Future<void> updateClass(SchoolClass schoolClass);

  Future<void> deleteClass(String id);

  Future<List<StudentGroup>> fetchGroups();

  Future<void> createGroup({required String classId, required String name});

  Future<void> updateGroup({required String id, required String name});

  Future<void> deleteGroup(String id);

  Future<List<SubjectItem>> fetchSubjects();

  Future<void> createSubject({
    required String name,
    required String code,
    required String color,
  });

  Future<void> updateSubject(SubjectItem subject);

  Future<void> deleteSubject(String id);

  Future<List<RoomItem>> fetchRooms();

  Future<void> createRoom({
    required String name,
    required int capacity,
    String? building,
  });

  Future<void> updateRoom(RoomItem room);

  Future<void> deleteRoom(String id);

  Future<List<AccountRecord>> fetchAccounts();

  Future<void> createAccount(NewAccount account);

  Future<void> setAccountActive({required String id, required bool isActive});

  Future<List<EnrollmentRecord>> fetchEnrollments();

  Future<void> createEnrollment({
    required String studentId,
    required String groupId,
    required String academicYear,
  });

  Future<void> setEnrollmentActive({
    required String id,
    required bool isActive,
  });

  Future<List<AssignmentRecord>> fetchAssignments();

  Future<void> createAssignment({
    required String teacherId,
    required String subjectId,
    required String groupId,
  });

  Future<void> deleteAssignment(String id);

  /// Désactive ou réactive une classe, un groupe, une matière ou une salle.
  Future<void> setActive({
    required String table,
    required String id,
    required bool isActive,
  });
}
