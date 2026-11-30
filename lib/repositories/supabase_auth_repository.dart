import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  AuthSession? get currentSession {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    return AuthSession(userId: session.user.id);
  }

  @override
  Stream<AuthSession?> get authStateChanges {
    return _client.auth.onAuthStateChange.map((event) {
      final session = event.session;
      if (session == null) return null;
      return AuthSession(userId: session.user.id);
    });
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<void> signOut() {
    return _client.auth.signOut();
  }
}
