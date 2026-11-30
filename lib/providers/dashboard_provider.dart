import 'package:flutter/foundation.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/app_notification.dart';
import 'package:workshop2/models/school.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/repositories/admin_repository.dart';
import 'package:workshop2/repositories/notification_repository.dart';
import 'package:workshop2/repositories/schedule_repository.dart';

/// Chiffres des tableaux de bord. Tout vient de PostgreSQL (aucun chiffre
/// inventé côté application).
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._stats, this._schedule);

  final StatsRepository _stats;
  final ScheduleRepository _schedule;

  bool loading = false;
  String? error;
  bool fromCache = false;
  DateTime? savedAt;
  Map<String, dynamic> data = {};
  List<SessionItem> todaySessions = [];

  /// Période du tableau de bord directeur, en jours.
  int periodDays = 30;

  int count(String key) => (data[key] as num?)?.toInt() ?? 0;

  double? rate(String key) => (data[key] as num?)?.toDouble();

  Future<void> loadStudent() =>
      _load(() => _stats.overview('student_overview'));

  Future<void> loadTeacher(String teacherId) async {
    await _load(() => _stats.overview('teacher_overview'));
    try {
      final today = Dates.dateOnly(DateTime.now());
      final result = await _schedule.fetchSessions(
        from: today,
        to: today,
        teacherId: teacherId,
      );
      todaySessions = result.data;
    } catch (caught) {
      debugPrint('Séances du jour : $caught');
    }
    notifyListeners();
  }

  Future<void> loadDirector({int? days}) {
    if (days != null) periodDays = days;
    final to = Dates.dateOnly(DateTime.now());
    final from = to.subtract(Duration(days: periodDays - 1));
    return _load(
      () => _stats.overview(
        'director_overview',
        params: {'p_from': Dates.sql(from), 'p_to': Dates.sql(to)},
      ),
    );
  }

  Future<void> _load(
    Future<CachedResult<Map<String, dynamic>>> Function() fetch,
  ) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await fetch();
      data = result.data;
      fromCache = result.fromCache;
      savedAt = result.savedAt;
    } catch (caught) {
      error = mapDatabaseError(caught);
      debugPrint('Tableau de bord : $caught');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    data = {};
    todaySessions = [];
    notifyListeners();
  }
}

/// Journal d'audit et options de filtre de la supervision (directeur).
class DirectorToolsProvider extends ChangeNotifier {
  DirectorToolsProvider(this._audit, this._admin);

  final AuditRepository _audit;
  final AdminRepository _admin;

  bool loadingAudit = false;
  String? auditError;
  String? auditTable;
  List<AuditEntry> audit = [];

  Future<void> loadAudit({String? table}) async {
    auditTable = table;
    loadingAudit = true;
    auditError = null;
    notifyListeners();
    try {
      audit = await _audit.fetch(tableName: table);
    } catch (caught) {
      auditError = mapDatabaseError(caught);
      debugPrint('Audit : $caught');
    } finally {
      loadingAudit = false;
      notifyListeners();
    }
  }

  // Options des filtres de supervision.
  bool optionsLoaded = false;
  List<SchoolClass> classes = [];
  List<SubjectItem> subjects = [];
  List<AccountRecord> students = [];
  List<AccountRecord> teachers = [];

  Future<void> loadOptions() async {
    if (optionsLoaded) return;
    try {
      final results = await Future.wait([
        _admin.fetchClasses(),
        _admin.fetchSubjects(),
        _admin.fetchAccounts(),
      ]);
      classes = results[0] as List<SchoolClass>;
      subjects = results[1] as List<SubjectItem>;
      final accounts = results[2] as List<AccountRecord>;
      students = [for (final a in accounts) if (a.role == 'student') a];
      teachers = [for (final a in accounts) if (a.role == 'teacher') a];
      optionsLoaded = true;
    } catch (caught) {
      debugPrint('Options de supervision : $caught');
    }
    notifyListeners();
  }
}
