-- Sprint 1 : schéma, contraintes, fonctions de statut et RLS.
-- La clé service_role n'est pas utilisée par Flutter.
-- Le rôle d'un compte ne peut pas être choisi par l'utilisateur.

create type public.user_role as enum ('student', 'teacher', 'director');
create type public.attendance_status as enum (
  'pending_validation',
  'present',
  'absent',
  'late',
  'contested',
  'justified',
  'unjustified'
);
create type public.declared_status as enum ('present', 'absent');
create type public.attendance_source as enum ('self_declaration', 'teacher_call');
create type public.complaint_status as enum (
  'submitted',
  'accepted',
  'rejected',
  'escalated',
  'director_accepted',
  'director_rejected'
);
create type public.session_status as enum ('scheduled', 'cancelled');
create type public.enrollment_status as enum ('active', 'inactive');

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role public.user_role not null default 'student',
  full_name text not null,
  email text not null,
  phone text,
  avatar_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_name_length check (char_length(trim(full_name)) between 1 and 120),
  constraint profiles_phone_length check (phone is null or char_length(phone) between 6 and 30)
);

create table public.classes (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  level text not null,
  academic_year text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint classes_name_length check (char_length(trim(name)) between 1 and 80),
  constraint classes_level_length check (char_length(trim(level)) between 1 and 40),
  constraint classes_year_length check (char_length(trim(academic_year)) between 4 and 20),
  constraint classes_name_year_unique unique (name, academic_year)
);

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes (id) on delete restrict,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint groups_name_length check (char_length(trim(name)) between 1 and 40),
  constraint groups_class_name_unique unique (class_id, name)
);

create table public.students (
  profile_id uuid primary key references public.profiles (id) on delete cascade,
  student_number text,
  group_id uuid references public.groups (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint students_number_unique unique (student_number)
);

create table public.teachers (
  profile_id uuid primary key references public.profiles (id) on delete cascade,
  employee_number text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint teachers_number_unique unique (employee_number)
);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text not null,
  color text not null default '#1F4B99',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint subjects_name_length check (char_length(trim(name)) between 1 and 80),
  constraint subjects_code_unique unique (code),
  constraint subjects_color_hex check (color ~ '^#[0-9A-Fa-f]{6}$')
);

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  capacity integer not null,
  building text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint rooms_name_unique unique (name),
  constraint rooms_capacity_positive check (capacity > 0)
);

create table public.enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students (profile_id) on delete restrict,
  group_id uuid not null references public.groups (id) on delete restrict,
  academic_year text not null,
  status public.enrollment_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint enrollments_year_length check (char_length(trim(academic_year)) between 4 and 20),
  constraint enrollments_student_year_unique unique (student_id, academic_year)
);

create table public.teacher_subjects (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.teachers (profile_id) on delete restrict,
  subject_id uuid not null references public.subjects (id) on delete restrict,
  group_id uuid not null references public.groups (id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint teacher_subjects_unique unique (teacher_id, subject_id, group_id)
);

create table public.timetable (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.teachers (profile_id) on delete restrict,
  subject_id uuid not null references public.subjects (id) on delete restrict,
  group_id uuid not null references public.groups (id) on delete restrict,
  room_id uuid not null references public.rooms (id) on delete restrict,
  day_of_week smallint not null,
  start_time time not null,
  end_time time not null,
  academic_year text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint timetable_day_range check (day_of_week between 1 and 7),
  constraint timetable_time_order check (start_time < end_time),
  constraint timetable_year_length check (char_length(trim(academic_year)) between 4 and 20)
);

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  timetable_id uuid references public.timetable (id) on delete restrict,
  session_date date not null,
  start_time time not null,
  end_time time not null,
  subject_id uuid not null references public.subjects (id) on delete restrict,
  group_id uuid not null references public.groups (id) on delete restrict,
  room_id uuid not null references public.rooms (id) on delete restrict,
  teacher_id uuid not null references public.teachers (profile_id) on delete restrict,
  status public.session_status not null default 'scheduled',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sessions_time_order check (start_time < end_time),
  constraint sessions_timetable_date_unique unique (timetable_id, session_date)
);

create table public.attendance (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.sessions (id) on delete restrict,
  student_id uuid not null references public.students (profile_id) on delete restrict,
  status public.attendance_status not null,
  declared_status public.declared_status,
  source public.attendance_source not null,
  comment text,
  declared_by uuid references public.profiles (id),
  validated_by uuid references public.profiles (id),
  validated_at timestamptz,
  client_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint attendance_session_student_unique unique (session_id, student_id),
  constraint attendance_comment_length check (comment is null or char_length(comment) <= 500)
);

create unique index attendance_client_id_unique
  on public.attendance (client_id)
  where client_id is not null;

