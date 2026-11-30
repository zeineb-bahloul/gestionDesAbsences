import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/providers/auth_provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final rows = <_ProfileRow>[
      _ProfileRow('Nom', profile.fullName),
      _ProfileRow('Email', profile.email),
      _ProfileRow('Rôle', profile.role.label),
      _ProfileRow('Téléphone', _value(profile.phone)),
      if (profile.role == UserRole.student) ...[
        _ProfileRow('Numéro étudiant', _value(profile.studentNumber)),
        _ProfileRow('Classe', _value(profile.className)),
        _ProfileRow('Groupe', _value(profile.groupName)),
      ],
      if (profile.role == UserRole.teacher)
        _ProfileRow('Matricule', _value(profile.employeeNumber)),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Profil', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              for (var index = 0; index < rows.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                ListTile(
                  title: Text(rows[index].label),
                  subtitle: Text(rows[index].value),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: auth.signOut,
          child: const Text('Se déconnecter'),
        ),
      ],
    );
  }

  static String _value(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? 'Non renseigné' : text;
  }
}

class _ProfileRow {
  const _ProfileRow(this.label, this.value);

  final String label;
  final String value;
}
