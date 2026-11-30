import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';
import 'package:workshop2/models/complaint.dart';

/// Réclamations. La RLS limite la lecture : l'étudiant voit les siennes,
/// l'enseignant celles de ses séances, le directeur toutes.
class ComplaintRepository {
  ComplaintRepository(this._client, this._reader);

  final SupabaseClient _client;
  final CachedReader _reader;

  static const bucket = 'justificatifs';
  static const _columns =
      '*, complaint_attachments(id, storage_path, file_name), '
      'students(student_number, profiles(full_name)), '
      'attendance(session_id, sessions(session_date, start_time, subjects(name)))';

  String get _uid => _client.auth.currentUser?.id ?? 'anonyme';

  Future<CachedResult<List<Complaint>>> fetchComplaints() async {
    final result = await _reader.rows('complaints:$_uid', () async {
      return await _client
          .from('complaints')
          .select(_columns)
          .order('created_at', ascending: false);
    });
    return CachedResult(
      [for (final row in result.data) Complaint.fromJson(row)],
      fromCache: result.fromCache,
      savedAt: result.savedAt,
    );
  }

  /// Retourne l'identifiant de la réclamation créée.
  Future<String> submit({
    required String attendanceId,
    required String reason,
  }) async {
    final id = await _client.rpc(
      'submit_complaint',
      params: {'p_attendance_id': attendanceId, 'p_reason': reason.trim()},
    );
    return id as String;
  }

  /// Dépose le fichier dans le dossier de l'étudiant, puis l'enregistre.
  Future<void> uploadAttachment({
    required String complaintId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path =
        '$_uid/$complaintId/${DateTime.now().millisecondsSinceEpoch}_$safeName';
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: _contentType(safeName)),
        );
    await _client.rpc(
      'add_complaint_attachment',
      params: {
        'p_complaint_id': complaintId,
        'p_storage_path': path,
        'p_file_name': fileName,
      },
    );
  }

  /// decision : accept, reject ou escalate.
  Future<void> review({
    required String complaintId,
    required String decision,
    required String response,
  }) {
    return _client.rpc(
      'review_complaint',
      params: {
        'p_complaint_id': complaintId,
        'p_decision': decision,
        'p_response': response.trim(),
      },
    );
  }

  Future<void> decide({
    required String complaintId,
    required bool accept,
    required String motive,
  }) {
    return _client.rpc(
      'director_decide_complaint',
      params: {
        'p_complaint_id': complaintId,
        'p_accept': accept,
        'p_motive': motive.trim(),
      },
    );
  }

  /// Lien temporaire (10 minutes) vers un justificatif du bucket privé.
  Future<String> signedUrl(String storagePath) {
    return _client.storage.from(bucket).createSignedUrl(storagePath, 600);
  }

  static String _contentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }
}
