import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/local_database.dart';

/// Suit l'état du réseau. Une erreur réseau pendant une requête bascule aussi
/// l'application hors ligne, même si connectivity_plus annonce un réseau.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _retryTimer;

  bool online = true;

  Future<void> start() async {
    try {
      _apply(await _connectivity.checkConnectivity());
    } catch (error) {
      debugPrint('Connectivité inconnue : $error');
    }
    _subscription = _connectivity.onConnectivityChanged.listen(
      _apply,
      onError: (Object error) => debugPrint('Connectivité : $error'),
    );
  }

  void _apply(List<ConnectivityResult> results) {
    final next = results.any((result) => result != ConnectivityResult.none);
    if (next != online) {
      online = next;
      notifyListeners();
    }
  }

  /// Appelé par les repositories quand une requête échoue faute de réseau.
  void reportNetworkFailure() {
    if (online) {
      online = false;
      notifyListeners();
    }
    // Le système peut annoncer un réseau sans accès réel à Supabase :
    // on réessaie plus tard au lieu de rester hors ligne.
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 30), () async {
      if (online) return;
      try {
        final results = await _connectivity.checkConnectivity();
        if (results.any((result) => result != ConnectivityResult.none)) {
          online = true;
          notifyListeners();
        }
      } catch (error) {
        debugPrint('Connectivité : $error');
      }
    });
  }

  /// Appelé quand une requête aboutit.
  void reportNetworkSuccess() {
    if (!online) {
      online = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}

/// Erreur levée quand aucune donnée n'est disponible hors ligne.
class OfflineException implements Exception {
  const OfflineException();

  @override
  String toString() =>
      'Pas de réseau et aucune donnée enregistrée sur cet appareil.';
}

/// Vrai si l'erreur vient du réseau et pas d'un refus du serveur.
bool isNetworkError(Object error) {
  if (error is PostgrestException ||
      error is AuthApiException ||
      error is StorageException ||
      error is FunctionException) {
    return false;
  }
  if (error is OfflineException) return true;
  final text = error.toString().toLowerCase();
  return text.contains('socketexception') ||
      text.contains('clientexception') ||
      text.contains('failed host lookup') ||
      text.contains('connection') ||
      text.contains('network') ||
      text.contains('timeout') ||
      text.contains('authretryablefetch');
}

/// Résultat d'une lecture : données fraîches ou copie locale.
class CachedResult<T> {
  const CachedResult(this.data, {this.fromCache = false, this.savedAt});

  final T data;
  final bool fromCache;
  final DateTime? savedAt;
}

/// Lit le serveur quand le réseau est là, sinon la copie SQLite.
class CachedReader {
  CachedReader(this._db, this._connectivity);

  final LocalDatabase _db;
  final ConnectivityService _connectivity;

  Future<CachedResult<List<Map<String, dynamic>>>> rows(
    String key,
    Future<List<Map<String, dynamic>>> Function() fetch,
  ) async {
    final result = await value(key, () async => await fetch());
    return CachedResult(
      _asRows(result.data),
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  Future<CachedResult<Object?>> value(
    String key,
    Future<Object?> Function() fetch,
  ) async {
    if (_connectivity.online) {
      try {
        final data = await fetch();
        _connectivity.reportNetworkSuccess();
        await _db.putCache(key, data);
        return CachedResult(data);
      } catch (error) {
        if (!isNetworkError(error)) rethrow;
        _connectivity.reportNetworkFailure();
      }
    }
    final cached = await _db.readCache(key);
    if (cached == null) throw const OfflineException();
    return CachedResult(cached.data, fromCache: true, savedAt: cached.savedAt);
  }

  static List<Map<String, dynamic>> _asRows(Object? data) {
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map<String, dynamic>) item,
    ];
  }
}
