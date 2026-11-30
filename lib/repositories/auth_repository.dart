class AuthSession {
  const AuthSession({required this.userId});

  final String userId;
}

abstract class AuthRepository {
  AuthSession? get currentSession;

  Stream<AuthSession?> get authStateChanges;

  Future<void> signIn({required String email, required String password});

  Future<void> signOut();
}
