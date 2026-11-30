import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/services/local_database.dart';
import 'package:workshop2/models/profile.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/repositories/profile_repository.dart';

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Profile?> fetchCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;

    final profile = Profile.fromJson(row);
    if (profile.role == UserRole.student) {
      final student = await _client
          .from('students')
          .select('student_number, groups(name, classes(name))')
          .eq('profile_id', userId)
          .maybeSingle();
      return profile.withStudent(student);
    }
    if (profile.role == UserRole.teacher) {
      final teacher = await _client
          .from('teachers')
          .select('employee_number')
          .eq('profile_id', userId)
          .maybeSingle();
      return profile.withEmployeeNumber(teacher?['employee_number'] as String?);
    }
    return profile;
  }
}

/// Garde une copie locale du profil : sans réseau, l'application rouvre
/// l'espace du rôle avec les données déjà chargées (US-23).
class CachedProfileRepository implements ProfileRepository {
  CachedProfileRepository(this._inner, this._database, this._client);

  final ProfileRepository _inner;
  final LocalDatabase _database;
  final SupabaseClient _client;

  @override
  Future<Profile?> fetchCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    try {
      final profile = await _inner.fetchCurrentProfile();
      if (profile != null && userId != null) {
        await _database.putCache('profile:$userId', profile.toCache());
      }
      return profile;
    } catch (error) {
      if (userId == null || !isNetworkError(error)) rethrow;
      final cached = await _database.readCache('profile:$userId');
      final data = cached?.data;
      if (data is Map<String, dynamic>) return Profile.fromCache(data);
      rethrow;
    }
  }
}
