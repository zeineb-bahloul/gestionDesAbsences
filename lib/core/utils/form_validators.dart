String? requiredText(
  String? value, {
  required String label,
  int min = 1,
  int max = 80,
}) {
  final text = value?.trim() ?? '';
  if (text.length < min) {
    return min == 1
        ? 'Saisissez $label.'
        : '$label doit contenir au moins $min caractères.';
  }
  if (text.length > max) {
    return '$label doit contenir au plus $max caractères.';
  }
  return null;
}

String? emailText(String? value) {
  final email = value?.trim() ?? '';
  if (!email.contains('@') || !email.contains('.')) {
    return 'Saisissez un email valide.';
  }
  return null;
}

String? passwordText(String? value) {
  if ((value ?? '').length < 6) {
    return 'Le mot de passe doit contenir au moins 6 caractères.';
  }
  return null;
}

String? capacityText(String? value) {
  final number = int.tryParse(value?.trim() ?? '');
  if (number == null || number <= 0) {
    return 'Indiquez une capacité supérieure à 0.';
  }
  return null;
}
