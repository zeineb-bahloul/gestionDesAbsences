-- Tests de sécurité des rôles (à lancer avec psql après migrations + seed).
-- Tout se passe dans une transaction annulée à la fin : la base n'est pas modifiée.
--   psql "<url de connexion>" -f supabase/tests/roles_test.sql
-- Chaque ligne « attendu : erreur » doit afficher une ERROR : c'est le refus attendu.
\set ON_ERROR_STOP 0
\set ON_ERROR_ROLLBACK on
begin;
\set D 'cccccccc-cccc-cccc-cccc-ccccccccccc1'
\set T 'cccccccc-cccc-cccc-cccc-ccccccccccc2'
\set S 'cccccccc-cccc-cccc-cccc-ccccccccccc3'
-- future session
select id as sid from sessions where session_date >= current_date order by session_date limit 1 \gset
select id as pid from sessions where session_date < current_date - 1 and exists(select 1 from attendance a where a.session_id=sessions.id and a.status='absent') limit 1 \gset
select id as aid from attendance where session_id = :'pid' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'S', false);
select set_config('request.jwt.claim.role', 'authenticated', false);
\echo '--- ÉTUDIANT'
select count(*) as my_sessions from session_overview;
select count(*) as my_att from attendance_overview;
select declare_attendance(:'sid', 'present', '11111111-1111-1111-1111-111111111111') is not null as declared;
select declare_attendance(:'sid', 'present', '11111111-1111-1111-1111-111111111111') is not null as replay_ok;
select status, declared_status from attendance where session_id = :'sid';
\echo 'attendu : erreur (un étudiant ne fait pas l appel)'
select teacher_set_attendance(:'sid', :'S', 'present');
\echo 'attendu : erreur (update direct de la présence)'
update attendance set status='present' where session_id=:'sid';
\echo 'attendu : erreur (changement de rôle)'
update profiles set role='director' where id=:'S';
select student_overview();
select submit_complaint(:'aid', 'J''etais malade ce jour la, certificat joint.') is not null as complained;
select id as cid from complaints limit 1 \gset
select add_complaint_attachment(:'cid', :'S' || '/x/certif.pdf', 'certif.pdf') is not null as attached;
\echo 'attendu : erreur (fichier hors de son dossier)'
select add_complaint_attachment(:'cid', :'T' || '/x/certif.pdf', 'certif.pdf');
\echo 'attendu : erreur (liste de présence interdite à un étudiant)'
select * from session_roster(:'sid');
select count(*) audit_visible from audit_logs;
select count(*) other_profiles from profiles where id <> :'S';
\echo '--- ENSEIGNANT'
select set_config('request.jwt.claim.sub', :'T', false);
select full_name, status, declared_status from session_roster(:'sid');
select teacher_set_attendance(:'sid', :'S', 'late', 'Arrivé 10 min après') is not null as validated;
select status, comment from attendance where session_id = :'sid';
select teacher_overview();
select review_complaint(:'cid', 'escalate', 'Je transmets au directeur') ;
\echo 'attendu : erreur (le professeur ne tranche pas un litige)'
select director_decide_complaint(:'cid', true, 'ok ok ok');
select count(*) audit_visible from audit_logs;
\echo '--- ÉTUDIANT : rejeu après décision du professeur (attendu : conflit)'
select set_config('request.jwt.claim.sub', :'S', false);
select declare_attendance(:'sid', 'absent', '22222222-2222-2222-2222-222222222222');
\echo '--- DIRECTEUR'
select set_config('request.jwt.claim.sub', :'D', false);
select director_decide_complaint(:'cid', true, 'Certificat valable');
select a.status, c.status from attendance a join complaints c on c.attendance_id=a.id where c.id=:'cid';
select director_overview(current_date - 120, current_date);
select generate_sessions(current_date, current_date + 14) as new_sessions;
select generate_sessions(current_date, current_date + 14) as again;
select set_session_status(:'sid', 'cancelled');
select count(*) audit_visible from audit_logs;
\echo 'attendu : erreur (chevauchement de créneau)'
insert into timetable (teacher_id, subject_id, group_id, room_id, day_of_week, start_time, end_time, academic_year)
 values (:'T','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',1,'09:00','11:00','2026-2027');
update classes set is_active=false where name='Terminale';
\echo '--- notifications'
select set_config('request.jwt.claim.sub', :'S', false);
select type, title, body from notifications where read_at is null order by created_at;
select mark_all_notifications_read();

reset role;
rollback;
