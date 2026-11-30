# Installation

L'application Flutter parle uniquement à Supabase (Auth, PostgreSQL, Realtime, Storage). Il n'y a pas d'autre serveur.

## 1. Prérequis

- Flutter récent (Dart 3.13 ou plus) : `flutter --version`
- Un projet Supabase (gratuit) : https://supabase.com
- La CLI Supabase pour déployer l'Edge Function : `npm i -g supabase` (ou `scoop install supabase` sous Windows)

## 2. Base de données

Dans le tableau de bord Supabase, **SQL Editor**, exécuter dans cet ordre :

1. `supabase/migrations/20261111120000_sprint1_init.sql`
2. `supabase/migrations/20261113180000_sprint2_admin.sql`
3. `supabase/migrations/20261115120000_sprints3_9.sql`
4. (facultatif, démo) `supabase/seed.sql`

Avec la CLI, c'est équivalent à :

```bash
supabase link --project-ref <ref-du-projet>
supabase db push
psql "<url de connexion>" -f supabase/seed.sql   # données de démo
```

La migration 3 :

- crée les vues `session_overview` et `attendance_overview`, avec `security_invoker`, donc la RLS s'applique ;
- crée les fonctions `session_roster`, `student_overview`, `teacher_overview`, `director_overview`, `add_complaint_attachment`, `mark_all_notifications_read` et `set_session_status` ;
- crée les triggers qui écrivent les notifications ;
- ajoute `notifications` et `attendance` à la publication Realtime ;
- corrige `generate_sessions` (relancer la génération échouait) et `sync_student_group` (une inscription désactivée gardait l'accès au groupe).

Le bucket privé `justificatifs` et ses règles sont créés par la migration du sprint 1.

## 3. Edge Function de création de comptes

```bash
supabase functions deploy admin-create-user
```

`SUPABASE_URL`, `SUPABASE_ANON_KEY` et `SUPABASE_SERVICE_ROLE_KEY` sont fournis automatiquement aux Edge Functions. **La clé service_role ne doit jamais être mise dans Flutter ni dans `.env`.**

## 4. Premier directeur

Sans le seed, créer le premier directeur à la main :

1. **Authentication → Users → Add user** : email et mot de passe, cocher *Auto confirm*.
2. Dans le SQL Editor :

```sql
update auth.users
set raw_app_meta_data = raw_app_meta_data || '{"role":"director"}'
where email = 'directeur@exemple.tn';

-- Le trigger ne crée le profil qu'à l'insertion : on le crée ici.
do $$
begin
  perform set_config('app.allow_role_change', 'on', true);
  insert into public.profiles (id, role, full_name, email)
  select id, 'director', 'Directeur', email from auth.users
  where email = 'directeur@exemple.tn'
  on conflict (id) do nothing;
end;
$$;
```

Les comptes suivants (étudiants, enseignants) se créent ensuite depuis l'application, par l'Edge Function.

## 5. Application Flutter

```bash
cp .env.example .env        # puis renseigner SUPABASE_URL et SUPABASE_ANON_KEY
flutter pub get
flutter analyze
flutter test
flutter run                 # Android ou iOS de préférence
```

`SUPABASE_ANON_KEY` est la clé *publishable* / *anon* (Project Settings → API).

### Plateformes

- **Android / iOS** : cible principale. Le mode hors ligne utilise SQLite (`sqflite`).
- **Windows / Web** : l'application fonctionne, mais SQLite n'y est pas disponible. Le cache et la file restent alors en mémoire pendant la session.

## 6. Comptes de démonstration (seed)

| Rôle | Email | Mot de passe |
|---|---|---|
| Directeur | directeur@ecole.test | Demo1234! |
| Enseignant | enseignant@ecole.test | Demo1234! |
| Étudiant | etudiant@ecole.test | Demo1234! |

Le seed crée une classe, un groupe, deux matières, une salle, trois créneaux par semaine, les séances de l'année 2026-2027 et un historique de présences. Ces mots de passe sont réservés à la démonstration.
