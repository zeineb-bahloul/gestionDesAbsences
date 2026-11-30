import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/services/local_database.dart';

enum SyncStatus {
  upToDate('À jour'),
  pending('En attente'),
  syncing('Synchronisation'),
  conflict('Conflit');

  const SyncStatus(this.label);

  final String label;
}

abstract final class OperationTypes {
  static const declareAttendance = 'declare_attendance';
  static const submitComplaint = 'submit_complaint';
}

/// File des actions faites hors ligne. Chaque opération a un identifiant
/// unique (client_id) : la rejouer deux fois ne crée pas de doublon côté
/// serveur. Rien n'est validé localement : le serveur reste la référence.
class SyncService extends ChangeNotifier {
  SyncService({
    required LocalDatabase database,
    required ConnectivityService connectivity,
    required SupabaseClient client,
  }) : _database = database,
       _connectivity = connectivity,
       _client = client;

  final LocalDatabase _database;
  final ConnectivityService _connectivity;
  final SupabaseClient _client;

  List<PendingOperation> _operations = [];
  bool syncing = false;
  DateTime? lastSync;

  /// Incrémenté après chaque envoi réussi : les écrans rechargent leurs données.
  int revision = 0;

  String? get _userId => _client.auth.currentUser?.id;

  /// Opérations de l'utilisateur connecté.
  List<PendingOperation> get operations {
    final userId = _userId;
    return [
      for (final operation in _operations)
        if (operation.userId == userId) operation,
    ];
  }

  SyncStatus get status {
    if (syncing) return SyncStatus.syncing;
    final mine = operations;
    if (mine.any((operation) => operation.status == 'conflict')) {
      return SyncStatus.conflict;
    }
    if (mine.isNotEmpty) return SyncStatus.pending;
    return SyncStatus.upToDate;
  }

  Future<void> start() async {
    try {
      _operations = await _database.listOperations();
      final saved = await _database.getState('last_sync');
      if (saved != null) lastSync = DateTime.tryParse(saved);
    } catch (error) {
      debugPrint('File hors ligne illisible : $error');
    }
    _connectivity.addListener(_onConnectivityChanged);
    notifyListeners();
    await flush();
  }

  void _onConnectivityChanged() {
    notifyListeners();
    if (_connectivity.online) flush();
  }

  /// Déclaration de l'étudiant pour une séance.
  Future<PendingOperation> declareAttendance({
    required String sessionId,
    required String declared,
  }) {
    // Une nouvelle déclaration pour la même séance remplace celle en attente.
    final previous = pendingDeclaration(sessionId);
    return _enqueue(
      OperationTypes.declareAttendance,
      {'session_id': sessionId, 'declared': declared},
      replaceId: previous?.status == 'pending' ? previous?.id : null,
    );
  }

  /// Réclamation saisie hors ligne (sans pièce jointe).
  Future<PendingOperation> submitComplaint({
    required String attendanceId,
    required String reason,
  }) {
    return _enqueue(OperationTypes.submitComplaint, {
      'attendance_id': attendanceId,
      'reason': reason,
    });
  }

  PendingOperation? pendingDeclaration(String sessionId) {
    for (final operation in operations.reversed) {
      if (operation.type == OperationTypes.declareAttendance &&
          operation.payload['session_id'] == sessionId) {
        return operation;
      }
    }
    return null;
  }

  PendingOperation? pendingComplaint(String attendanceId) {
    for (final operation in operations.reversed) {
      if (operation.type == OperationTypes.submitComplaint &&
          operation.payload['attendance_id'] == attendanceId) {
        return operation;
      }
    }
    return null;
  }

  Future<PendingOperation> _enqueue(
    String type,
    Map<String, dynamic> payload, {
    String? replaceId,
  }) async {
    final userId = _userId;
    if (userId == null) {
      throw StateError('Aucune session ouverte.');
    }
    if (replaceId != null) {
      await _database.deleteOperation(replaceId);
      _operations.removeWhere((operation) => operation.id == replaceId);
    }
    final operation = PendingOperation(
      id: const Uuid().v4(),
      userId: userId,
      type: type,
      payload: payload,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    await _database.saveOperation(operation);
    _operations.add(operation);
    notifyListeners();
    await flush();
    return _find(operation.id) ?? operation;
  }

  PendingOperation? _find(String id) {
    for (final operation in _operations) {
      if (operation.id == id) return operation;
    }
    return null;
  }

  /// Rejoue la file dans l'ordre. S'arrête à la première erreur réseau.
  Future<void> flush() async {
    if (syncing || !_connectivity.online || _userId == null) return;
    final queue = [
      for (final operation in operations)
        if (operation.status == 'pending') operation,
    ];
    if (queue.isEmpty) return;

    syncing = true;
    notifyListeners();
    var sent = 0;
    try {
      for (final operation in queue) {
        try {
          await _send(operation);
          await _database.deleteOperation(operation.id);
          _operations.removeWhere((item) => item.id == operation.id);
          sent++;
        } on PostgrestException catch (error) {
          // Le serveur a répondu et refusé : la décision déjà enregistrée
          // (enseignant ou directeur) reste la bonne. On garde notre version
          // datée pour l'afficher à l'étudiant.
          final updated = operation.copyWith(
            status: error.code == 'P0001' ? 'conflict' : 'failed',
            error: error.message,
          );
          await _database.saveOperation(updated);
          _replace(updated);
        } catch (error) {
          if (isNetworkError(error)) {
            _connectivity.reportNetworkFailure();
            break;
          }
          final updated = operation.copyWith(
            status: 'failed',
            error: error.toString(),
          );
          await _database.saveOperation(updated);
          _replace(updated);
        }
      }
    } finally {
      syncing = false;
      if (sent > 0) {
        revision++;
        lastSync = DateTime.now();
        await _database.setState('last_sync', lastSync!.toIso8601String());
      }
      notifyListeners();
    }
  }

  Future<void> _send(PendingOperation operation) async {
    switch (operation.type) {
      case OperationTypes.declareAttendance:
        await _client.rpc(
          'declare_attendance',
          params: {
            'p_session_id': operation.payload['session_id'],
            'p_declared': operation.payload['declared'],
            'p_client_id': operation.id,
          },
        );
      case OperationTypes.submitComplaint:
        await _client.rpc(
          'submit_complaint',
          params: {
            'p_attendance_id': operation.payload['attendance_id'],
            'p_reason': operation.payload['reason'],
          },
        );
      default:
        throw StateError('Opération inconnue : ${operation.type}');
    }
  }

  void _replace(PendingOperation updated) {
    final index = _operations.indexWhere((item) => item.id == updated.id);
    if (index >= 0) _operations[index] = updated;
  }

  /// L'utilisateur a lu le conflit : la version locale est retirée de la file.
  Future<void> dismiss(String id) async {
    await _database.deleteOperation(id);
    _operations.removeWhere((operation) => operation.id == id);
    notifyListeners();
  }

  Future<void> retry(String id) async {
    final operation = _find(id);
    if (operation == null) return;
    final updated = operation.copyWith(status: 'pending');
    await _database.saveOperation(updated);
    _replace(updated);
    notifyListeners();
    await flush();
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
