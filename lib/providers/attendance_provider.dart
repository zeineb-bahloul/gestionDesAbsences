import 'package:flutter/foundation.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/repositories/attendance_repository.dart';
import 'package:workshop2/repositories/schedule_repository.dart';

/// Présences : historique et déclaration de l'étudiant, appel de l'enseignant.
class AttendanceProvider extends ChangeNotifier {
  AttendanceProvider(this._repository, this._schedule, this._sync) {
    _lastRevision = _sync.revision;
    _sync.addListener(_onSyncChanged);
  }

  final AttendanceRepository _repository;
  final ScheduleRepository _schedule;
  final SyncService _sync;
  int _lastRevision = 0;

  // --- Étudiant -------------------------------------------------------------
  bool loadingMine = false;
  String? mineError;
  bool mineFromCache = false;
  DateTime? mineSavedAt;
  List<AttendanceRecord> mine = [];

  /// Séances passées du groupe de l'étudiant (historique US-14).
  List<SessionItem> pastSessions = [];

  Future<void> loadMine() async {
    loadingMine = true;
    mineError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchMine();
      mine = result.data;
      mineFromCache = result.fromCache;
      mineSavedAt = result.savedAt;
    } catch (caught) {
      mineError = mapDatabaseError(caught);
      debugPrint('Présences : $caught');
    } finally {
      loadingMine = false;
      notifyListeners();
    }
  }

  /// Historique : présences enregistrées + séances passées sans saisie.
  Future<void> loadHistory({int days = 120}) async {
    final today = Dates.dateOnly(DateTime.now());
    try {
      final result = await _schedule.fetchSessions(
        from: today.subtract(Duration(days: days)),
        to: today,
      );
      pastSessions = result.data.reversed.toList();
    } catch (caught) {
      debugPrint('Séances passées : $caught');
    }
    await loadMine();
  }

  AttendanceRecord? recordFor(String sessionId) {
    for (final record in mine) {
      if (record.sessionId == sessionId) return record;
    }
    return null;
  }

  /// Passe par la file : hors ligne, la déclaration attend le réseau.
  /// Retourne un message à afficher.
  Future<String> declare(String sessionId, String declared) async {
    try {
      final operation = await _sync.declareAttendance(
        sessionId: sessionId,
        declared: declared,
      );
      final stillQueued = _sync.pendingDeclaration(sessionId);
      if (stillQueued == null) {
        await loadMine();
        return 'Déclaration envoyée. Elle attend la validation de l\'enseignant.';
      }
      if (stillQueued.status == 'conflict') {
        return stillQueued.error ?? 'L\'enseignant a déjà enregistré un statut.';
      }
      if (stillQueued.status == 'failed') {
        return stillQueued.error ?? 'La déclaration a été refusée.';
      }
      return operation.status == 'pending'
          ? 'Pas de réseau : la déclaration sera envoyée au retour de la connexion.'
          : 'Déclaration en attente.';
    } catch (caught) {
      return mapDatabaseError(caught);
    }
  }

  void _onSyncChanged() {
    if (_sync.revision != _lastRevision) {
      _lastRevision = _sync.revision;
      if (mine.isNotEmpty || pastSessions.isNotEmpty) loadMine();
    }
    notifyListeners();
  }

  // --- Enseignant / directeur : liste d'appel --------------------------------
  final Map<String, List<RosterEntry>> _rosters = {};
  bool loadingRoster = false;
  bool rosterFromCache = false;
  String? rosterError;
  final Set<String> _saving = {};

  List<RosterEntry> rosterFor(String sessionId) =>
      _rosters[sessionId] ?? const [];

  bool isSaving(String studentId) => _saving.contains(studentId);

  Future<void> loadRoster(String sessionId) async {
    loadingRoster = true;
    rosterError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchRoster(sessionId);
      _rosters[sessionId] = result.data;
      rosterFromCache = result.fromCache;
    } catch (caught) {
      rosterError = mapDatabaseError(caught);
      debugPrint('Liste d\'appel : $caught');
    } finally {
      loadingRoster = false;
      notifyListeners();
    }
  }

  /// Appel, validation ou correction. L'ancienne valeur part dans l'audit
  /// côté base.
  Future<bool> setStatus({
    required String sessionId,
    required String studentId,
    required AttendanceStatus status,
    String? comment,
  }) async {
    _saving.add(studentId);
    rosterError = null;
    notifyListeners();
    try {
      await _repository.setAttendance(
        sessionId: sessionId,
        studentId: studentId,
        status: status,
        comment: comment,
      );
      final result = await _repository.fetchRoster(sessionId);
      _rosters[sessionId] = result.data;
      return true;
    } catch (caught) {
      rosterError = mapDatabaseError(caught);
      debugPrint('Appel : $caught');
      return false;
    } finally {
      _saving.remove(studentId);
      notifyListeners();
    }
  }

  /// Valide d'un coup : déclarations en attente → statut déclaré,
  /// étudiants sans ligne → présent.
  Future<int> validateAll(String sessionId) async {
    var done = 0;
    for (final entry in rosterFor(sessionId)) {
      AttendanceStatus? target;
      if (entry.status == AttendanceStatus.pendingValidation) {
        target = entry.declaredAsStatus;
      } else if (entry.status == null) {
        target = AttendanceStatus.present;
      }
      if (target == null) continue;
      final ok = await setStatus(
        sessionId: sessionId,
        studentId: entry.studentId,
        status: target,
        comment: entry.comment,
      );
      if (!ok) break;
      done++;
    }
    return done;
  }

  // --- Supervision (directeur) ----------------------------------------------
  bool loadingSupervision = false;
  String? supervisionError;
  List<AttendanceRecord> supervision = [];

  Future<void> loadSupervision(SupervisionFilter filter) async {
    loadingSupervision = true;
    supervisionError = null;
    notifyListeners();
    try {
      supervision = await _repository.fetchSupervision(filter);
    } catch (caught) {
      supervisionError = mapDatabaseError(caught);
      debugPrint('Supervision : $caught');
    } finally {
      loadingSupervision = false;
      notifyListeners();
    }
  }

  /// À appeler à la déconnexion : aucune donnée d'un compte ne doit rester
  /// visible pour le suivant.
  void clear() {
    mine = [];
    pastSessions = [];
    _rosters.clear();
    supervision = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    super.dispose();
  }
}
