import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/session.dart';

/// Emploi du temps (créneaux) et séances datées.
class ScheduleRepository {
  ScheduleRepository(this._client, this._reader);

  final SupabaseClient _client;
  final CachedReader _reader;

  String get _uid => _client.auth.currentUser?.id ?? 'anonyme';

  static const _slotColumns =
      '*, subjects(name, color), groups(name, classes(name)), rooms(name), '
      'teachers(profiles(full_name))';

  Future<CachedResult<List<SessionItem>>> fetchSessions({
    required DateTime from,
    required DateTime to,
    String? teacherId,
    String? groupId,
  }) async {
    final key =
        'sessions:$_uid:${Dates.sql(from)}:${Dates.sql(to)}:${teacherId ?? ''}:${groupId ?? ''}';
    final result = await _reader.rows(key, () async {
      var query = _client
          .from('session_overview')
          .select()
          .gte('session_date', Dates.sql(from))
          .lte('session_date', Dates.sql(to));
      if (teacherId != null) query = query.eq('teacher_id', teacherId);
      if (groupId != null) query = query.eq('group_id', groupId);
      return await query.order('session_date').order('start_time');
    });
    return CachedResult(
      [for (final row in result.data) SessionItem.fromJson(row)],
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  Future<SessionItem?> fetchSession(String id) async {
    final result = await _reader.value('session:$id', () async {
      return await _client
          .from('session_overview')
          .select()
          .eq('id', id)
          .maybeSingle();
    });
    final data = result.data;
    if (data is! Map<String, dynamic>) return null;
    return SessionItem.fromJson(data);
  }

  Future<List<TimetableSlot>> fetchSlots() async {
    final rows = await _client
        .from('timetable')
        .select(_slotColumns)
        .order('day_of_week')
        .order('start_time');
    return [for (final row in rows) TimetableSlot.fromJson(row)];
  }

  Future<void> createSlot({
    required String teacherId,
    required String subjectId,
    required String groupId,
    required String roomId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required String academicYear,
  }) {
    return _client.from('timetable').insert({
      'teacher_id': teacherId,
      'subject_id': subjectId,
      'group_id': groupId,
      'room_id': roomId,
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'academic_year': academicYear.trim(),
    });
  }

  Future<void> setSlotActive(String id, bool isActive) {
    return _client
        .from('timetable')
        .update({'is_active': isActive})
        .eq('id', id);
  }

  Future<void> deleteSlot(String id) {
    return _client.from('timetable').delete().eq('id', id);
  }

  /// Retourne le nombre de séances créées. Relancer ne crée pas de doublon.
  Future<int> generateSessions(DateTime from, DateTime to) async {
    final result = await _client.rpc(
      'generate_sessions',
      params: {'p_from': Dates.sql(from), 'p_to': Dates.sql(to)},
    );
    return (result as num?)?.toInt() ?? 0;
  }

  Future<void> setSessionStatus(String sessionId, String status) {
    return _client.rpc(
      'set_session_status',
      params: {'p_session_id': sessionId, 'p_status': status},
    );
  }
}
