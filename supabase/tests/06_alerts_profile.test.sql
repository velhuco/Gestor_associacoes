begin;
select plan(10);
select test_helpers.make_fixture();
update athletes set licence_expiry = current_date - 1, medical_exam_expiry = current_date + 30 where id = test_helpers.fx('a1');
update athletes set licence_expiry = current_date + 31, medical_exam_expiry = current_date - 5, status = 'inactive' where id = test_helpers.fx('a2');

select test_helpers.login_as(test_helpers.fx('c1'));
select results_eq(format($$select kind, state from v_expiry_alerts where athlete_id=%L order by kind$$, test_helpers.fx('a1')),
  $$values ('licence'::text, 'expired'::text), ('medical'::text, 'expiring'::text)$$, 'expired licence and medical due in 30 days');
select is((select count(*) from v_expiry_alerts where athlete_id=test_helpers.fx('a2')), 0::bigint, 'inactive athlete: no alerts');
reset role;
update athletes set status = 'active' where id = test_helpers.fx('a2');
select test_helpers.login_as(test_helpers.fx('c1'));
select results_eq(format($$select kind from v_expiry_alerts where athlete_id=%L$$, test_helpers.fx('a2')),
  $$values ('medical'::text)$$, 'licence due in 31 days is not an alert');

select report_device('weak', '1.0.0');
reset role;
select results_eq(format($$select biometric_mode, app_version from profiles where id=%L$$, test_helpers.fx('c1')),
  $$values ('weak'::text, '1.0.0'::text)$$, 'device reported on own profile');
select is((select biometric_mode from profiles where id=test_helpers.fx('c2')), null, 'other profiles untouched');
select test_helpers.login_as(test_helpers.fx('c1'));
select throws_ok($$select report_device('none', '1.0.0')$$, '23514', null, 'invalid biometric mode rejected');
select lives_ok($$select report_device('pattern', '1.0.2')$$, 'phones without biometrics report the pattern mode');
select password_changed();
reset role;
select is((select must_change_password from profiles where id=test_helpers.fx('c1')), false, 'password change recorded');
select test_helpers.login_as(test_helpers.fx('c1'));
select is((select value from app_config where key='latest_app_version'), '0.0.0', 'coach reads app config');
update app_config set value='https://evil.example' where key='apk_url';
reset role;
select is((select value from app_config where key='apk_url'), '', 'coach cannot change app config');

select * from finish();
rollback;
