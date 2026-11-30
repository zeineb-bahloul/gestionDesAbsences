enum UserRole {
  student,
  teacher,
  director;

  static UserRole parse(String value) {
    for (final role in UserRole.values) {
      if (role.name == value) return role;
    }
    throw FormatException('Rôle inconnu : $value');
  }

  String get prefix => switch (this) {
    UserRole.student => '/etudiant',
    UserRole.teacher => '/enseignant',
    UserRole.director => '/directeur',
  };

  String get homePath => prefix;

  String get label => switch (this) {
    UserRole.student => 'Étudiant',
    UserRole.teacher => 'Enseignant',
    UserRole.director => 'Directeur',
  };
}
