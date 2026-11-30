# Assiduité — gestion des présences

Application Flutter (Android / iOS) de gestion des présences et des absences pour un établissement scolaire, avec trois espaces : étudiant, enseignant, directeur. Le seul back-end est Supabase (Auth, PostgreSQL, Realtime, Storage, une Edge Function).

## Fonctionnalités

- Connexion, routage par rôle, profil.
- Administration : classes, groupes, matières, salles, comptes, inscriptions, affectations.
- Emploi du temps hebdomadaire, génération des séances datées, calendrier jour / semaine.
- Auto-déclaration de l'étudiant (en attente de validation), appel de l'enseignant (présent / retard / absent), validation et correction.
- Réclamations avec justificatif, traitement par l'enseignant, litiges tranchés par le directeur.
- Notifications internes en temps réel.
- Tableaux de bord avec graphiques, supervision filtrée, journal d'audit.
- Mode hors ligne : cache SQLite, file de synchronisation idempotente, gestion des conflits.

Les changements de statut passent par des fonctions PostgreSQL : la base refuse une transition interdite, même si l'interface est contournée. La RLS est activée sur toutes les tables.

## Démarrage

Voir [docs/installation.md](docs/installation.md), puis [docs/utilisation.md](docs/utilisation.md). Le suivi des sprints et des tests est dans [docs/sprints.md](docs/sprints.md).

```bash
cp .env.example .env   # SUPABASE_URL et SUPABASE_ANON_KEY
flutter pub get
flutter run
```

## Structure

```
lib/
  core/        config, router, services (connectivité, SQLite, synchro), theme, utils
  models/      objets métier
  repositories/ accès Supabase (+ cache local)
  providers/   état des écrans (Provider)
  features/    écrans par espace
  widgets/     composants partagés
supabase/
  migrations/  schéma, RLS, fonctions, triggers
  functions/admin-create-user/
  seed.sql     établissement de démonstration
  tests/roles_test.sql
docs/
```
