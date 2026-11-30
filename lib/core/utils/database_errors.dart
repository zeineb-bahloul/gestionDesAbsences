import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workshop2/core/services/connectivity_service.dart';

String mapDatabaseError(Object error) {
  if (error is OfflineException) return error.toString();
  if (isNetworkError(error)) {
    return 'Connexion impossible. Vérifiez le réseau, puis réessayez.';
  }
  final raw = switch (error) {
    StorageException(:final message) => message,
    PostgrestException(:final message) => message,
    FunctionException(:final details) => _functionDetails(details),
    _ => error.toString(),
  };
  final text = raw.toLowerCase();
  if (text.contains('chevauche')) {
    return 'Ce créneau chevauche un autre cours (salle, enseignant ou groupe).';
  }
  if (text.contains('duplicate') || text.contains('unique')) {
    return 'Cet élément existe déjà.';
  }
  if (text.contains('foreign key') || text.contains('still referenced')) {
    return 'Cet élément est encore utilisé. Retirez les liens avant de le supprimer.';
  }
  if (text.contains('row-level security') || text.contains('42501')) {
    return 'Vous n\'avez pas le droit d\'effectuer cette action.';
  }
  if (text.contains('already registered') ||
      text.contains('already been registered')) {
    return 'Un compte existe déjà avec cet email.';
  }
  final cleaned = raw.trim();
  if (cleaned.isEmpty || cleaned.toLowerCase().contains('postgrestexception')) {
    return 'L\'opération a échoué. Réessayez.';
  }
  return cleaned;
}

String _functionDetails(Object? details) {
  if (details is Map && details['error'] is String) {
    return details['error'] as String;
  }
  if (details is String && details.isNotEmpty) return details;
  return 'La création du compte a échoué.';
}
