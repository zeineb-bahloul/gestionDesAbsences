import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const sections = [
      _AdminSection(
        'Classes',
        'Créer les classes de l\'établissement',
        '/directeur/administration/classes',
        Icons.school_outlined,
      ),
      _AdminSection(
        'Groupes',
        'Rattacher un groupe à une classe',
        '/directeur/administration/groupes',
        Icons.groups_outlined,
      ),
      _AdminSection(
        'Matières',
        'Définir les matières et leur couleur',
        '/directeur/administration/matieres',
        Icons.menu_book_outlined,
      ),
      _AdminSection(
        'Salles',
        'Enregistrer les salles et leur capacité',
        '/directeur/administration/salles',
        Icons.meeting_room_outlined,
      ),
      _AdminSection(
        'Comptes',
        'Créer un étudiant ou un enseignant',
        '/directeur/administration/comptes',
        Icons.person_add_outlined,
      ),
      _AdminSection(
        'Emploi du temps',
        'Poser les créneaux et générer les séances',
        '/directeur/administration/emploi-du-temps',
        Icons.calendar_view_week_outlined,
      ),
      _AdminSection(
        'Inscriptions',
        'Inscrire un étudiant dans un groupe',
        '/directeur/administration/inscriptions',
        Icons.how_to_reg_outlined,
      ),
      _AdminSection(
        'Affectations',
        'Affecter un enseignant à une matière',
        '/directeur/administration/affectations',
        Icons.assignment_ind_outlined,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Administration',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Ces données sont enregistrées dans Supabase. Un enseignant ou un étudiant ne peut pas les modifier.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        for (final section in sections) ...[
          Card(
            child: ListTile(
              leading: Icon(section.icon),
              title: Text(section.title),
              subtitle: Text(section.subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(section.path),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _AdminSection {
  const _AdminSection(this.title, this.subtitle, this.path, this.icon);

  final String title;
  final String subtitle;
  final String path;
  final IconData icon;
}
