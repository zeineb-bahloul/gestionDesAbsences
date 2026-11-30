import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/core/services/sync_service.dart';
import 'package:workshop2/core/utils/database_errors.dart';
import 'package:workshop2/models/complaint.dart';
import 'package:workshop2/repositories/complaint_repository.dart';

class ComplaintResult {
  const ComplaintResult(this.ok, this.message);

  final bool ok;
  final String message;
}

/// Réclamations : dépôt (étudiant), traitement (enseignant), litiges (directeur).
class ComplaintProvider extends ChangeNotifier {
  ComplaintProvider(this._repository, this._sync, this._connectivity) {
    _lastRevision = _sync.revision;
    _sync.addListener(_onSyncChanged);
  }

  final ComplaintRepository _repository;
  final SyncService _sync;
  final ConnectivityService _connectivity;
  int _lastRevision = 0;

  bool loading = false;
  bool fromCache = false;
  String? error;
  List<Complaint> complaints = [];
  final Set<String> _busy = {};

  bool isBusy(String complaintId) => _busy.contains(complaintId);

  List<Complaint> withStatus(Set<ComplaintStatus> statuses) => [
    for (final complaint in complaints)
      if (statuses.contains(complaint.status)) complaint,
  ];

  Complaint? forAttendance(String attendanceId) {
    for (final complaint in complaints) {
      if (complaint.attendanceId == attendanceId) return complaint;
    }
    return null;
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await _repository.fetchComplaints();
      complaints = result.data;
      fromCache = result.fromCache;
    } catch (caught) {
      error = mapDatabaseError(caught);
      debugPrint('Réclamations : $caught');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Dépôt d'une réclamation depuis une absence. Hors ligne, elle part dans la
  /// file (sans pièce jointe, le fichier exige le réseau).
  Future<ComplaintResult> submit({
    required String attendanceId,
    required String reason,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    if (!_connectivity.online) {
      if (fileBytes != null) {
        return const ComplaintResult(
          false,
          'Le justificatif exige le réseau. Retirez le fichier pour envoyer la réclamation plus tard, ou réessayez en ligne.',
        );
      }
      await _sync.submitComplaint(attendanceId: attendanceId, reason: reason);
      return const ComplaintResult(
        true,
        'Pas de réseau : la réclamation sera envoyée au retour de la connexion.',
      );
    }

    try {
      final id = await _repository.submit(
        attendanceId: attendanceId,
        reason: reason,
      );
      var message = 'Réclamation envoyée à l\'enseignant.';
      if (fileBytes != null && fileName != null) {
        try {
          await _repository.uploadAttachment(
            complaintId: id,
            bytes: fileBytes,
            fileName: fileName,
          );
        } catch (caught) {
          debugPrint('Justificatif : $caught');
          message =
              'Réclamation envoyée, mais le justificatif n\'a pas pu être joint : ${mapDatabaseError(caught)}';
        }
      }
      await load();
      return ComplaintResult(true, message);
    } catch (caught) {
      return ComplaintResult(false, mapDatabaseError(caught));
    }
  }

  /// Ajout d'un justificatif à une réclamation encore ouverte.
  Future<ComplaintResult> attach({
    required String complaintId,
    required Uint8List bytes,
    required String fileName,
  }) {
    return _act(complaintId, 'Justificatif ajouté.', () {
      return _repository.uploadAttachment(
        complaintId: complaintId,
        bytes: bytes,
        fileName: fileName,
      );
    });
  }

  /// decision : accept, reject ou escalate. Le motif est obligatoire.
  Future<ComplaintResult> review({
    required String complaintId,
    required String decision,
    required String response,
  }) {
    final message = switch (decision) {
      'accept' => 'Réclamation acceptée : absence justifiée.',
      'reject' => 'Réclamation refusée : absence injustifiée.',
      _ => 'Réclamation transmise au directeur.',
    };
    return _act(complaintId, message, () {
      return _repository.review(
        complaintId: complaintId,
        decision: decision,
        response: response,
      );
    });
  }

  Future<ComplaintResult> decide({
    required String complaintId,
    required bool accept,
    required String motive,
  }) {
    return _act(
      complaintId,
      accept ? 'Litige tranché : absence justifiée.' : 'Litige tranché : absence injustifiée.',
      () => _repository.decide(
        complaintId: complaintId,
        accept: accept,
        motive: motive,
      ),
    );
  }

  Future<String?> attachmentUrl(String storagePath) async {
    try {
      return await _repository.signedUrl(storagePath);
    } catch (caught) {
      debugPrint('Lien du justificatif : $caught');
      return null;
    }
  }

  Future<ComplaintResult> _act(
    String complaintId,
    String success,
    Future<void> Function() action,
  ) async {
    _busy.add(complaintId);
    notifyListeners();
    try {
      await action();
      await load();
      return ComplaintResult(true, success);
    } catch (caught) {
      return ComplaintResult(false, mapDatabaseError(caught));
    } finally {
      _busy.remove(complaintId);
      notifyListeners();
    }
  }

  void _onSyncChanged() {
    if (_sync.revision != _lastRevision) {
      _lastRevision = _sync.revision;
      if (complaints.isNotEmpty) load();
    }
  }

  void clear() {
    complaints = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    super.dispose();
  }
}
