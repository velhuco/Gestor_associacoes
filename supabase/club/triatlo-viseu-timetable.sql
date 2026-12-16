-- Triatlo Viseu weekly timetable (club letter, season 2026/27). Run once per installation, then
-- generate the first two weeks. Idempotent: replaces the slots of these four groups.
-- Weekday is ISO (Monday = 1): Ter = 2, Qui = 4, Sáb = 6.
delete from public.training_slots
 where group_id in (select id from public.groups where name in ('Iniciação 1','Iniciação 2','Formação','Formação Avançada'));
insert into public.training_slots (group_id, weekday, start_time, duration_minutes, segment, location)
select g.id, v.wd, v.t::time, v.mins, v.seg::public.segment, v.loc
  from (values
    ('Iniciação 1',       2, '19:20', 50, 'natacao',  'Piscina do Fontelo'),
    ('Iniciação 1',       4, '18:15', 45, 'corrida',  'Pista de Atletismo'),
    ('Iniciação 1',       6, '10:30', 60, 'ciclismo', 'Fontelo'),
    ('Iniciação 1',       6, '11:45', 50, 'natacao',  'Piscina do Fontelo'),
    ('Iniciação 2',       2, '18:15', 45, 'corrida',  'Pista de Atletismo'),
    ('Iniciação 2',       4, '19:20', 50, 'natacao',  'Piscina do Fontelo'),
    ('Iniciação 2',       6, '08:10', 50, 'natacao',  'Piscina do Fontelo'),
    ('Iniciação 2',       6, '09:15', 60, 'ciclismo', 'Fontelo'),
    ('Formação',          2, '20:10', 50, 'natacao',  'Piscina do Fontelo'),
    ('Formação',          4, '19:15', 60, 'corrida',  'Pista de Atletismo'),
    ('Formação',          6, '10:00', 60, 'ciclismo', 'Fontelo e outros'),
    ('Formação',          6, '11:15', 60, 'natacao',  'Piscina do Fontelo'),
    ('Formação Avançada', 2, '19:15', 60, 'corrida',  'Pista de Atletismo'),
    ('Formação Avançada', 4, '20:10', 50, 'natacao',  'Piscina do Fontelo'),
    ('Formação Avançada', 6, '10:00', 60, 'ciclismo', 'Fontelo e outros'),
    ('Formação Avançada', 6, '11:15', 60, 'natacao',  'Piscina do Fontelo')
  ) v(grp, wd, t, mins, seg, loc)
  join public.groups g on g.name = v.grp;
select public.generate_sessions(current_date, current_date + 14) as sessions_created;
