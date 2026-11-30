# Suivi des sprints

## Sprints 1 et 2 — revue et corrections

| Problème | Effet | Correction |
|---|---|---|
| `generate_sessions` relancée sur une période déjà générée | Le trigger de chevauchement s'exécutait avant `on conflict do nothing` : erreur « Cette seance chevauche une autre seance », aucune séance créée. US-09 non respectée. | Nouvelle version dans la migration 3 : séances existantes ignorées, date en conflit ignorée au lieu de tout annuler. Vérifié : 1ᵉʳ appel 5 séances, 2ᵉ appel 0. |
| `sync_student_group` | Une inscription désactivée laissait `students.group_id` : l'étudiant voyait encore les séances de l'ancien groupe. | Le groupe actuel est retiré, ou remplacé par une autre inscription active. Vérifié : 0 séance visible après désinscription. |
| `AuthProvider` | À chaque rafraîchissement du jeton (environ toutes les heures), le profil était rechargé : le routeur renvoyait vers l'écran de chargement puis l'accueil, et l'écran ouvert était perdu. | Pas de rechargement si le même utilisateur a déjà son profil. |
| Démarrage sans réseau | Le profil ne se chargeait pas : l'utilisateur arrivait sur « compte incomplet ». | `CachedProfileRepository` garde une copie locale du profil. |
| US-02 | Les trois rôles avaient le même menu (Accueil, Profil). | Menu propre à chaque rôle (barre du bas, tiroir, rail sur grand écran). |
| US-06 | Le directeur pouvait supprimer, mais pas désactiver. | Colonne `is_active` sur classes, groupes, matières et salles, avec un interrupteur dans chaque liste. |
| Écrans d'administration | Pas de bouton retour (les écrans sont ouverts dans le shell). | Bouton retour dans la barre du haut quand la pile le permet. |
| Dialogues d'administration | L'erreur d'une opération précédente restait affichée à l'ouverture d'un dialogue. Le dialogue d'inscription ne disait rien si un champ manquait. | Erreur effacée à l'ouverture ; message « Remplissez tous les champs ». |
| Année scolaire écrite en dur (`2026-2027`) | Fausse dès septembre 2027. | `Dates.academicYear()` la calcule. |
| Pièces jointes | La table `complaint_attachments` n'avait aucun droit d'écriture : impossible de joindre un justificatif. | Fonction `add_complaint_attachment` qui vérifie la réclamation et le dossier Storage. |
| Fonctions de statut | Exécutables par le rôle `anon` (rejetées ensuite, mais sans raison de l'être). | `revoke … from anon`. |

## Sprints 3 à 9 — livrés

| Sprint | Stories | Contenu |
|---|---|---|
| 3. Emploi du temps | US-08 à US-10 | Créneaux (dialogue, refus des chevauchements), génération des séances par période, calendrier jour / semaine pour les trois rôles, couleur par matière, annulation d'une séance. |
| 4. Présences | US-11 à US-14 | Auto-déclaration (`pending_validation`), appel enseignant présent / retard / absent, commentaire, validation et correction, « Tout valider », historique étudiant avec filtre « En attente ». |
| 5. Réclamations | US-15 à US-17 | Dépôt depuis une absence, justificatif PDF / image (bucket privé, lien signé de 10 min), accepter / refuser / transmettre avec motif obligatoire, décision du directeur. |
| 6. Notifications | US-18 | Neuf événements écrits par des triggers PostgreSQL, liste, lu / non lu, compteur, mise à jour par Realtime. |
| 7. Tableaux de bord | US-19 à US-22 | Chiffres calculés par PostgreSQL (`student_overview`, `teacher_overview`, `director_overview`), graphiques fl_chart, supervision filtrée avec export CSV. |
| 8. Hors ligne | US-23 à US-26 | Cache SQLite de lecture, file d'opérations avec `client_id` unique, rejeu au retour du réseau, conflits datés, indicateur de synchro. |
| 9. Clôture | US-27, US-28 | Écran d'audit (directeur seul), seed complet, tests de rôles, guides. |

## Tests

### Base de données (exécutés)

Les trois migrations et le seed ont été appliqués sur PostgreSQL 16, avec une imitation minimale des schémas `auth` et `storage` de Supabase. `supabase/tests/roles_test.sql` joue chaque rôle (jeton simulé) dans une transaction annulée. Les 8 refus attendus ont bien lieu :

- un étudiant ne peut pas faire l'appel, ni modifier directement une présence, ni changer son rôle, ni lire une liste d'appel, ni joindre un fichier hors de son dossier ;
- un enseignant ne peut pas trancher un litige ;
- un créneau qui chevauche est refusé ;
- le rejeu d'une déclaration après la décision de l'enseignant est refusé (conflit).

Les parcours valides passent aussi : rejeu idempotent, validation avec retard et commentaire, réclamation, transmission, décision du directeur (`justified`), notifications créées, audit visible par le directeur seul (0 ligne pour l'étudiant et l'enseignant).

### Application Flutter (à lancer sur le poste)

```bash
flutter pub get
flutter analyze
flutter test
```

`test/models_test.dart` couvre les statuts, les dates, la lecture des vues et des relations imbriquées, l'audit et la navigation par rôle. `test/waiting_room_widget_test.dart` couvre les redirections.

### Parcours manuel conseillé (avec le seed)

1. Étudiant : ouvrir la séance du jour → « Je suis présent » → statut *En attente*.
2. Enseignant : même séance → la déclaration apparaît → choisir *Retard* → l'étudiant reçoit « Déclaration corrigée ».
3. Étudiant : historique → toucher une absence → motif et PDF → envoyer.
4. Enseignant : Réclamations → *Transmettre au directeur*.
5. Directeur : Litiges → ouvrir le justificatif → *Justifier* → la présence passe à *Justifié*. Audit → Présences : l'ancienne et la nouvelle valeur sont visibles.
6. Hors ligne : mode avion côté étudiant → déclarer → indicateur « En attente ». L'enseignant fait l'appel entre-temps. Réseau rétabli → message de conflit avec les deux versions datées.
