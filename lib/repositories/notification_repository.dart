import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/models/app_notification.dart';

/// Notifications internes. Elles sont créées par les triggers PostgreSQL ;
/// le client lit et marque comme lu.
class NotificationRepository {
  NotificationRepository(this._client, this._reader);

  final SupabaseClient _client;
  final CachedReader _reader;

  String get _uid => _client.auth.currentUser?.id ?? 'anonyme';

  Future<CachedResult<List<AppNotification>>> fetch() async {
    final result = await _reader.rows('notifications:$_uid', () async {
      return await _client
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
    });
    return CachedResult(
      [for (final row in result.data) AppNotification.fromJson(row)],
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  Future<void> markRead(String id) {
    return _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id)
        .isFilter('read_at', null);
  }

  Future<void> markAllRead() {
    return _client.rpc('mark_all_notifications_read');
  }

  /// Écoute les nouvelles notifications de l'utilisateur (Realtime).
  RealtimeChannel subscribe(String userId, void Function() onChange) {
    return _client
        .channel('notifications:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }
}

/// Chiffres des tableaux de bord, calculés par PostgreSQL à partir des
/// présences réelles.
class StatsRepository {
  StatsRepository(this._client, this._reader);

  final SupabaseClient _client;
  final CachedReader _reader;

  String get _uid => _client.auth.currentUser?.id ?? 'anonyme';

  Future<CachedResult<Map<String, dynamic>>> overview(
    String function, {
    Map<String, dynamic>? params,
  }) async {
    final key = 'stats:$_uid:$function:${params ?? ''}';
    final result = await _reader.value(key, () async {
      return await _client.rpc(function, params: params);
    });
    final data = result.data;
    return CachedResult(
      data is Map<String, dynamic> ? data : <String, dynamic>{},
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }
}

/// Journal d'audit, lisible uniquement par le directeur (RLS).
class AuditRepository {
  AuditRepository(this._client);

  final SupabaseClient _client;

  Future<List<AuditEntry>> fetch({String? tableName, int limit = 200}) async {
    var query = _client.from('audit_logs').select('*, profiles(full_name)');
    if (tableName != null) query = query.eq('table_name', tableName);
    final rows = await query
        .order('created_at', ascending: false)
        .limit(limit);
    return [for (final row in rows) AuditEntry.fromJson(row)];
  }
}
