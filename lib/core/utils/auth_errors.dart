String mapAuthError(Object error) {
  final text = error.toString().toLowerCase();
  if (text.contains('invalid login') || text.contains('invalid_credentials')) {
    return 'Email ou mot de passe incorrect.';
  }
  if (text.contains('email not confirmed')) {
    return 'Confirmez votre adresse email avant de vous connecter.';
  }
  if (text.contains('network') ||
      text.contains('socket') ||
      text.contains('failed host lookup') ||
      text.contains('connection')) {
    return 'Connexion impossible. Vérifiez le réseau, puis réessayez.';
  }
  return 'La connexion a échoué. Réessayez.';
}

String mapProfileError(Object error) {
  final text = error.toString();
  if (text.contains('PGRST205') ||
      text.contains('42P01') ||
      text.contains('does not exist') ||
      text.contains('schema cache')) {
    return 'La base n\'est pas initialisée. Exécutez la migration du sprint 1 dans Supabase.';
  }
  if (text.contains('JWT') || text.contains('401')) {
    return 'Session expirée. Reconnectez-vous.';
  }
  return 'Impossible de charger le profil.';
}
