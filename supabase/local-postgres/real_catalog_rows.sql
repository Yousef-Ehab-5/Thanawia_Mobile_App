-- Rows for test/supabase_integration/local_real_catalog_test.dart (LOCAL test
-- database only): one fictional and one real published center and teacher, each
-- center with a branch. Run after `run_sql.py reset`:
--   python supabase/local-postgres/run_sql.py file supabase/local-postgres/real_catalog_rows.sql
insert into public.centers (id, name, status, is_demo, verification_status) values
  ('rc-demo', 'RC Fictional Center', 'published', true, 'verified'),
  ('rc-real', 'RC Real Center', 'published', false, 'verified')
on conflict (id) do nothing;
insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo) values
  ('rc-demo-1', 'rc-demo', 'Fictional branch', 'shoubra', 'published', '2026-11-01', true),
  ('rc-real-1', 'rc-real', 'Real branch', 'shoubra', 'published', '2026-11-01', false)
on conflict (id) do nothing;
insert into public.teachers (id, name, main_subject_id, status, is_demo) values
  ('rc-demo-t', 'RC Fictional Teacher', 'physics', 'published', true),
  ('rc-real-t', 'RC Real Teacher', 'physics', 'published', false)
on conflict (id) do nothing;

-- Teachers teach at a center through an active assignment.
insert into public.teacher_center_affiliations (teacher_id, center_id, status) values
  ('rc-real-t', 'rc-real', 'active'), ('rc-demo-t', 'rc-demo', 'active')
on conflict do nothing;

-- A published class of the real teacher at the real branch (a teacher is listed
-- through the classes they teach), and one of the fictional teacher.
insert into public.offerings (id, teacher_id, branch_id, subject_id, group_label, price_piasters, price_unit,
                              price_verified_on, verified_on, status, is_demo, system_id, track_scope,
                              academic_year_id, classified_at)
values
  ('rc-real-o', 'rc-real-t', 'rc-real-1', 'physics', 'RC real group', 10000, 'per_session',
   '2026-11-01', '2026-11-01', 'published', false, 'thanaweya-amma', 'all', '2026-2027', now()),
  ('rc-demo-o', 'rc-demo-t', 'rc-demo-1', 'physics', 'RC fictional group', 10000, 'per_session',
   '2026-11-01', '2026-11-01', 'published', true, 'thanaweya-amma', 'all', '2026-2027', now())
on conflict (id) do nothing;
insert into public.offering_grades (offering_id, grade_id) values
  ('rc-real-o', 'secondary-3'), ('rc-demo-o', 'secondary-3')
on conflict do nothing;