create table public.complaints (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid not null references public.attendance (id) on delete restrict,
  student_id uuid not null references public.students (profile_id) on delete restrict,
  reason text not null,
  status public.complaint_status not null default 'submitted',
  teacher_response text,
  director_decision text,
  decided_by uuid references public.profiles (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint complaints_reason_length check (char_length(trim(reason)) >= 10)
);

create unique index complaints_one_open
  on public.complaints (attendance_id)
  where status in ('submitted', 'escalated');

create table public.complaint_attachments (
  id uuid primary key default gen_random_uuid(),
  complaint_id uuid not null references public.complaints (id) on delete cascade,
  storage_path text not null,
  file_name text not null,
  created_at timestamptz not null default now(),
  constraint complaint_attachments_path_unique unique (storage_path),
  constraint complaint_attachments_name_length check (char_length(file_name) between 1 and 200)
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  type text not null,
  title text not null,
  body text not null,
  payload jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  constraint notifications_type_known check (type in (
    'new_declaration',
    'attendance_validated',
    'attendance_corrected',
    'absence_recorded',
    'new_complaint',
    'complaint_accepted',
    'complaint_rejected',
    'director_decision',
    'timetable_changed'
  )),
  constraint notifications_title_length check (char_length(title) between 1 and 140),
  constraint notifications_body_length check (char_length(body) between 1 and 1000)
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.profiles (id),
  action text not null,
  table_name text not null,
  record_id text not null,
  old_data jsonb,
  new_data jsonb,
  created_at timestamptz not null default now(),
  constraint audit_logs_action_known check (action in ('insert', 'update', 'delete'))
);

create index students_group_id_idx on public.students (group_id);
create index groups_class_id_idx on public.groups (class_id);
create index enrollments_group_id_idx on public.enrollments (group_id);
create index teacher_subjects_teacher_idx on public.teacher_subjects (teacher_id);
create index teacher_subjects_group_idx on public.teacher_subjects (group_id);
create index timetable_teacher_idx on public.timetable (teacher_id);
create index timetable_group_idx on public.timetable (group_id);
create index timetable_day_idx on public.timetable (day_of_week);
create index sessions_date_idx on public.sessions (session_date);
create index sessions_teacher_idx on public.sessions (teacher_id);
create index sessions_group_idx on public.sessions (group_id);
create index attendance_student_status_idx on public.attendance (student_id, status);
create index attendance_session_idx on public.attendance (session_id);
create index complaints_student_idx on public.complaints (student_id);
create index complaints_status_idx on public.complaints (status);
create index notifications_user_read_idx on public.notifications (user_id, read_at);
create index audit_logs_created_idx on public.audit_logs (created_at desc);
create index audit_logs_record_idx on public.audit_logs (table_name, record_id);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.write_audit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_id text;
begin
  if tg_op = 'DELETE' then
    v_old := to_jsonb(old);
    v_id := coalesce(v_old->>'id', v_old->>'profile_id');
  elsif tg_op = 'UPDATE' then
    v_old := to_jsonb(old);
    v_new := to_jsonb(new);
    v_id := coalesce(v_new->>'id', v_new->>'profile_id');
  else
    v_new := to_jsonb(new);
    v_id := coalesce(v_new->>'id', v_new->>'profile_id');
  end if;

  insert into public.audit_logs (actor_id, action, table_name, record_id, old_data, new_data)
  values (auth.uid(), lower(tg_op), tg_table_name, coalesce(v_id, ''), v_old, v_new);
  return coalesce(new, old);
end;
$$;

create or replace function public.protect_profile()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_allowed boolean := coalesce(current_setting('app.allow_role_change', true), '') = 'on';
begin
  if tg_op = 'INSERT' then
    if new.role is distinct from 'student' and not v_allowed then
      raise exception $msg$Creation de role interdite$msg$;
    end if;
    return new;
  end if;

  if new.id is distinct from old.id then
    raise exception $msg$Identifiant immutable$msg$;
  end if;
  if new.role is distinct from old.role and not v_allowed then
    raise exception $msg$Changement de role interdit$msg$;
  end if;
  if new.is_active is distinct from old.is_active and not v_allowed and not public.is_director() then
    raise exception $msg$Modification du statut du compte interdite$msg$;
  end if;
  if new.email is distinct from old.email
     and coalesce(auth.role(), '') is distinct from 'service_role'
     and not v_allowed then
    new.email := old.email;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create or replace function public.enforce_attendance_transition()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    if new.source = 'self_declaration' and new.status <> 'pending_validation' then
      raise exception $msg$Une auto-declaration reste en attente de validation$msg$;
    end if;
    if new.source = 'teacher_call' and new.status not in ('present', 'absent', 'late') then
      raise exception $msg$Appel enseignant invalide$msg$;
    end if;
    return new;
  end if;

  if new.status = old.status then
    return new;
  end if;
  if old.status = 'pending_validation' and new.status in ('present', 'absent', 'late') then
    return new;
  end if;
  if old.status in ('present', 'absent', 'late') and new.status in ('present', 'absent', 'late') then
    return new;
  end if;
  if old.status = 'absent' and new.status = 'contested' then
    return new;
  end if;
  if old.status = 'contested' and new.status in ('justified', 'unjustified') then
    return new;
  end if;
  raise exception $msg$Transition de presence interdite$msg$;
end;
$$;

create or replace function public.enforce_complaint_transition()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'submitted' then
      raise exception $msg$Une reclamation commence au statut soumis$msg$;
    end if;
    return new;
  end if;
  if new.status = old.status then
    return new;
  end if;
  if old.status = 'submitted' and new.status in ('accepted', 'rejected', 'escalated') then
    return new;
  end if;
  if old.status = 'escalated' and new.status in ('director_accepted', 'director_rejected') then
    return new;
  end if;
  raise exception $msg$Transition de reclamation interdite$msg$;
end;
$$;

create or replace function public.protect_notification()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.user_id is distinct from old.user_id
     or new.type is distinct from old.type
     or new.title is distinct from old.title
     or new.body is distinct from old.body
     or new.payload is distinct from old.payload
     or new.created_at is distinct from old.created_at
     or new.id is distinct from old.id then
    raise exception $msg$Seul le marquage comme lu est autorise$msg$;
  end if;
  if old.read_at is not null and new.read_at is distinct from old.read_at then
    raise exception $msg$Notification deja lue$msg$;
  end if;
  return new;
end;
$$;

create or replace function public.prevent_timetable_overlap()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.start_time >= new.end_time then
    raise exception $msg$L'heure de fin doit etre apres l'heure de debut$msg$;
  end if;
  if not exists (
    select 1 from public.teacher_subjects ts
    where ts.teacher_id = new.teacher_id
      and ts.subject_id = new.subject_id
      and ts.group_id = new.group_id
  ) then
    raise exception $msg$Cet enseignant n'est pas affecte a cette matiere pour ce groupe$msg$;
  end if;
  if new.is_active and exists (
    select 1 from public.timetable t
    where t.id <> new.id
      and t.is_active
      and t.academic_year = new.academic_year
      and t.day_of_week = new.day_of_week
      and t.start_time < new.end_time
      and new.start_time < t.end_time
      and (t.room_id = new.room_id or t.teacher_id = new.teacher_id or t.group_id = new.group_id)
  ) then
    raise exception $msg$Ce creneau chevauche une salle, un enseignant ou un groupe$msg$;
  end if;
  return new;
end;
$$;

create or replace function public.prevent_session_overlap()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.start_time >= new.end_time then
    raise exception $msg$L'heure de fin doit etre apres l'heure de debut$msg$;
  end if;
  if new.status <> 'cancelled' and exists (
    select 1 from public.sessions s
    where s.id <> new.id
      and s.status <> 'cancelled'
      and s.session_date = new.session_date
      and s.start_time < new.end_time
      and new.start_time < s.end_time
      and (s.room_id = new.room_id or s.teacher_id = new.teacher_id or s.group_id = new.group_id)
  ) then
    raise exception $msg$Cette seance chevauche une autre seance$msg$;
  end if;
  return new;
end;
$$;

create or replace function public.enforce_complaint_owner()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_student uuid;
begin
  select student_id into v_student from public.attendance where id = new.attendance_id;
  if v_student is null or v_student <> new.student_id then
    raise exception $msg$La reclamation ne correspond pas a l'etudiant$msg$;
  end if;
  return new;
end;
$$;

create trigger profiles_protect
  before insert or update on public.profiles
  for each row execute function public.protect_profile();

create trigger profiles_audit
  after insert or update or delete on public.profiles
  for each row execute function public.write_audit();

do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'classes', 'groups', 'students', 'teachers', 'subjects', 'rooms',
    'enrollments', 'teacher_subjects', 'timetable', 'sessions',
    'attendance', 'complaints'
  ]
  loop
    execute format(
      'create trigger %I_touch before update on public.%I for each row execute function public.touch_updated_at()',
      v_table, v_table
    );
    execute format(
      'create trigger %I_audit after insert or update or delete on public.%I for each row execute function public.write_audit()',
      v_table, v_table
    );
  end loop;
