import 'package:flutter/foundation.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/repositories/admin_repository.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider(this._repository);

  final AdminRepository _repository;

  bool loading = false;
  String? error;
  List<SchoolClass> classes = [];
  List<StudentGroup> groups = [];
  List<SubjectItem> subjects = [];
  List<RoomItem> rooms = [];
  List<AccountRecord> accounts = [];
  List<EnrollmentRecord> enrollments = [];
  List<AssignmentRecord> assignments = [];

  Future<void> loadClasses() => _load('classes', () async {
    classes = await _repository.fetchClasses();
  });

  Future<bool> createClass({
    required String name,
    required String level,
    required String academicYear,
  }) {
    return _run(() async {
      await _repository.createClass(
        name: name,
        level: level,
        academicYear: academicYear,
      );
      classes = await _repository.fetchClasses();
    });
  }

  Future<bool> updateClass(SchoolClass schoolClass) {
    return _run(() async {
      await _repository.updateClass(schoolClass);
      classes = await _repository.fetchClasses();
    });
  }

  Future<bool> deleteClass(String id) {
    return _run(() async {
      await _repository.deleteClass(id);
      classes = await _repository.fetchClasses();
    });
  }

  Future<void> loadGroups() => _load('groups', () async {
    classes = await _repository.fetchClasses();
    groups = await _repository.fetchGroups();
  });

  Future<bool> createGroup({required String classId, required String name}) {
    return _run(() async {
      await _repository.createGroup(classId: classId, name: name);
      groups = await _repository.fetchGroups();
    });
  }

  Future<bool> deleteGroup(String id) {
    return _run(() async {
      await _repository.deleteGroup(id);
      groups = await _repository.fetchGroups();
    });
  }

  Future<bool> updateGroup({required String id, required String name}) {
    return _run(() async {
      await _repository.updateGroup(id: id, name: name);
      groups = await _repository.fetchGroups();
    });
  }

  Future<void> loadSubjects() => _load('subjects', () async {
    subjects = await _repository.fetchSubjects();
  });

  Future<bool> createSubject({
    required String name,
    required String code,
    required String color,
  }) {
    return _run(() async {
      await _repository.createSubject(name: name, code: code, color: color);
      subjects = await _repository.fetchSubjects();
    });
  }

  Future<bool> deleteSubject(String id) {
    return _run(() async {
      await _repository.deleteSubject(id);
      subjects = await _repository.fetchSubjects();
    });
  }

  Future<bool> updateSubject(SubjectItem subject) {
    return _run(() async {
      await _repository.updateSubject(subject);
      subjects = await _repository.fetchSubjects();
    });
  }

  Future<void> loadRooms() => _load('rooms', () async {
    rooms = await _repository.fetchRooms();
  });

  Future<bool> createRoom({
    required String name,
    required int capacity,
    String? building,
  }) {
    return _run(() async {
      await _repository.createRoom(
        name: name,
        capacity: capacity,
        building: building,
      );
      rooms = await _repository.fetchRooms();
    });
  }

  Future<bool> deleteRoom(String id) {
    return _run(() async {
      await _repository.deleteRoom(id);
      rooms = await _repository.fetchRooms();
    });
  }

  Future<bool> updateRoom(RoomItem room) {
    return _run(() async {
      await _repository.updateRoom(room);
      rooms = await _repository.fetchRooms();
    });
  }

  Future<void> loadAccounts() => _load('accounts', () async {
    accounts = await _repository.fetchAccounts();
    groups = await _repository.fetchGroups();
  });

  Future<bool> createAccount(NewAccount account) {
    return _run(() async {
      await _repository.createAccount(account);
      accounts = await _repository.fetchAccounts();
    });
  }

  Future<bool> setAccountActive({required String id, required bool isActive}) {
    return _run(() async {
      await _repository.setAccountActive(id: id, isActive: isActive);
      accounts = await _repository.fetchAccounts();
    });
  }

  Future<void> loadEnrollments() => _load('enrollments', () async {
    enrollments = await _repository.fetchEnrollments();
    accounts = await _repository.fetchAccounts();
    groups = await _repository.fetchGroups();
  });

  Future<bool> createEnrollment({
    required String studentId,
    required String groupId,
    required String academicYear,
  }) {
    return _run(() async {
      await _repository.createEnrollment(
        studentId: studentId,
        groupId: groupId,
        academicYear: academicYear,
      );
      enrollments = await _repository.fetchEnrollments();
    });
  }

  Future<bool> setEnrollmentActive({
    required String id,
    required bool isActive,
  }) {
    return _run(() async {
      await _repository.setEnrollmentActive(id: id, isActive: isActive);
      enrollments = await _repository.fetchEnrollments();
    });
  }

  Future<void> loadAssignments() => _load('assignments', () async {
    assignments = await _repository.fetchAssignments();
    accounts = await _repository.fetchAccounts();
    subjects = await _repository.fetchSubjects();
    groups = await _repository.fetchGroups();
  });

  Future<bool> createAssignment({
    required String teacherId,
    required String subjectId,
    required String groupId,
  }) {
    return _run(() async {
      await _repository.createAssignment(
        teacherId: teacherId,
        subjectId: subjectId,
        groupId: groupId,
      );
      assignments = await _repository.fetchAssignments();
    });
  }

  Future<bool> deleteAssignment(String id) {
    return _run(() async {
      await _repository.deleteAssignment(id);
      assignments = await _repository.fetchAssignments();
    });
  }

  /// Efface l'erreur affichée, sans reconstruire les écrans.
  void clearError() => error = null;

  /// Désactivation du référentiel (US-06) : l'élément reste dans
  /// l'historique, mais n'est plus proposé.
  Future<bool> setActive(String table, String id, bool isActive) {
    return _run(() async {
      await _repository.setActive(table: table, id: id, isActive: isActive);
      switch (table) {
        case 'classes':
          classes = await _repository.fetchClasses();
        case 'groups':
          groups = await _repository.fetchGroups();
        case 'subjects':
          subjects = await _repository.fetchSubjects();
        case 'rooms':
          rooms = await _repository.fetchRooms();
      }
    });
  }

  Future<void> _load(String section, Future<void> Function() action) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (caught) {
      error = mapDatabaseError(caught);
      debugPrint('Chargement $section : $caught');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (caught) {
      error = mapDatabaseError(caught);
      debugPrint('Administration : $caught');
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
