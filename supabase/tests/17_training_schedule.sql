begin;
select plan(16);
select test_helpers.make_fixture();

select has_table('public', 'training_slots', 'weekly timetable table exists');
select has_column('public', 'sessions', 'slot_id', 'sessions remember the slot they came from');
select has_column('public', 'sessions', 'cancelled', 'sessions can be cancelled');

-- G1: Tuesday 19:20 swim 50 min, Saturday 10:30 bike 60 min
insert into training_slots (group_id, weekday, start_time, duration_minutes, segment, location) values
  (test_helpers.fx('g1'), 2, '19:20', 50, 'natacao', 'Piscina do Fontelo'),
  (test_helpers.fx('g1'), 6, '10:30', 60, 'ciclismo', 'Fontelo');
-- an inactive slot generates nothing
insert into training_slots (group_id, weekday, start_time, duration_minutes, segment, active) values
  (test_helpers.fx('g2'), 4, '18:00', 60, 'corrida', false);

select throws_ok($$insert into training_slots (group_id, weekday, start_time, duration_minutes) values (test_helpers.fx('g1'), 8, '10:00', 60)$$,
  '23514', null, 'weekday must be 1..7 (ISO, Monday = 1)');

-- 2027-01-04 is a Monday: two weeks → 2 Tuesdays + 2 Saturdays
select is(generate_sessions('2027-01-04', '2027-01-17'), 4, 'two weeks of sessions created');
select is(generate_sessions('2027-01-04', '2027-01-17'), 0, 'running again creates no duplicates');
select is((select starts_at from sessions where group_id = test_helpers.fx('g1') and segment = 'natacao' order by starts_at limit 1),
  '2027-01-05 19:20:00+00'::timestamptz, 'Lisbon local time (winter, UTC+0)');
select is((select location from sessions where group_id = test_helpers.fx('g1') and segment = 'ciclismo' limit 1),
  'Fontelo', 'location copied from the slot');
select is(generate_sessions('2027-07-05', '2027-07-06'), 1, 'summer week');
select is((select starts_at from sessions where starts_at::date = '2027-07-06'),
  '2027-07-06 18:20:00+00'::timestamptz, 'Lisbon local time (summer, UTC+1)');

-- slot validity window
update training_slots set valid_to = '2027-01-31' where weekday = 6;
select is(generate_sessions('2027-02-01', '2027-02-07'), 1, 'slot past valid_to generates nothing');

-- a cancelled session is not recreated
update sessions set cancelled = true where starts_at = '2027-01-05 19:20:00+00';
delete from sessions where starts_at = '2027-01-12 19:20:00+00';
select is(generate_sessions('2027-01-04', '2027-01-17'), 1, 'deleted session is recreated, cancelled one kept as cancelled');
select is((select cancelled from sessions where starts_at = '2027-01-05 19:20:00+00'), true, 'cancellation survives regeneration');

-- RLS: by_group mode, coach of G2 cannot change G1 timetable; anyone staff can read
select test_helpers.set_mode('by_group');
select test_helpers.login_as(test_helpers.fx('c2'));
select is((select count(*)::int from training_slots), 3, 'staff read every timetable');
select throws_ok(format($$insert into training_slots (group_id, weekday, start_time, duration_minutes) values (%L, 1, '10:00', 60)$$, test_helpers.fx('g1')),
  '42501', null, 'other group coach cannot add a slot');
reset role;
select test_helpers.logout();
select throws_ok($$select generate_sessions('2027-01-04', '2027-01-10')$$, '42501', null, 'anon cannot generate sessions');

select * from finish();
rollback;