end;
$$;

create trigger attendance_transition
  before insert or update on public.attendance
  for each row execute function public.enforce_attendance_transition();

create trigger complaints_transition
  before insert or update on public.complaints
  for each row execute function public.enforce_complaint_transition();

create trigger complaints_owner
  before insert or update of attendance_id, student_id on public.complaints
  for each row execute function public.enforce_complaint_owner();

create trigger notifications_protect
  before update on public.notifications
  for each row execute function public.protect_notification();

create trigger timetable_overlap
  before insert or update on public.timetable
  for each row execute function public.prevent_timetable_overlap();

create trigger sessions_overlap
  before insert or update on public.sessions
  for each row execute function public.prevent_session_overlap();

create or replace function public.current_role()
returns public.user_role
language sql
stable
security definer
set search_path = public
as $$
  select role from public.profiles
  where id = auth.uid() and is_active = true
$$;

create or replace function public.is_director()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_role() = 'director', false)
$$;

create or replace function public.is_teacher()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_role() = 'teacher', false)
$$;

create or replace function public.is_student()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_role() = 'student', false)
$$;

create or replace function public.can_read_group(p_group uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_director()
    or exists (
      select 1 from public.enrollments e
      where e.group_id = p_group
        and e.student_id = auth.uid()
        and e.status = 'active'
    )
    or exists (
      select 1 from public.students s
      where s.profile_id = auth.uid() and s.group_id = p_group
    )
    or exists (
      select 1 from public.teacher_subjects ts
      where ts.group_id = p_group and ts.teacher_id = auth.uid()
    )
$$;

create or replace function public.can_read_class(p_class uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_director()
    or exists (
      select 1 from public.groups g
      where g.class_id = p_class and public.can_read_group(g.id)
    )
$$;

create or replace function public.can_read_subject(p_subject uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_director()
    or exists (
      select 1 from public.teacher_subjects ts
      where ts.subject_id = p_subject
        and (ts.teacher_id = auth.uid() or public.can_read_group(ts.group_id))
    )
$$;

create or replace function public.can_read_room(p_room uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_director()
    or exists (
      select 1 from public.timetable t
      where t.room_id = p_room
        and (t.teacher_id = auth.uid() or public.can_read_group(t.group_id))
    )
$$;

create or replace function public.can_read_student(p_student uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_student = auth.uid()
    or public.is_director()
    or exists (
      select 1 from public.enrollments e
      join public.teacher_subjects ts on ts.group_id = e.group_id
      where e.student_id = p_student
        and e.status = 'active'
        and ts.teacher_id = auth.uid()
    )
$$;

create or replace function public.can_read_teacher(p_teacher uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_teacher = auth.uid()
    or public.is_director()
    or exists (
      select 1 from public.timetable t
      join public.enrollments e on e.group_id = t.group_id
      where t.teacher_id = p_teacher
        and e.student_id = auth.uid()
        and e.status = 'active'
    )
$$;

create or replace function public.teacher_can_read_storage_folder(p_folder text)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if p_folder is null or p_folder !~* '^[0-9a-f-]{36}$' then
    return false;
  end if;
  return public.can_read_student(p_folder::uuid) and public.is_teacher();
end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role public.user_role;
  v_name text;
  v_role_text text := nullif(trim(new.raw_app_meta_data->>'role'), '');
begin
  -- Le rôle vient de app_metadata, que seul le serveur peut écrire.
  if v_role_text is null then
    return new;
  end if;

  begin
    v_role := v_role_text::public.user_role;
  exception
    when invalid_text_representation then
      return new;
  end;

  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'Utilisateur'
  );

  perform set_config('app.allow_role_change', 'on', true);

  insert into public.profiles (id, role, full_name, email)
  values (new.id, v_role, v_name, coalesce(new.email, ''));

  if v_role = 'student' then
    insert into public.students (profile_id, student_number)
    values (new.id, nullif(trim(new.raw_app_meta_data->>'student_number'), ''));
  elsif v_role = 'teacher' then
    insert into public.teachers (profile_id, employee_number)
    values (new.id, nullif(trim(new.raw_app_meta_data->>'employee_number'), ''));
  end if;

  return new;
end;
$$;

create or replace function public.sync_profile_email()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform set_config('app.allow_role_change', 'on', true);
  update public.profiles
  set email = coalesce(new.email, email)
  where id = new.id;
  return new;
end;
$$;

create or replace function public.admin_set_role(
  p_user_id uuid,
  p_role public.user_role
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_jwt_role text := coalesce(auth.jwt()->>'role', '');
begin
  if v_jwt_role is distinct from 'service_role' then
    if auth.jwt() is not null or session_user not in ('postgres', 'supabase_admin') then
      raise exception $msg$Operation reservee a l'administration du serveur$msg$;
    end if;
  end if;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception $msg$Profil introuvable$msg$;
  end if;
  if p_role is distinct from 'student' and exists (
    select 1 from public.enrollments where student_id = p_user_id
  ) then
    raise exception $msg$Retirez les inscriptions avant de changer ce role$msg$;
  end if;
  if p_role is distinct from 'teacher' and exists (
    select 1 from public.teacher_subjects where teacher_id = p_user_id
  ) then
    raise exception $msg$Retirez les affectations avant de changer ce role$msg$;
  end if;

  perform set_config('app.allow_role_change', 'on', true);
  update public.profiles set role = p_role where id = p_user_id;

  if p_role = 'student' then
    delete from public.teachers where profile_id = p_user_id;
    insert into public.students (profile_id) values (p_user_id)
    on conflict (profile_id) do nothing;
  elsif p_role = 'teacher' then
    delete from public.students where profile_id = p_user_id;
    insert into public.teachers (profile_id) values (p_user_id)
    on conflict (profile_id) do nothing;
  else
    delete from public.teachers where profile_id = p_user_id;
    delete from public.students where profile_id = p_user_id;
  end if;
end;
$$;

create or replace function public.declare_attendance(
  p_session_id uuid,
  p_declared public.declared_status,
  p_client_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_group uuid;
  v_id uuid;
begin
  if auth.uid() is null or not public.is_student() then
    raise exception $msg$Seul un etudiant peut declarer sa presence$msg$;
  end if;

  select group_id into v_group
  from public.sessions
  where id = p_session_id and status = 'scheduled';
  if v_group is null then
    raise exception $msg$Seance introuvable$msg$;
  end if;
  if not exists (
    select 1 from public.enrollments e
    where e.student_id = auth.uid()
      and e.group_id = v_group
      and e.status = 'active'
  ) then
    raise exception $msg$Cette seance ne vous concerne pas$msg$;
  end if;

  insert into public.attendance (
    session_id, student_id, status, declared_status, source, declared_by, client_id
  ) values (
    p_session_id, auth.uid(), 'pending_validation', p_declared, 'self_declaration', auth.uid(), p_client_id
  )
  on conflict on constraint attendance_session_student_unique do update
    set declared_status = excluded.declared_status,
        client_id = coalesce(public.attendance.client_id, excluded.client_id)
    where public.attendance.status = 'pending_validation'
      and public.attendance.source = 'self_declaration'
  returning id into v_id;

  if not found then
    raise exception $msg$Cette declaration ne peut plus etre modifiee$msg$;
  end if;
  return v_id;
exception
  when unique_violation then
    raise exception $msg$Cette declaration a deja ete envoyee$msg$;
end;
$$;

create or replace function public.teacher_set_attendance(
  p_session_id uuid,
  p_student_id uuid,
  p_status public.attendance_status,
  p_comment text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_comment text := nullif(trim(coalesce(p_comment, '')), '');
begin
  if not public.is_teacher() then
    raise exception $msg$Seul un enseignant peut faire l'appel$msg$;
  end if;
  if p_status not in ('present', 'absent', 'late') then
    raise exception $msg$Statut d'appel invalide$msg$;
  end if;
  if not exists (
    select 1 from public.sessions s
    where s.id = p_session_id
      and s.teacher_id = auth.uid()
      and s.status = 'scheduled'
  ) then
    raise exception $msg$Cette seance ne vous est pas affectee$msg$;
  end if;
  if not exists (
    select 1 from public.sessions s
    join public.enrollments e on e.group_id = s.group_id
    where s.id = p_session_id
      and e.student_id = p_student_id
      and e.status = 'active'
  ) then
    raise exception $msg$Cet etudiant n'est pas inscrit a cette seance$msg$;
  end if;

  insert into public.attendance (
    session_id, student_id, status, source, comment, validated_by, validated_at
  ) values (
    p_session_id, p_student_id, p_status, 'teacher_call', v_comment, auth.uid(), now()
  )
  on conflict on constraint attendance_session_student_unique do update
    set status = excluded.status,
        comment = excluded.comment,
        validated_by = excluded.validated_by,
        validated_at = excluded.validated_at
    where public.attendance.status in ('pending_validation', 'present', 'absent', 'late')
  returning id into v_id;

  if not found then
    raise exception $msg$Ce statut ne peut plus etre modifie par l'appel$msg$;
  end if;
  return v_id;
end;
$$;

create or replace function public.submit_complaint(
  p_attendance_id uuid,
  p_reason text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status public.attendance_status;
  v_id uuid;
begin
  if not public.is_student() then
    raise exception $msg$Seul un etudiant peut deposer une reclamation$msg$;
  end if;
  if char_length(trim(coalesce(p_reason, ''))) < 10 then
    raise exception $msg$La justification doit contenir au moins 10 caracteres$msg$;
  end if;

  select status into v_status
  from public.attendance
  where id = p_attendance_id and student_id = auth.uid();
  if v_status is null then
    raise exception $msg$Absence introuvable$msg$;
  end if;
  if v_status <> 'absent' then
    raise exception $msg$Seule une absence peut etre contestee$msg$;
  end if;

  insert into public.complaints (attendance_id, student_id, reason)
  values (p_attendance_id, auth.uid(), trim(p_reason))
  returning id into v_id;

  update public.attendance set status = 'contested' where id = p_attendance_id;
  return v_id;
exception
  when unique_violation then
    raise exception $msg$Une reclamation est deja ouverte pour cette absence$msg$;
end;
$$;

create or replace function public.review_complaint(
  p_complaint_id uuid,
  p_decision text,
  p_response text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status public.complaint_status;
  v_attendance uuid;
  v_teacher uuid;
begin
  if p_decision not in ('accept', 'reject', 'escalate') then
    raise exception $msg$Decision inconnue$msg$;
  end if;
  if char_length(trim(coalesce(p_response, ''))) < 5 then
    raise exception $msg$La reponse doit contenir au moins 5 caracteres$msg$;
  end if;
  if not public.is_teacher() then
    raise exception $msg$Seul l'enseignant de la seance peut traiter cette reclamation$msg$;
  end if;

  select c.status, c.attendance_id, s.teacher_id
  into v_status, v_attendance, v_teacher
  from public.complaints c
  join public.attendance a on a.id = c.attendance_id
  join public.sessions s on s.id = a.session_id
  where c.id = p_complaint_id;

  if v_attendance is null or v_teacher is distinct from auth.uid() then
    raise exception $msg$Cette reclamation ne concerne pas vos seances$msg$;
  end if;
  if v_status <> 'submitted' then
    raise exception $msg$Cette reclamation a deja ete traitee$msg$;
  end if;

  if p_decision = 'accept' then
    update public.complaints
    set status = 'accepted', teacher_response = trim(p_response), decided_by = auth.uid()
    where id = p_complaint_id;
    update public.attendance set status = 'justified' where id = v_attendance;
  elsif p_decision = 'reject' then
    update public.complaints
    set status = 'rejected', teacher_response = trim(p_response), decided_by = auth.uid()
    where id = p_complaint_id;
    update public.attendance set status = 'unjustified' where id = v_attendance;
  else
    update public.complaints
    set status = 'escalated', teacher_response = trim(p_response), decided_by = auth.uid()
    where id = p_complaint_id;
  end if;
end;
$$;

create or replace function public.director_decide_complaint(
  p_complaint_id uuid,
  p_accept boolean,
  p_motive text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_status public.complaint_status;
  v_attendance uuid;
begin
  if not public.is_director() then
    raise exception $msg$Seul le directeur peut trancher un litige$msg$;
  end if;
  if char_length(trim(coalesce(p_motive, ''))) < 5 then
    raise exception $msg$Le motif doit contenir au moins 5 caracteres$msg$;
  end if;

  select status, attendance_id into v_status, v_attendance
  from public.complaints
  where id = p_complaint_id;
  if v_attendance is null then
    raise exception $msg$Reclamation introuvable$msg$;
  end if;
  if v_status <> 'escalated' then
    raise exception $msg$Cette reclamation n'est pas un litige$msg$;
  end if;

  update public.complaints
  set status = case when p_accept then 'director_accepted'::public.complaint_status else 'director_rejected'::public.complaint_status end,
      director_decision = trim(p_motive),
      decided_by = auth.uid()
  where id = p_complaint_id;

  update public.attendance
  set status = case when p_accept then 'justified'::public.attendance_status else 'unjustified'::public.attendance_status end
  where id = v_attendance;
end;
$$;

create or replace function public.generate_sessions(p_from date, p_to date)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  d date;
  v_inserted integer := 0;
  v_count integer := 0;
begin
  if not public.is_director() then
    raise exception $msg$Seul le directeur peut generer les seances$msg$;
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to > p_from + 370 then
    raise exception $msg$Periode invalide$msg$;
  end if;

  for r in select * from public.timetable where is_active loop
    d := p_from;
    while d <= p_to loop
      if extract(isodow from d)::int = r.day_of_week then
        insert into public.sessions (
          timetable_id, session_date, start_time, end_time,
          subject_id, group_id, room_id, teacher_id, status
        ) values (
          r.id, d, r.start_time, r.end_time,
          r.subject_id, r.group_id, r.room_id, r.teacher_id, 'scheduled'
        )
        on conflict on constraint sessions_timetable_date_unique do nothing;
        get diagnostics v_count = row_count;
        v_inserted := v_inserted + v_count;
      end if;
      d := d + 1;
    end loop;
  end loop;
  return v_inserted;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create trigger on_auth_user_email_updated
  after update of email on auth.users
  for each row
  when (new.email is distinct from old.email)
  execute function public.sync_profile_email();

alter table public.profiles enable row level security;
alter table public.students enable row level security;
alter table public.teachers enable row level security;
alter table public.classes enable row level security;
alter table public.groups enable row level security;
alter table public.subjects enable row level security;
alter table public.rooms enable row level security;
alter table public.enrollments enable row level security;
alter table public.teacher_subjects enable row level security;
alter table public.timetable enable row level security;
alter table public.sessions enable row level security;
alter table public.attendance enable row level security;
alter table public.complaints enable row level security;
alter table public.complaint_attachments enable row level security;
alter table public.notifications enable row level security;
alter table public.audit_logs enable row level security;

create policy profiles_select on public.profiles
  for select to authenticated
  using (
    id = auth.uid()
    or public.is_director()
    or (role = 'student' and public.can_read_student(id))
    or (role = 'teacher' and public.can_read_teacher(id))
  );

create policy profiles_update_self on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

create policy students_select on public.students
  for select to authenticated
  using (public.can_read_student(profile_id));

create policy teachers_select on public.teachers
  for select to authenticated
  using (public.can_read_teacher(profile_id));

create policy classes_select on public.classes
  for select to authenticated
  using (public.can_read_class(id));
create policy classes_insert on public.classes
  for insert to authenticated
  with check (public.is_director());
create policy classes_update on public.classes
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy classes_delete on public.classes
  for delete to authenticated
  using (public.is_director());

create policy groups_select on public.groups
  for select to authenticated
  using (public.can_read_group(id));
create policy groups_insert on public.groups
  for insert to authenticated
  with check (public.is_director());
create policy groups_update on public.groups
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy groups_delete on public.groups
  for delete to authenticated
  using (public.is_director());

create policy subjects_select on public.subjects
  for select to authenticated
  using (public.can_read_subject(id));
create policy subjects_insert on public.subjects
  for insert to authenticated
  with check (public.is_director());
create policy subjects_update on public.subjects
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy subjects_delete on public.subjects
  for delete to authenticated
  using (public.is_director());

create policy rooms_select on public.rooms
  for select to authenticated
  using (public.can_read_room(id));
create policy rooms_insert on public.rooms
  for insert to authenticated
  with check (public.is_director());
create policy rooms_update on public.rooms
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy rooms_delete on public.rooms
  for delete to authenticated
  using (public.is_director());

create policy enrollments_select on public.enrollments
  for select to authenticated
  using (
    student_id = auth.uid()
    or public.is_director()
    or public.can_read_group(group_id)
  );
create policy enrollments_insert on public.enrollments
  for insert to authenticated
  with check (public.is_director());
create policy enrollments_update on public.enrollments
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy enrollments_delete on public.enrollments
  for delete to authenticated
  using (public.is_director());

create policy teacher_subjects_select on public.teacher_subjects
  for select to authenticated
  using (
    teacher_id = auth.uid()
    or public.is_director()
    or public.can_read_group(group_id)
  );
create policy teacher_subjects_insert on public.teacher_subjects
  for insert to authenticated
  with check (public.is_director());
create policy teacher_subjects_update on public.teacher_subjects
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy teacher_subjects_delete on public.teacher_subjects
  for delete to authenticated
  using (public.is_director());

create policy timetable_select on public.timetable
  for select to authenticated
  using (
    teacher_id = auth.uid()
    or public.is_director()
    or public.can_read_group(group_id)
  );
create policy timetable_insert on public.timetable
  for insert to authenticated
  with check (public.is_director());
create policy timetable_update on public.timetable
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy timetable_delete on public.timetable
  for delete to authenticated
  using (public.is_director());

create policy sessions_select on public.sessions
  for select to authenticated
  using (
    teacher_id = auth.uid()
    or public.is_director()
    or public.can_read_group(group_id)
  );
create policy sessions_insert on public.sessions
  for insert to authenticated
  with check (public.is_director());
create policy sessions_update on public.sessions
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
create policy sessions_delete on public.sessions
  for delete to authenticated
  using (public.is_director());

create policy attendance_select on public.attendance
  for select to authenticated
  using (
    student_id = auth.uid()
    or public.is_director()
    or exists (
      select 1 from public.sessions s
      where s.id = attendance.session_id and s.teacher_id = auth.uid()
    )
  );

create policy complaints_select on public.complaints
  for select to authenticated
  using (
    student_id = auth.uid()
    or public.is_director()
    or exists (
      select 1
      from public.attendance a
      join public.sessions s on s.id = a.session_id
      where a.id = complaints.attendance_id and s.teacher_id = auth.uid()
    )
  );

create policy complaint_attachments_select on public.complaint_attachments
  for select to authenticated
  using (
    exists (
      select 1 from public.complaints c
      where c.id = complaint_attachments.complaint_id
        and (
          c.student_id = auth.uid()
          or public.is_director()
          or exists (
            select 1
            from public.attendance a
            join public.sessions s on s.id = a.session_id
            where a.id = c.attendance_id and s.teacher_id = auth.uid()
          )
        )
    )
  );

create policy notifications_select on public.notifications
  for select to authenticated
  using (user_id = auth.uid());
create policy notifications_update on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy audit_logs_select on public.audit_logs
  for select to authenticated
  using (public.is_director());

revoke all on table public.profiles from anon, authenticated;
revoke all on table public.students from anon, authenticated;
revoke all on table public.teachers from anon, authenticated;
revoke all on table public.classes from anon, authenticated;
revoke all on table public.groups from anon, authenticated;
revoke all on table public.subjects from anon, authenticated;
revoke all on table public.rooms from anon, authenticated;
revoke all on table public.enrollments from anon, authenticated;
revoke all on table public.teacher_subjects from anon, authenticated;
revoke all on table public.timetable from anon, authenticated;
revoke all on table public.sessions from anon, authenticated;
revoke all on table public.attendance from anon, authenticated;
revoke all on table public.complaints from anon, authenticated;
revoke all on table public.complaint_attachments from anon, authenticated;
revoke all on table public.notifications from anon, authenticated;
revoke all on table public.audit_logs from anon, authenticated;

grant select, update on table public.profiles to authenticated;
grant select on table public.students to authenticated;
grant select on table public.teachers to authenticated;
grant select, insert, update, delete on table public.classes to authenticated;
grant select, insert, update, delete on table public.groups to authenticated;
grant select, insert, update, delete on table public.subjects to authenticated;
grant select, insert, update, delete on table public.rooms to authenticated;
grant select, insert, update, delete on table public.enrollments to authenticated;
grant select, insert, update, delete on table public.teacher_subjects to authenticated;
grant select, insert, update, delete on table public.timetable to authenticated;
grant select, insert, update, delete on table public.sessions to authenticated;
grant select on table public.attendance to authenticated;
grant select on table public.complaints to authenticated;
grant select on table public.complaint_attachments to authenticated;
grant select, update on table public.notifications to authenticated;
grant select on table public.audit_logs to authenticated;

revoke all on function public.admin_set_role(uuid, public.user_role) from public, anon, authenticated;
grant execute on function public.admin_set_role(uuid, public.user_role) to service_role;

revoke all on function public.declare_attendance(uuid, public.declared_status, uuid) from public;
revoke all on function public.teacher_set_attendance(uuid, uuid, public.attendance_status, text) from public;
revoke all on function public.submit_complaint(uuid, text) from public;
revoke all on function public.review_complaint(uuid, text, text) from public;
revoke all on function public.director_decide_complaint(uuid, boolean, text) from public;
revoke all on function public.generate_sessions(date, date) from public;

grant execute on function public.declare_attendance(uuid, public.declared_status, uuid) to authenticated;
grant execute on function public.teacher_set_attendance(uuid, uuid, public.attendance_status, text) to authenticated;
grant execute on function public.submit_complaint(uuid, text) to authenticated;
grant execute on function public.review_complaint(uuid, text, text) to authenticated;
grant execute on function public.director_decide_complaint(uuid, boolean, text) to authenticated;
grant execute on function public.generate_sessions(date, date) to authenticated;

grant execute on function public.current_role() to authenticated;
grant execute on function public.is_director() to authenticated;
grant execute on function public.is_teacher() to authenticated;
grant execute on function public.is_student() to authenticated;
grant execute on function public.can_read_group(uuid) to authenticated;
grant execute on function public.can_read_class(uuid) to authenticated;
grant execute on function public.can_read_subject(uuid) to authenticated;
grant execute on function public.can_read_room(uuid) to authenticated;
grant execute on function public.can_read_student(uuid) to authenticated;
grant execute on function public.can_read_teacher(uuid) to authenticated;
grant execute on function public.teacher_can_read_storage_folder(text) to authenticated;

insert into storage.buckets (id, name, public)
values ('justificatifs', 'justificatifs', false)
on conflict (id) do nothing;

create policy justificatifs_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'justificatifs'
    and public.is_student()
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy justificatifs_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'justificatifs'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_director()
      or public.teacher_can_read_storage_folder((storage.foldername(name))[1])
    )
  );
