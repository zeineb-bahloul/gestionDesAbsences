# Guide d'utilisation

Après la connexion, chaque compte arrive dans l'espace de son rôle. Un utilisateur ne peut pas ouvrir l'espace d'un autre rôle, même en tapant l'adresse : il est renvoyé vers son accueil.

En haut de chaque écran :

- l'**indicateur de synchro** (nuage) : à jour, en attente, synchronisation ou conflit. Un appui ouvre la file des actions faites hors ligne ;
- la **cloche** : notifications, avec le nombre de messages non lus ;
- la **déconnexion**.

Sans réseau, un bandeau l'indique et les écrans affichent les données déjà chargées.

## Directeur

1. **Administration** : classes, groupes, matières, salles. On peut ajouter, modifier ou désactiver (interrupteur) chaque élément. Un élément encore utilisé ne peut pas être supprimé : il faut le désactiver.
2. **Comptes** : créer un étudiant (avec un groupe initial si besoin) ou un enseignant. Le rôle est posé par le serveur (Edge Function).
3. **Inscriptions** : inscrire un étudiant dans un groupe pour une année scolaire.
4. **Affectations** : affecter un enseignant à une matière et un groupe. C'est obligatoire avant de créer un créneau.
5. **Administration → Emploi du temps** : ajouter un créneau (cours, salle, jour, horaires). Un chevauchement de salle, d'enseignant ou de groupe est refusé. Le bouton en haut à droite **génère les séances** d'une période. Relancer la génération sur la même période ne crée pas de doublon.
6. **Calendrier** : toutes les séances. Dans le détail d'une séance : la liste d'appel en lecture seule, et le bouton *Annuler la séance* (ou *Rétablir*).
7. **Supervision** : toutes les présences, filtrées par période, classe, étudiant, enseignant, matière et statut. Le bouton de copie met le résultat en CSV dans le presse-papiers.
8. **Litiges** : réclamations transmises par les enseignants. Ouvrir le justificatif, puis *Justifier* ou *Rejeter*, avec un motif obligatoire. Le statut de la présence suit la décision.
9. **Audit** : chaque modification, avec l'auteur, la date, l'ancienne et la nouvelle valeur. Seul le directeur y a accès.
10. **Accueil** : totaux, taux global, répartition des statuts et graphique par matière, sur 7 jours, 30 jours, 90 jours ou 12 mois.

## Enseignant

1. **Accueil** : séances du jour, étudiants suivis, présents et absents du jour, déclarations à valider, réclamations en attente.
2. **Séances** : calendrier de ses séances (vue jour ou semaine). Ouvrir une séance pour faire l'appel :
   - choisir **Présent**, **Retard** ou **Absent** pour chaque étudiant. Le retard est un statut à part ;
   - une déclaration d'étudiant apparaît comme « Déclaré : présent » avec le statut *En attente*. Il suffit de choisir le statut pour la valider ou la corriger ;
   - **Tout valider** : les déclarations en attente prennent le statut déclaré, et les étudiants sans ligne sont marqués présents ;
   - l'icône de bulle ajoute un commentaire visible par l'étudiant.
   Chaque correction garde l'ancienne valeur dans l'audit.
3. **Réclamations** : pour chaque absence contestée de ses séances, *Accepter* (absence justifiée), *Refuser* (absence injustifiée) ou *Transmettre au directeur*. Le motif est obligatoire.

## Étudiant

1. **Accueil** : séances passées, présences, absences, retards, taux d'assiduité et dernières notifications.
2. **Emploi du temps** : séances de son groupe, vue jour ou semaine, couleur par matière.
3. Dans une séance (à partir du jour du cours) : **Je suis présent** ou **Je suis absent**. Le statut officiel devient *En attente* : ce n'est pas une présence validée tant que l'enseignant n'a pas confirmé.
4. **Présences** : statut de chaque séance passée, filtre *En attente*. Toucher une absence pour la contester : saisir le motif (10 caractères au moins) et joindre un PDF ou une image si besoin.
5. **Réclamations** : suivi et réponses. Un justificatif peut encore être ajouté tant que la réclamation est ouverte.

## Hors ligne

- L'emploi du temps, les présences, les réclamations et les notifications déjà consultés restent lisibles sans réseau.
- Une déclaration faite hors ligne part dans la file locale, avec un identifiant unique. Au retour du réseau, elle est envoyée une seule fois. Tant que le serveur n'a pas répondu, elle reste « en attente d'envoi » et n'est jamais affichée comme validée.
- Si l'enseignant a déjà tranché entre-temps, sa décision reste. L'étudiant voit un message de conflit qui montre les deux versions datées : sa déclaration et la décision enregistrée.
- Une réclamation peut être saisie hors ligne, mais sans fichier : le justificatif exige le réseau.
