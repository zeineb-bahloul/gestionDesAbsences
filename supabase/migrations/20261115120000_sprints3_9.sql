-- Sprints 3 à 9 : emploi du temps, présences, réclamations, notifications,
-- tableaux de bord, hors ligne et audit.
-- À appliquer après 20261111120000_sprint1_init.sql et 20261113180000_sprint2_admin.sql.

-- ---------------------------------------------------------------------------
-- Correctif sprint 2 : une inscription désactivée retire aussi le groupe actuel.
-- Sans ce correctif, l'étudiant gardait l'accès aux séances de son ancien groupe
-- par students.group_id.
-- ---------------------------------------------------------------------------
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
  elsif tg_op = 'UPDATE' and old.status = 'active' then
    update public.students
    set group_id = (
      select e.group_id from public.enrollments e
      where e.student_id = new.student_id
        and e.status = 'active'
        and e.id <> new.id
      order by e.academic_year desc
      limit 1
    )
    where profile_id = new.student_id
      and group_id = old.group_id;
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Correctif sprint 1 (US-09) : relancer la génération échouait.
-- Le trigger de chevauchement s'exécute avant "on conflict do nothing" : la
-- séance déjà générée était vue comme un chevauchement et toute la génération
-- était annulée. On saute désormais les séances existantes, et une date en
-- conflit avec une autre séance est ignorée au lieu de tout bloquer.
-- ---------------------------------------------------------------------------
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
      if extract(isodow from d)::int = r.day_of_week
         and not exists (
           select 1 from public.sessions s
           where s.timetable_id = r.id and s.session_date = d
         ) then
        begin
          insert into public.sessions (
            timetable_id, session_date, start_time, end_time,
            subject_id, group_id, room_id, teacher_id, status
          ) values (
            r.id, d, r.start_time, r.end_time,
            r.subject_id, r.group_id, r.room_id, r.teacher_id, 'scheduled'
          );
          v_inserted := v_inserted + 1;
        exception
          when raise_exception or unique_violation then
            null;
        end;
      end if;
      d := d + 1;
    end loop;
  end loop;
  return v_inserted;
end;
$$;

-- Désactivation du référentiel (US-06) : on garde l'historique au lieu de supprimer.
alter table public.classes add column if not exists is_active boolean not null default true;
alter table public.groups add column if not exists is_active boolean not null default true;
alter table public.subjects add column if not exists is_active boolean not null default true;
alter table public.rooms add column if not exists is_active boolean not null default true;

-- ---------------------------------------------------------------------------
-- Vues de lecture. security_invoker = true : la RLS de chaque table s'applique
-- avec les droits de l'utilisateur connecté.
-- ---------------------------------------------------------------------------
create or replace view public.session_overview
with (security_invoker = true) as
select
  s.id,
  s.timetable_id,
  s.session_date,
  s.start_time,
  s.end_time,
  s.status,
  s.subject_id,
  sub.name as subject_name,
  sub.color as subject_color,
  s.group_id,
  g.name as group_name,
  g.class_id,
  c.name as class_name,
  s.room_id,
  r.name as room_name,
  s.teacher_id,
  tp.full_name as teacher_name
from public.sessions s
left join public.subjects sub on sub.id = s.subject_id
left join public.groups g on g.id = s.group_id
left join public.classes c on c.id = g.class_id
left join public.rooms r on r.id = s.room_id
left join public.profiles tp on tp.id = s.teacher_id;

create or replace view public.attendance_overview
with (security_invoker = true) as
select
  a.id,
  a.session_id,
  a.student_id,
  a.status,
  a.declared_status,
  a.source,
  a.comment,
  a.validated_at,
  a.created_at,
  a.updated_at,
  s.session_date,
  s.start_time,
  s.end_time,
  s.teacher_id,
  s.group_id,
  s.subject_id,
  sub.name as subject_name,
  sub.color as subject_color,
  g.name as group_name,
  g.class_id,
  c.name as class_name,
  sp.full_name as student_name,
  st.student_number,
  tp.full_name as teacher_name
