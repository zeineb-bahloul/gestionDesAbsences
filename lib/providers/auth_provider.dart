import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:workshop2/core/utils/auth_errors.dart';
import 'package:workshop2/models/profile.dart';
import 'package:workshop2/repositories/auth_repository.dart';
import 'package:workshop2/repositories/profile_repository.dart';

class AuthProvider extends ChangeNotifier {
  factory AuthProvider({
    required AuthRepository authRepository,
    required ProfileRepository profileRepository,
  }) => AuthProvider._(authRepository, profileRepository);

  AuthProvider._(this._authRepository, this._profileRepository) {
    _subscription = _authRepository.authStateChanges.listen(_onSession);
    unawaited(_onSession(_authRepository.currentSession));
  }

  final AuthRepository _authRepository;
  final ProfileRepository _profileRepository;
  StreamSubscription<AuthSession?>? _subscription;

  bool initializing = true;
  bool loadingProfile = false;
  bool hasSession = false;
  bool submitting = false;
  Profile? profile;
  bool profileMissing = false;
  String? profileError;
  String? errorMessage;

  bool _keepError = false;
  bool _closed = false;
  int _generation = 0;
  String? _userId;

  bool get isAuthenticated => hasSession && profile != null;

  Future<void> signIn({required String email, required String password}) async {
    submitting = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _authRepository.signIn(email: email, password: password);
    } catch (error) {
      errorMessage = mapAuthError(error);
      debugPrint('Connexion refusée : $error');
    } finally {
      submitting = false;
      if (!_closed) notifyListeners();
    }
  }

  Future<void> signOut() {
    return _authRepository.signOut();
  }

  Future<void> reloadProfile() => _loadProfile();

  Future<void> _onSession(AuthSession? session) async {
    // Correctif : Supabase émet un événement à chaque rafraîchissement du
    // jeton. Recharger le profil passait loadingProfile à true et le routeur
    // renvoyait l'utilisateur vers l'écran de chargement puis l'accueil.
    if (session != null &&
        session.userId == _userId &&
        profile != null &&
        !loadingProfile) {
      return;
    }
    final generation = ++_generation;
    _userId = session?.userId;
    if (session == null) {
      hasSession = false;
      loadingProfile = false;
      profile = null;
      profileMissing = false;
      profileError = null;
      if (!_keepError) errorMessage = null;
      _keepError = false;
      initializing = false;
      if (!_closed) notifyListeners();
      return;
    }

    hasSession = true;
    loadingProfile = true;
    if (!_closed) notifyListeners();
    await _loadProfile(generation);
  }

  Future<void> _loadProfile([int? generation]) async {
    final current = generation ?? ++_generation;
    try {
      final loaded = await _profileRepository.fetchCurrentProfile();
      if (current != _generation || _closed) return;
      if (loaded == null) {
        profile = null;
        profileMissing = true;
        profileError = null;
        return;
      }
      if (!loaded.isActive) {
        profile = null;
        profileMissing = false;
        profileError = null;
        errorMessage = 'Ce compte est désactivé. Contactez l\'administration.';
        _keepError = true;
        await _authRepository.signOut();
        return;
      }
      profile = loaded;
      profileMissing = false;
      profileError = null;
    } catch (error) {
      if (current != _generation || _closed) return;
      profile = null;
      profileMissing = false;
      profileError = mapProfileError(error);
      debugPrint('Profil illisible : $error');
    } finally {
      if (current == _generation && !_closed) {
        loadingProfile = false;
        initializing = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _closed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
