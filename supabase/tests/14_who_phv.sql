begin;
select plan(14);
select is((select count(*)::int from who_bmi_lms), 336, 'WHO LMS: 168 months x 2 sexes');
-- z-scores against the WHO table's own SD columns
select is(round(bmi_zscore('M', 61, 15.2641), 2), 0.00, 'boy 61 m at median → z 0');
select is(round(bmi_zscore('M', 61, 18.259), 2), 2.00, 'boy 61 m at SD2 → z 2');
select is(round(bmi_zscore('F', 228, 18.681), 2), -1.00, 'girl 228 m at SD1neg → z -1');
select is(round(bmi_zscore('M', 228, 41.317), 2), 4.00, 'beyond +3 SD uses WHO adjustment (SD4 → 4)');
select is(bmi_zscore('M', 240, 22), null, 'over 19 years → null (adult)');
select is(bmi_category_who(-2.5), 'Magreza', 'thinness');
select is(bmi_category_who(0.3), 'Normal', 'normal');
select is(bmi_category_who(1.5), 'Excesso de peso', 'overweight');
select is(bmi_category_who(2.1), 'Obesidade', 'obesity');
-- PHV, Moore et al. 2015
select is(round(maturity_offset('M', 12.0, 150, 70), 2), -2.22, 'boy: -8.128741 + 0.0070346 x age x sitting height');
select is(round(maturity_offset('F', 11.0, 145, 75), 2), -0.97, 'girl: -7.709133 + 0.0042232 x age x height');
select is(maturity_offset('M', 25, 180, 90), null, 'adult → null');
-- wired into the measurements view
select test_helpers.make_fixture();
update athletes set sex = 'F' where id = test_helpers.fx('a1');
insert into body_measurements (athlete_id, date, weight_kg, height_cm, sitting_height_cm) values (test_helpers.fx('a1'), '2026-12-01', 40, 150, 78);
select results_eq($$ select imc_categoria, age_at_phv is not null, imc_z is not null from v_body_measurements where athlete_id = test_helpers.fx('a1') $$,
  $$ values ('Normal'::text, true, true) $$, 'view shows WHO category and PHV');
select * from finish();
rollback;