from public.attendance a
join public.sessions s on s.id = a.session_id
left join public.subjects sub on sub.id = s.subject_id
left join public.groups g on g.id = s.group_id
left join public.classes c on c.id = g.class_id
left join public.profiles sp on sp.id = a.student_id
left join public.students st on st.profile_id = a.student_id
left join public.profiles tp on tp.id = s.teacher_id;

revoke all on public.session_overview from anon, authenticated;
revoke all on public.attendance_overview from anon, authenticated;
grant select on public.session_overview to authenticated;
grant select on public.attendance_overview to authenticated;

-- ---------------------------------------------------------------------------
-- Liste d'appel d'une séance (enseignant de la séance ou directeur).
-- ---------------------------------------------------------------------------
create or replace function public.session_roster(p_session_id uuid)
returns table (
  student_id uuid,
  full_name text,
  student_number text,
  attendance_id uuid,
  status public.attendance_status,
  declared_status public.declared_status,
  source public.attendance_source,
  comment text,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public
as $$
#variable_conflict use_column
declare
  v_group uuid;
  v_teacher uuid;
begin
  select s.group_id, s.teacher_id into v_group, v_teacher
  from public.sessions s
  where s.id = p_session_id;
  if v_group is null then
    raise exception $msg$Seance introuvable$msg$;
  end if;
  if not (public.is_director() or (public.is_teacher() and v_teacher = auth.uid())) then
    raise exception $msg$Cette seance ne vous est pas affectee$msg$;
  end if;

  return query
  select
    e.student_id,
    p.full_name,
    st.student_number,
    a.id,
    a.status,
    a.declared_status,
    a.source,
    a.comment,
    a.updated_at
  from public.enrollments e
  join public.profiles p on p.id = e.student_id
  left join public.students st on st.profile_id = e.student_id
  left join public.attendance a
    on a.session_id = p_session_id and a.student_id = e.student_id
  where e.group_id = v_group
    and e.status = 'active'
  union
  -- Un étudiant qui a quitté le groupe garde sa ligne de présence visible.
  select
    a.student_id,
    p.full_name,
    st.student_number,
    a.id,
    a.status,
    a.declared_status,
    a.source,
    a.comment,
    a.updated_at
  from public.attendance a
  join public.profiles p on p.id = a.student_id
  left join public.students st on st.profile_id = a.student_id
  where a.session_id = p_session_id
  order by 2;
end;
$$;

-- Le directeur annule ou rétablit une séance.
create or replace function public.set_session_status(
  p_session_id uuid,
  p_status public.session_status
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_director() then
    raise exception $msg$Seul le directeur peut modifier une seance$msg$;
  end if;
  update public.sessions set status = p_status where id = p_session_id;
  if not found then
    raise exception $msg$Seance introuvable$msg$;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Pièces jointes des réclamations (US-15). L'étudiant a déjà déposé le fichier
-- dans son dossier du bucket justificatifs ; la fonction enregistre la ligne.
-- ---------------------------------------------------------------------------
create or replace function public.add_complaint_attachment(
  p_complaint_id uuid,
  p_storage_path text,
  p_file_name text
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
begin
  if not public.is_student() then
    raise exception $msg$Seul un etudiant peut joindre un justificatif$msg$;
  end if;
  if not exists (
    select 1 from public.complaints c
    where c.id = p_complaint_id
      and c.student_id = auth.uid()
      and c.status in ('submitted', 'escalated')
  ) then
    raise exception $msg$Reclamation introuvable ou deja traitee$msg$;
  end if;
  if p_storage_path is null
     or split_part(p_storage_path, '/', 1) <> auth.uid()::text then
    raise exception $msg$Le fichier doit etre dans votre dossier$msg$;
  end if;

  insert into public.complaint_attachments (complaint_id, storage_path, file_name)
  values (p_complaint_id, p_storage_path, left(coalesce(nullif(trim(p_file_name), ''), 'justificatif'), 200))
  returning id into v_id;
  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Notifications internes (US-18), écrites par la base uniquement.
-- ---------------------------------------------------------------------------
create or replace function public.push_notification(
  p_user uuid,
  p_type text,
  p_title text,
  p_body text,
  p_payload jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_user is null then
    return;
  end if;
  insert into public.notifications (user_id, type, title, body, payload)
  values (
    p_user,
    p_type,
    left(p_title, 140),
    left(coalesce(nullif(p_body, ''), p_title), 1000),
    coalesce(p_payload, '{}'::jsonb)
  );
end;
$$;

create or replace function public.status_label(p_status public.attendance_status)
returns text
language sql
immutable
as $$
  select case p_status
    when 'pending_validation' then 'en attente'
    when 'present' then 'présent'
    when 'absent' then 'absent'
    when 'late' then 'en retard'
    when 'contested' then 'contesté'
    when 'justified' then 'justifié'
    when 'unjustified' then 'injustifié'
  end
$$;

create or replace function public.notify_attendance_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_session record;
  v_label text;
  v_payload jsonb;
begin
  select s.id, s.session_date, s.start_time, s.teacher_id, coalesce(sub.name, 'Séance') as subject_name
  into v_session
  from public.sessions s
  left join public.subjects sub on sub.id = s.subject_id
  where s.id = new.session_id;

  v_label := v_session.subject_name || ' du ' || to_char(v_session.session_date, 'DD/MM/YYYY')
    || ' à ' || to_char(v_session.start_time, 'HH24:MI');
  v_payload := jsonb_build_object('session_id', new.session_id, 'attendance_id', new.id);

  if tg_op = 'INSERT' then
    if new.source = 'self_declaration' then
      perform public.push_notification(
        v_session.teacher_id, 'new_declaration', 'Nouvelle déclaration',
        coalesce((select full_name from public.profiles where id = new.student_id), 'Un étudiant')
          || ' s''est déclaré ' || coalesce(new.declared_status::text, '') || ' : ' || v_label || '.',
        v_payload);
    elsif new.status = 'absent' then
      perform public.push_notification(
        new.student_id, 'absence_recorded', 'Absence enregistrée',
        'Une absence a été enregistrée pour ' || v_label || '.', v_payload);
    else
      perform public.push_notification(
        new.student_id, 'attendance_validated', 'Présence enregistrée',
        'Statut ' || public.status_label(new.status) || ' pour ' || v_label || '.', v_payload);
    end if;
    return new;
  end if;

  -- Mise à jour
  if new.status = old.status then
    if new.status = 'pending_validation'
       and new.declared_status is distinct from old.declared_status then
      perform public.push_notification(
        v_session.teacher_id, 'new_declaration', 'Déclaration modifiée',
        coalesce((select full_name from public.profiles where id = new.student_id), 'Un étudiant')
          || ' a modifié sa déclaration : ' || v_label || '.',
        v_payload);
    end if;
    return new;
  end if;

  if old.status = 'pending_validation' and new.status in ('present', 'absent', 'late') then
    if new.declared_status::text = new.status::text then
      perform public.push_notification(
        new.student_id, 'attendance_validated', 'Déclaration validée',
        'Votre déclaration (' || public.status_label(new.status) || ') est validée : ' || v_label || '.',
        v_payload);
    else
      perform public.push_notification(
        new.student_id, 'attendance_corrected', 'Déclaration corrigée',
        'Votre déclaration a été corrigée. Nouveau statut : ' || public.status_label(new.status) || ' — ' || v_label || '.',
        v_payload);
    end if;
  elsif old.status in ('present', 'absent', 'late') and new.status in ('present', 'absent', 'late') then
    perform public.push_notification(
      new.student_id,
      case when new.status = 'absent' then 'absence_recorded' else 'attendance_corrected' end,
      'Présence corrigée',
      'Statut modifié de ' || public.status_label(old.status) || ' à ' || public.status_label(new.status)
        || ' : ' || v_label || '.',
      v_payload);
  end if;
  return new;
end;
$$;

create or replace function public.notify_complaint_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_teacher uuid;
  v_label text;
  v_student_name text;
  v_payload jsonb;
  v_director uuid;
begin
  select s.teacher_id,
         coalesce(sub.name, 'Séance') || ' du ' || to_char(s.session_date, 'DD/MM/YYYY')
  into v_teacher, v_label
  from public.attendance a
  join public.sessions s on s.id = a.session_id
  left join public.subjects sub on sub.id = s.subject_id
  where a.id = new.attendance_id;

  select full_name into v_student_name from public.profiles where id = new.student_id;
  v_payload := jsonb_build_object('complaint_id', new.id, 'attendance_id', new.attendance_id);

  if tg_op = 'INSERT' then
    perform public.push_notification(
      v_teacher, 'new_complaint', 'Nouvelle réclamation',
      coalesce(v_student_name, 'Un étudiant') || ' conteste une absence : ' || v_label || '.',
      v_payload);
    return new;
  end if;

  if new.status = old.status then
    return new;
  end if;

  if new.status = 'accepted' then
    perform public.push_notification(
      new.student_id, 'complaint_accepted', 'Réclamation acceptée',
      'Votre absence est justifiée : ' || v_label || '. ' || coalesce(new.teacher_response, ''),
      v_payload);
  elsif new.status = 'rejected' then
    perform public.push_notification(
      new.student_id, 'complaint_rejected', 'Réclamation refusée',
      'Votre absence reste injustifiée : ' || v_label || '. ' || coalesce(new.teacher_response, ''),
      v_payload);
  elsif new.status = 'escalated' then
    for v_director in
      select id from public.profiles where role = 'director' and is_active
    loop
      perform public.push_notification(
        v_director, 'new_complaint', 'Litige transmis',
        'Réclamation de ' || coalesce(v_student_name, 'un étudiant') || ' à trancher : ' || v_label || '.',
        v_payload);
    end loop;
    perform public.push_notification(
      new.student_id, 'new_complaint', 'Réclamation transmise',
      'Votre réclamation a été transmise au directeur : ' || v_label || '.',
      v_payload);
  elsif new.status in ('director_accepted', 'director_rejected') then
    perform public.push_notification(
      new.student_id, 'director_decision', 'Décision du directeur',
      case when new.status = 'director_accepted' then 'Absence justifiée' else 'Absence injustifiée' end
        || ' : ' || v_label || '. ' || coalesce(new.director_decision, ''),
      v_payload);
    perform public.push_notification(
      v_teacher, 'director_decision', 'Décision du directeur',
      'Litige de ' || coalesce(v_student_name, 'un étudiant') || ' tranché : ' || v_label || '.',
      v_payload);
  end if;
  return new;
end;
$$;

create or replace function public.notify_timetable_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.timetable;
  v_subject text;
  v_body text;
  v_student uuid;
  v_days text[] := array['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
begin
  v_row := coalesce(new, old);
  select name into v_subject from public.subjects where id = v_row.subject_id;
  v_body := coalesce(v_subject, 'Un cours') || ' le ' || v_days[v_row.day_of_week]
    || ' de ' || to_char(v_row.start_time, 'HH24:MI') || ' à ' || to_char(v_row.end_time, 'HH24:MI')
    || case
         when tg_op = 'INSERT' then ' a été ajouté.'
         when tg_op = 'DELETE' or (tg_op = 'UPDATE' and not new.is_active) then ' a été retiré.'
         else ' a été modifié.'
       end;

  perform public.push_notification(
    v_row.teacher_id, 'timetable_changed', 'Emploi du temps modifié', v_body,
    jsonb_build_object('timetable_id', v_row.id));
  if tg_op = 'UPDATE' and old.teacher_id is distinct from new.teacher_id then
    perform public.push_notification(
      old.teacher_id, 'timetable_changed', 'Emploi du temps modifié', v_body,
      jsonb_build_object('timetable_id', v_row.id));
  end if;

  for v_student in
    select e.student_id from public.enrollments e
    where e.group_id = v_row.group_id and e.status = 'active'
  loop
    perform public.push_notification(
      v_student, 'timetable_changed', 'Emploi du temps modifié', v_body,
      jsonb_build_object('timetable_id', v_row.id));
  end loop;
  return null;
end;
$$;

drop trigger if exists attendance_notify on public.attendance;
create trigger attendance_notify
  after insert or update on public.attendance
  for each row execute function public.notify_attendance_change();

drop trigger if exists complaints_notify on public.complaints;
create trigger complaints_notify
  after insert or update on public.complaints
  for each row execute function public.notify_complaint_change();

drop trigger if exists timetable_notify on public.timetable;
create trigger timetable_notify
  after insert or update or delete on public.timetable
  for each row execute function public.notify_timetable_change();

-- Le client ne peut que lire et marquer comme lu ; il ne crée jamais de notification.
create or replace function public.mark_all_notifications_read()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  update public.notifications
  set read_at = now()
  where user_id = auth.uid() and read_at is null;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- Realtime : notifications et présences (la RLS s'applique aussi au flux).
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin
      alter publication supabase_realtime add table public.notifications;
    exception when duplicate_object then null;
    end;
    begin
      alter publication supabase_realtime add table public.attendance;
    exception when duplicate_object then null;
    end;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Tableaux de bord (US-19 à US-21). Les chiffres viennent des présences réelles.
-- ---------------------------------------------------------------------------
create or replace function public.student_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_result jsonb;
begin
  if not public.is_student() then
    raise exception $msg$Reserve aux etudiants$msg$;
  end if;

  with counts as (
    select
      count(*) filter (where status = 'present') as present,
      count(*) filter (where status = 'absent') as absent,
      count(*) filter (where status = 'late') as late,
      count(*) filter (where status = 'justified') as justified,
      count(*) filter (where status = 'unjustified') as unjustified,
      count(*) filter (where status = 'contested') as contested,
      count(*) filter (where status = 'pending_validation') as pending
    from public.attendance
    where student_id = auth.uid()
  )
  select jsonb_build_object(
    'sessions', (
      select count(*) from public.sessions s
      where s.status = 'scheduled'
        and s.session_date <= current_date
        and exists (
          select 1 from public.enrollments e
          where e.student_id = auth.uid()
            and e.group_id = s.group_id
            and e.status = 'active'
        )
    ),
    'present', present,
    'absent', absent,
    'late', late,
    'justified', justified,
    'unjustified', unjustified,
    'contested', contested,
    'pending', pending,
    'rate', case
      when present + late + absent + justified + unjustified = 0 then null
      else round(100.0 * (present + late) / (present + late + absent + justified + unjustified), 1)
    end
  )
  into v_result
  from counts;
  return v_result;
end;
$$;

create or replace function public.teacher_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_teacher() then
    raise exception $msg$Reserve aux enseignants$msg$;
  end if;

  return jsonb_build_object(
    'today_sessions', (
      select count(*) from public.sessions
      where teacher_id = auth.uid() and session_date = current_date and status = 'scheduled'
    ),
    'students', (
      select count(distinct e.student_id)
      from public.enrollments e
      join public.teacher_subjects ts on ts.group_id = e.group_id
      where ts.teacher_id = auth.uid() and e.status = 'active'
    ),
    'today_present', (
      select count(*) from public.attendance a
      join public.sessions s on s.id = a.session_id
      where s.teacher_id = auth.uid() and s.session_date = current_date
        and a.status in ('present', 'late')
    ),
    'today_absent', (
      select count(*) from public.attendance a
      join public.sessions s on s.id = a.session_id
      where s.teacher_id = auth.uid() and s.session_date = current_date
        and a.status = 'absent'
    ),
    'pending_validations', (
      select count(*) from public.attendance a
      join public.sessions s on s.id = a.session_id
      where s.teacher_id = auth.uid() and a.status = 'pending_validation'
    ),
    'pending_complaints', (
      select count(*) from public.complaints c
      join public.attendance a on a.id = c.attendance_id
      join public.sessions s on s.id = a.session_id
      where s.teacher_id = auth.uid() and c.status = 'submitted'
    )
  );
end;
$$;

create or replace function public.director_overview(p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_director() then
    raise exception $msg$Reserve au directeur$msg$;
  end if;
  if p_from is null or p_to is null or p_to < p_from then
    raise exception $msg$Periode invalide$msg$;
  end if;

  return jsonb_build_object(
    'students', (select count(*) from public.profiles where role = 'student' and is_active),
    'teachers', (select count(*) from public.profiles where role = 'teacher' and is_active),
    'sessions', (
      select count(*) from public.sessions
      where status = 'scheduled' and session_date between p_from and p_to
    ),
    'by_status', coalesce((
      select jsonb_object_agg(x.status, x.n)
      from (
        select a.status::text as status, count(*) as n
        from public.attendance a
        join public.sessions s on s.id = a.session_id
        where s.session_date between p_from and p_to
        group by a.status
      ) x
    ), '{}'::jsonb),
    'by_subject', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.subject)
      from (
        select
          coalesce(sub.name, '?') as subject,
          coalesce(sub.color, '#1F4B99') as color,
          count(*) filter (where a.status in ('present', 'late')) as present,
          count(*) filter (where a.status in ('absent', 'contested', 'justified', 'unjustified')) as absent
        from public.attendance a
        join public.sessions s on s.id = a.session_id
        left join public.subjects sub on sub.id = s.subject_id
        where s.session_date between p_from and p_to
        group by sub.name, sub.color
      ) x
    ), '[]'::jsonb),
    'open_disputes', (select count(*) from public.complaints where status = 'escalated')
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Droits d'exécution.
-- ---------------------------------------------------------------------------
revoke all on function public.session_roster(uuid) from public, anon;
revoke all on function public.set_session_status(uuid, public.session_status) from public, anon;
revoke all on function public.add_complaint_attachment(uuid, text, text) from public, anon;
revoke all on function public.push_notification(uuid, text, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.mark_all_notifications_read() from public, anon;
revoke all on function public.student_overview() from public, anon;
revoke all on function public.teacher_overview() from public, anon;
revoke all on function public.director_overview(date, date) from public, anon;
revoke all on function public.notify_attendance_change() from public, anon, authenticated;
revoke all on function public.notify_complaint_change() from public, anon, authenticated;
revoke all on function public.notify_timetable_change() from public, anon, authenticated;

grant execute on function public.session_roster(uuid) to authenticated;
grant execute on function public.set_session_status(uuid, public.session_status) to authenticated;
grant execute on function public.add_complaint_attachment(uuid, text, text) to authenticated;
grant execute on function public.mark_all_notifications_read() to authenticated;
grant execute on function public.student_overview() to authenticated;
grant execute on function public.teacher_overview() to authenticated;
grant execute on function public.director_overview(date, date) to authenticated;

-- Les fonctions de changement de statut ne doivent pas être appelables sans session.
revoke all on function public.declare_attendance(uuid, public.declared_status, uuid) from anon;
revoke all on function public.teacher_set_attendance(uuid, uuid, public.attendance_status, text) from anon;
revoke all on function public.submit_complaint(uuid, text) from anon;
revoke all on function public.review_complaint(uuid, text, text) from anon;
revoke all on function public.director_decide_complaint(uuid, boolean, text) from anon;
revoke all on function public.generate_sessions(date, date) from anon;
