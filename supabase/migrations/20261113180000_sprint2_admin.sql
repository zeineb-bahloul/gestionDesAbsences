-- Sprint 2 : rôle posé par le serveur, synchro du groupe, droits du directeur.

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
  if new.is_active = false and new.id = auth.uid() and old.is_active = true then
    raise exception $msg$Vous ne pouvez pas desactiver votre propre compte$msg$;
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

create or replace function public.sync_student_group()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status = 'active' then
    update public.students
    set group_id = new.group_id
    where profile_id = new.student_id;
  end if;
  return new;
end;
$$;

drop trigger if exists enrollments_sync_group on public.enrollments;
create trigger enrollments_sync_group
  after insert or update of group_id, status on public.enrollments
  for each row execute function public.sync_student_group();

drop policy if exists profiles_update_director on public.profiles;
create policy profiles_update_director on public.profiles
  for update to authenticated
  using (public.is_director())
  with check (public.is_director());
