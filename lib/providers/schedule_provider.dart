import 'package:flutter/foundation.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/repositories/admin_repository.dart';
import 'package:workshop2/repositories/schedule_repository.dart';

/// Calendrier des séances (trois rôles) et gestion des créneaux (directeur).
class ScheduleProvider extends ChangeNotifier {
  ScheduleProvider(this._repository, this._admin);

  final ScheduleRepository _repository;
  final AdminRepository _admin;

  // --- Calendrier -----------------------------------------------------------
  bool loading = false;
  String? error;
  bool fromCache = false;
  DateTime? savedAt;
  List<SessionItem> sessions = [];
  DateTime? _weekStart;
  String? _teacherFilter;
  int _request = 0;

  DateTime get weekStart => _weekStart ?? Dates.startOfWeek(DateTime.now());

  /// Charge la semaine qui contient [day]. Pour un enseignant, [teacherId]
  /// limite la liste aux séances où il est affecté.
  Future<void> loadWeek(DateTime day, {String? teacherId}) async {
    final start = Dates.startOfWeek(day);
    _weekStart = start;
    _teacherFilter = teacherId;
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await _repository.fetchSessions(
        from: start,
        to: start.add(const Duration(days: 6)),
        teacherId: teacherId,
      );
      if (request != _request) return;
      sessions = result.data;
      fromCache = result.fromCache;
      savedAt = result.savedAt;
    } catch (caught) {
      if (request != _request) return;
      sessions = [];
      error = mapDatabaseError(caught);
      debugPrint('Séances : $caught');
    } finally {
      if (request == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> reload() => loadWeek(weekStart, teacherId: _teacherFilter);

  List<SessionItem> sessionsOn(DateTime day) => [
    for (final session in sessions)
      if (Dates.sameDay(session.date, day)) session,
  ];

  /// Séances d'une période libre (historique, tableau de bord enseignant).
  Future<List<SessionItem>> fetchRange(
    DateTime from,
    DateTime to, {
    String? teacherId,
  }) async {
    final result = await _repository.fetchSessions(
      from: from,
      to: to,
      teacherId: teacherId,
    );
    return result.data;
  }

  Future<SessionItem?> findSession(String id) async {
    for (final session in sessions) {
      if (session.id == id) return session;
    }
    return _repository.fetchSession(id);
  }

  Future<bool> setSessionCancelled(String sessionId, bool cancelled) async {
    try {
      await _repository.setSessionStatus(
        sessionId,
        cancelled ? 'cancelled' : 'scheduled',
      );
      await reload();
      return true;
    } catch (caught) {
      error = mapDatabaseError(caught);
      notifyListeners();
      return false;
    }
  }

  // --- Créneaux (directeur) -------------------------------------------------
  bool slotsLoading = false;
  String? slotsError;
  List<TimetableSlot> slots = [];
  List<AccountRecord> teachers = [];
  List<SubjectItem> subjects = [];
  List<StudentGroup> groups = [];
  List<RoomItem> rooms = [];
  List<AssignmentRecord> assignments = [];

  Future<void> loadSlots() async {
    slotsLoading = true;
    slotsError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.fetchSlots(),
        _admin.fetchAccounts(),
        _admin.fetchSubjects(),
        _admin.fetchGroups(),
        _admin.fetchRooms(),
        _admin.fetchAssignments(),
      ]);
      slots = results[0] as List<TimetableSlot>;
      teachers = [
        for (final account in results[1] as List<AccountRecord>)
          if (account.role == 'teacher' && account.isActive) account,
      ];
      subjects = results[2] as List<SubjectItem>;
      groups = results[3] as List<StudentGroup>;
      rooms = results[4] as List<RoomItem>;
      assignments = results[5] as List<AssignmentRecord>;
    } catch (caught) {
      slotsError = mapDatabaseError(caught);
      debugPrint('Créneaux : $caught');
    } finally {
      slotsLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createSlot({
    required String teacherId,
    required String subjectId,
    required String groupId,
    required String roomId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required String academicYear,
  }) {
    return _runSlots(() async {
      await _repository.createSlot(
        teacherId: teacherId,
        subjectId: subjectId,
        groupId: groupId,
        roomId: roomId,
        dayOfWeek: dayOfWeek,
        startTime: startTime,
        endTime: endTime,
        academicYear: academicYear,
      );
    });
  }

  Future<bool> setSlotActive(String id, bool isActive) =>
      _runSlots(() => _repository.setSlotActive(id, isActive));

  Future<bool> deleteSlot(String id) =>
      _runSlots(() => _repository.deleteSlot(id));

  /// Retourne le nombre de séances créées, ou null en cas d'erreur.
  Future<int?> generate(DateTime from, DateTime to) async {
    slotsError = null;
    try {
      final count = await _repository.generateSessions(from, to);
      return count;
    } catch (caught) {
      slotsError = mapDatabaseError(caught);
      notifyListeners();
      return null;
    }
  }

  Future<bool> _runSlots(Future<void> Function() action) async {
    slotsError = null;
    notifyListeners();
    try {
      await action();
      slots = await _repository.fetchSlots();
      return true;
    } catch (caught) {
      slotsError = mapDatabaseError(caught);
      debugPrint('Créneau : $caught');
      return false;
    } finally {
      notifyListeners();
    }
  }
}
