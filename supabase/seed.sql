-- Comptes et établissement de démonstration.
-- Mot de passe de chaque compte : Demo1234!
-- À exécuter après les migrations, avec un rôle qui peut écrire dans auth.users
-- (supabase db reset en local, ou le rôle postgres).

create extension if not exists pgcrypto with schema extensions;

insert into auth.users (
  instance_id,
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at,
  confirmation_token,
  email_change,
  email_change_token_new,
  recovery_token
)
select
  '00000000-0000-0000-0000-000000000000',
  accounts.id,
  'authenticated',
  'authenticated',
  accounts.email,
  extensions.crypt('Demo1234!', extensions.gen_salt('bf')),
  now(),
  accounts.app_meta,
  accounts.user_meta,
  now(),
  now(),
  '',
  '',
  '',
  ''
from (
  values
    (
      'cccccccc-cccc-cccc-cccc-ccccccccccc1'::uuid,
      'directeur@ecole.test',
      '{"provider":"email","providers":["email"],"role":"director"}'::jsonb,
      '{"full_name":"Directeur Démo"}'::jsonb
    ),
    (
      'cccccccc-cccc-cccc-cccc-ccccccccccc2'::uuid,
      'enseignant@ecole.test',
      '{"provider":"email","providers":["email"],"role":"teacher","employee_number":"ENS001"}'::jsonb,
      '{"full_name":"Enseignant Démo"}'::jsonb
    ),
    (
      'cccccccc-cccc-cccc-cccc-ccccccccccc3'::uuid,
      'etudiant@ecole.test',
      '{"provider":"email","providers":["email"],"role":"student","student_number":"E2026001"}'::jsonb,
      '{"full_name":"Étudiante Démo"}'::jsonb
    )
) as accounts(id, email, app_meta, user_meta)
where not exists (
  select 1 from auth.users existing where existing.email = accounts.email
);

insert into auth.identities (
  id,
  user_id,
  identity_data,
  provider,
  provider_id,
  last_sign_in_at,
  created_at,
  updated_at
)
select
  users.id,
  users.id,
  jsonb_build_object('sub', users.id::text, 'email', users.email),
  'email',
  users.id::text,
  now(),
  now(),
  now()
from auth.users users
where users.email in (
  'directeur@ecole.test',
  'enseignant@ecole.test',
  'etudiant@ecole.test'
)
and not exists (
  select 1 from auth.identities identities
  where identities.user_id = users.id and identities.provider = 'email'
);

insert into public.classes (id, name, level, academic_year)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1', 'Terminale', 'Secondaire', '2026-2027')
on conflict (id) do nothing;

insert into public.groups (id, class_id, name)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
  'Groupe A'
)
on conflict (id) do nothing;

insert into public.subjects (id, name, code, color)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3',
  'Mathématiques',
  'MATH',
  '#1F4B99'
)
on conflict (id) do nothing;

insert into public.rooms (id, name, capacity, building)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',
  'Salle 12',
  30,
  'Bâtiment A'
)
on conflict (id) do nothing;

insert into public.enrollments (id, student_id, group_id, academic_year, status)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb5',
  'cccccccc-cccc-cccc-cccc-ccccccccccc3',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
  '2026-2027',
  'active'
)
on conflict (id) do nothing;

insert into public.teacher_subjects (id, teacher_id, subject_id, group_id)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb6',
  'cccccccc-cccc-cccc-cccc-ccccccccccc2',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2'
)
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Sprints 3 à 9 : deuxième matière, emploi du temps, séances et présences.
-- ---------------------------------------------------------------------------
insert into public.subjects (id, name, code, color)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb7', 'Physique', 'PHYS', '#2E7D32')
on conflict (id) do nothing;

insert into public.teacher_subjects (id, teacher_id, subject_id, group_id)
values (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb8',
  'cccccccc-cccc-cccc-cccc-ccccccccccc2',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb7',
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2'
)
on conflict (id) do nothing;

insert into public.timetable (
  id, teacher_id, subject_id, group_id, room_id,
  day_of_week, start_time, end_time, academic_year
)
values
  (
    'dddddddd-dddd-dddd-dddd-ddddddddddd1',
    'cccccccc-cccc-cccc-cccc-ccccccccccc2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',
    1, '08:30', '10:00', '2026-2027'
  ),
  (
    'dddddddd-dddd-dddd-dddd-ddddddddddd2',
    'cccccccc-cccc-cccc-cccc-ccccccccccc2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb7',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',
    3, '10:15', '11:45', '2026-2027'
  ),
  (
    'dddddddd-dddd-dddd-dddd-ddddddddddd3',
    'cccccccc-cccc-cccc-cccc-ccccccccccc2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',
    5, '14:00', '15:30', '2026-2027'
  )
on conflict (id) do nothing;

-- Séances de l'année scolaire (même logique que public.generate_sessions,
-- qui exige une session directeur).
insert into public.sessions (
  timetable_id, session_date, start_time, end_time,
  subject_id, group_id, room_id, teacher_id, status
)
select t.id, d::date, t.start_time, t.end_time,
       t.subject_id, t.group_id, t.room_id, t.teacher_id, 'scheduled'
from public.timetable t
cross join generate_series(date '2026-09-14', date '2027-06-30', interval '1 day') d
where t.is_active
  and extract(isodow from d)::int = t.day_of_week
on conflict on constraint sessions_timetable_date_unique do nothing;

-- Historique de démonstration : appels déjà faits sur les séances passées.
insert into public.attendance (session_id, student_id, status, source, validated_by, validated_at)
select s.id,
       'cccccccc-cccc-cccc-cccc-ccccccccccc3',
       (array['present', 'present', 'present', 'late', 'absent', 'present'])[1 + (row_number() over (order by s.session_date) % 6)::int]::public.attendance_status,
       'teacher_call',
       s.teacher_id,
       (s.session_date + s.end_time)::timestamptz
from public.sessions s
where s.group_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2'
  and s.session_date < current_date - 1
on conflict on constraint attendance_session_student_unique do nothing;

-- Les notifications créées par le seed ne sont pas utiles en démonstration.
update public.notifications set read_at = now() where read_at is null;
