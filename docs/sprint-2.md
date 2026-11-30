# Sprint 2 — Administration scolaire

## État

Les écrans d’administration sont reliés aux repositories Supabase : classes, groupes, matières, salles, comptes, inscriptions et affectations enseignants/matières/groupes. Le Provider est fourni au niveau de l’application et les routes sont regroupées sous `/directeur/administration`.

La création d’un compte passe par l’Edge Function `admin-create-user`. La fonction contrôle le JWT, le profil directeur actif et les champs reçus, puis utilise la clé `service_role` uniquement côté serveur. Le rôle est transmis dans `app_metadata`; le déclencheur PostgreSQL crée le profil métier et interdit à un client de changer son rôle. Une inscription initiale facultative rattache un étudiant à son groupe.

## Déploiement Supabase requis

1. Appliquer `supabase/migrations/20261111120000_sprint1_init.sql` si ce n’est pas déjà fait, puis `supabase/migrations/20261113180000_sprint2_admin.sql`.
2. Déployer `supabase/functions/admin-create-user` avec `verify_jwt = true`.
3. Vérifier que le secret `SUPABASE_SERVICE_ROLE_KEY` est configuré dans l’environnement de l’Edge Function. Ne jamais le mettre dans Flutter ni dans `.env`.
4. Se connecter comme directeur et vérifier les opérations de chaque écran. Les rôles étudiant et enseignant ne doivent pas pouvoir ouvrir les routes d’administration ni écrire dans les tables administratives.

## Vérification locale

`flutter analyze lib` vérifie le code de production. Les tests de navigation couvrent l’état de chargement, l’absence de session, la protection des routes par rôle et le profil manquant.

Les données de démonstration de `supabase/seed.sql` sont réservées à un environnement local de démonstration. Les mots de passe indiqués dans le seed ne conviennent pas à la production.
