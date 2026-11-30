import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/attendance.dart';

class SupervisionFilter {
  const SupervisionFilter({
    required this.from,
    required this.to,
    this.studentId,
    this.classId,
    this.teacherId,
    this.subjectId,
    this.status,
  });

  final DateTime from;
  final DateTime to;
  final String? studentId;
  final String? classId;
  final String? teacherId;
  final String? subjectId;
  final AttendanceStatus? status;
}

/// Présences : lecture par la vue attendance_overview, écriture uniquement par
/// les fonctions PostgreSQL (aucun update libre sur la colonne status).
class AttendanceRepository {
  AttendanceRepository(this._client, this._reader);

  final SupabaseClient _client;
  final CachedReader _reader;

  String get _uid => _client.auth.currentUser?.id ?? 'anonyme';

  /// Historique de l'étudiant connecté.
  Future<CachedResult<List<AttendanceRecord>>> fetchMine() async {
    final result = await _reader.rows('attendance:mine:$_uid', () async {
      return await _client
          .from('attendance_overview')
          .select()
          .eq('student_id', _uid)
          .order('session_date', ascending: false)
          .order('start_time', ascending: false);
    });
    return CachedResult(
      [for (final row in result.data) AttendanceRecord.fromJson(row)],
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  /// Liste d'appel d'une séance (enseignant de la séance ou directeur).
  Future<CachedResult<List<RosterEntry>>> fetchRoster(String sessionId) async {
    final result = await _reader.rows('roster:$sessionId', () async {
      final data = await _client.rpc(
        'session_roster',
        params: {'p_session_id': sessionId},
      );
      return [
        for (final row in (data as List? ?? const []))
          Map<String, dynamic>.from(row as Map),
      ];
    });
    return CachedResult(
      [for (final row in result.data) RosterEntry.fromJson(row)],
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  /// Appel, validation ou correction par l'enseignant.
  Future<void> setAttendance({
    required String sessionId,
    required String studentId,
    required AttendanceStatus status,
    String? comment,
  }) {
    return _client.rpc(
      'teacher_set_attendance',
      params: {
        'p_session_id': sessionId,
        'p_student_id': studentId,
        'p_status': status.value,
        'p_comment': comment,
      },
    );
  }

  Future<List<AttendanceRecord>> fetchSupervision(
    SupervisionFilter filter,
  ) async {
    var query = _client
        .from('attendance_overview')
        .select()
        .gte('session_date', Dates.sql(filter.from))
        .lte('session_date', Dates.sql(filter.to));
    if (filter.studentId != null) {
      query = query.eq('student_id', filter.studentId!);
    }
    if (filter.classId != null) query = query.eq('class_id', filter.classId!);
    if (filter.teacherId != null) {
      query = query.eq('teacher_id', filter.teacherId!);
    }
    if (filter.subjectId != null) {
      query = query.eq('subject_id', filter.subjectId!);
    }
    if (filter.status != null) query = query.eq('status', filter.status!.value);
    final rows = await query
        .order('session_date', ascending: false)
        .order('start_time', ascending: false)
        .limit(500);
    return [for (final row in rows) AttendanceRecord.fromJson(row)];
  }
}
