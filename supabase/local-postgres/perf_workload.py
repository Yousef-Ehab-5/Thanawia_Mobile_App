"""Bounded synthetic workload and timings on the LOCAL PostgreSQL (Phase 7F).

    python supabase/local-postgres/perf_workload.py            # build + measure
    python supabase/local-postgres/perf_workload.py measure    # measure only

Builds its own database (thanawia_perf, never the test or hosted database)
from the migrations, adds a fixed synthetic workload, then times what the apps
ask for, as the role that asks for it (anon, student, center owner, teacher,
administrator at aal2). Prints the median of several runs of each, and the
query plan of anything slower than 50 ms. Everything is synthetic and marked
is_demo; nothing leaves this computer (run_sql refuses any other host).

Workload (bounded): 60 centers, 180 branches, 400 teachers, 2 400 classes
(2 times a week, 1 or 2 grades), 4 800 booking periods with 4 lectures each,
20 000 students, 15 000 registrations, 30 000 bookings (and their history and
signals, written by the triggers).
"""

import os
import statistics
import sys
import time

os.environ['THANAWIA_PG_DB'] = 'thanawia_perf'
os.environ.setdefault('PSYCOPG_IMPL', 'python')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_sql  # noqa: E402

BUILD = r"""
do $$
declare
  born text := (current_date - interval '16 years')::date::text;
  year_id text;
begin
  select y.id into year_id from public.academic_years y
   where current_date between y.starts_on and y.ends_on;
  perform set_config('perf.year', year_id, false);

  insert into public.centers (id, name, status, is_demo, verification_status)
  select 'pc-' || c, 'Perf Center ' || c, 'published', true, 'verified' from generate_series(1, 60) c;
  insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo)
  select 'pb-' || c || '-' || b, 'pc-' || c, 'Branch ' || b,
         (array['shoubra', 'ain-shams'])[1 + (c + b) % 2],
         'published', current_date, true
    from generate_series(1, 60) c, generate_series(1, 3) b;
  insert into public.teachers (id, name, main_subject_id, status, is_demo)
  select 'pt-' || t, 'Perf Teacher ' || t,
         (select s.id from public.subjects s order by s.id
           offset (t % (select count(*) from public.subjects)) limit 1), 'published', true
    from generate_series(1, 400) t;
  insert into public.teacher_center_affiliations (teacher_id, center_id, status)
  select distinct 'pt-' || t, 'pc-' || (1 + (t + k) % 60), 'active'
    from generate_series(1, 400) t, generate_series(0, 5) k;

  -- 2 400 classes: center c, branch b, teacher affiliated with the center.
  insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo,
                                price_piasters, price_unit, price_verified_on,
                                system_id, track_scope, academic_year_id, classified_at)
  select 'po-' || n,
         'pt-' || t.tid, 'pb-' || c || '-' || (1 + n % 3), t.subject, 'published', current_date, true,
         15000 + (n % 10) * 1000, 'per_session', current_date,
         'thanaweya-amma', 'all', year_id, now()
    from generate_series(1, 2400) n
    cross join lateral (select 1 + n % 60 as c) cc(c)
    cross join lateral (
      select a.teacher_id as tid0, replace(a.teacher_id, 'pt-', '') as tid, te.main_subject_id as subject
        from public.teacher_center_affiliations a join public.teachers te on te.id = a.teacher_id
       where a.center_id = 'pc-' || cc.c order by a.teacher_id offset (n % 30) limit 1) t;
  insert into public.offering_grades (offering_id, grade_id)
  select o.id, 'secondary-3' from public.offerings o where o.id like 'po-%';
  insert into public.offering_grades (offering_id, grade_id)
  select o.id, 'secondary-2' from public.offerings o
   where o.id like 'po-%' and replace(o.id, 'po-', '')::int % 2 = 0;
  insert into public.schedule_slots (offering_id, day, start_time, end_time)
  select o.id, d.day, '16:00', '17:30'
    from public.offerings o, (values ('sunday'), ('wednesday')) d(day) where o.id like 'po-%';
  insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, is_demo)
  select o.id, true, true, true from public.offerings o where o.id like 'po-%';

  insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,
                                      price_piasters, quota, quota_confirmed_on, bookings_open, is_demo)
  select 'pp-' || replace(o.id, 'po-', '') || '-' || k, o.id, 'month', 'Month ' || k,
         current_date + 10 + 30 * (k - 1), current_date + 39 + 30 * (k - 1), current_date - 1,
         60000, 30, current_date, true, true
    from public.offerings o, generate_series(1, 2) k where o.id like 'po-%';
  insert into public.period_sessions (period_id, session_date, start_time, end_time)
  select p.id, p.starts_on + 7 * w, '16:00', '17:30'
    from public.booking_periods p, generate_series(0, 3) w where p.id like 'pp-%';

  insert into public.registration_policies (center_id, academic_year_id, enabled, opens_on, closes_on,
                                            submission_limit, hold_hours, cancel_notice_hours, is_demo)
  select c.id, year_id, true, current_date - 30, current_date + 60, 3, 48, 24, true
    from public.centers c where c.id like 'pc-%';

  -- 20 000 students (the sign-up trigger makes their profiles).
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  select ('00000000-0000-4000-9000-' || lpad(s::text, 12, '0'))::uuid,
         '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'perf-s' || s || '@example.test', now(),
         jsonb_build_object('first_name', 'Perf', 'second_name', 'Student', 'last_name', 'N' || s,
           'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
           'grade_id', 'secondary-3', 'track_id', 'ta-science')
    from generate_series(1, 20000) s;
  -- Center owners (one per center), teachers' accounts (first 50), administrator.
  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
  select ('00000000-0000-4000-9100-' || lpad(c::text, 12, '0'))::uuid,
         '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'perf-o' || c || '@example.test', now(),
         jsonb_build_object('first_name', 'Perf', 'second_name', 'Staff', 'last_name', 'N' || c,
           'date_of_birth', born, 'area_id', 'shoubra', 'system_id', 'thanaweya-amma',
           'grade_id', 'secondary-3', 'track_id', 'ta-science')
    from generate_series(1, 111) c;
  insert into public.role_grants (account_id, role, center_id)
  select ('00000000-0000-4000-9100-' || lpad(c::text, 12, '0'))::uuid, 'center_owner', 'pc-' || c
    from generate_series(1, 60) c;
  insert into public.role_grants (account_id, role, teacher_id)
  select ('00000000-0000-4000-9100-' || lpad((60 + t)::text, 12, '0'))::uuid, 'teacher', 'pt-' || t
    from generate_series(1, 50) t;
  insert into public.role_grants (account_id, role, admin_level)
  values ('00000000-0000-4000-9100-000000000111', 'thanawia_admin', 'owner');

  -- 15 000 confirmed registrations (student s at center 1 + s % 60).
  insert into public.registrations (student_id, center_id, academic_year_id, status, form, consent_at,
                                    submitted_at, decided_at, is_demo)
  select ('00000000-0000-4000-9000-' || lpad(s::text, 12, '0'))::uuid, 'pc-' || (1 + s % 60), year_id,
         'confirmed', '{"student_name":"Perf","grade_id":"secondary-3","area_id":"shoubra",
                        "guardian_name":"G","guardian_phone":"01000000000"}'::jsonb,
         now() - interval '20 days', now() - interval '20 days', now() - interval '19 days', true
    from generate_series(1, 15000) s;
  -- 30 000 bookings: two per registered student, in classes of their center.
  insert into public.bookings (student_id, period_id, status, requested_at, hold_ends_at,
                               idempotency_key, decided_at, is_demo)
  select ('00000000-0000-4000-9000-' || lpad(s::text, 12, '0'))::uuid,
         'pp-' || (1 + s % 60 + 60 * ((s / 60 + k) % 40)) || '-' || (1 + k),
         case when s % 10 = 0 then 'pending' when s % 17 = 0 then 'canceled' else 'confirmed' end,
         now() - interval '10 days', now() + interval '1 day', 'perf-key-' || s || '-' || k,
         case when s % 10 = 0 then null else now() - interval '9 days' end, true
    from generate_series(1, 15000) s, generate_series(0, 1) k;
end;
$$;
analyze;
"""

STUDENT = '00000000-0000-4000-9000-000000000061'   # registered at pc-2
OWNER = '00000000-0000-4000-9100-000000000002'     # owner of pc-2
TEACHER = '00000000-0000-4000-9100-000000000061'   # teacher pt-1
ADMIN = '00000000-0000-4000-9100-000000000111'

CATALOG = run_sql.CATALOG_QUERIES['offerings']

SCENARIOS = [
    # (label, role, account, sql)
    ('Discovery: whole catalog of classes (2 400, embedded grades and times)', 'anon', None,
     CATALOG.replace('select to_jsonb(t) from', 'select count(*), sum(length(to_jsonb(t)::text)) from')),
    ('Discovery: class catalog for the forms', 'anon', None, 'select public.class_catalog()'),
    ('Class page: seats of every period of a class', 'anon', None,
     "select count(*) from public.group_availability('po-2')"),
    ('Student: my bookings (RLS)', 'authenticated', STUDENT,
     'select count(*) from public.bookings where student_id = auth.uid()'),
    ('Student: my registrations (RLS)', 'authenticated', STUDENT,
     'select count(*) from public.registrations where student_id = auth.uid()'),
    ('Student: lecture changes of booked periods (RLS)', 'authenticated', STUDENT,
     'select count(*) from public.session_changes'),
    ('Student: history of one booking', 'authenticated', STUDENT,
     "select public.my_lifecycle_history('booking', (select id from public.bookings "
     "where student_id = auth.uid() limit 1))"),
    ('Student: request a booking (rolled back)', 'authenticated', STUDENT,
     "select public.request_booking('pp-2-1', 'perf-probe-' || gen_random_uuid())"),
    ('Center: bookings of the center (RLS, console read)', 'authenticated', OWNER,
     "select count(*) from public.bookings b where b.period_id in "
     "(select p.id from public.booking_periods p join public.offerings o on o.id = p.offering_id "
     "join public.branches br on br.id = o.branch_id where br.center_id = 'pc-2')"),
    ('Center: all bookings visible (RLS on every row)', 'authenticated', OWNER,
     'select count(*) from public.bookings'),
    ('Center: registrations of the center (RLS)', 'authenticated', OWNER,
     "select count(*) from public.registrations where center_id = 'pc-2'"),
    ('Center: confirm a booking (rolled back)', 'authenticated', OWNER,
     "select public.decide_booking((select b.id from public.bookings b "
     "join public.booking_periods p on p.id = b.period_id join public.offerings o on o.id = p.offering_id "
     "join public.branches br on br.id = o.branch_id "
     "where b.status = 'pending' and br.center_id = 'pc-2' limit 1), true)"),
    ('Center: report, last 30 days', 'authenticated', OWNER,
     "select public.center_report('pc-2', current_date - 29, current_date)"),
    ('Teacher: roster of all classes', 'authenticated', TEACHER, "select public.teacher_roster('pt-1')"),
    ('Teacher: overview', 'authenticated', TEACHER, "select public.teacher_overview('pt-1')"),
    ('Teacher: schedule, 4 weeks', 'authenticated', TEACHER,
     "select public.teacher_schedule('pt-1', current_date, current_date + 27)"),
    ('Admin: overview', 'authenticated', ADMIN, 'select public.admin_overview()'),
    ('Admin: students, first page', 'authenticated', ADMIN, "select public.admin_students('', 'all', 0, 25)"),
    ('Admin: students, search', 'authenticated', ADMIN, "select public.admin_students('N1234', 'all', 0, 25)"),
    ('Admin: bookings, first page', 'authenticated', ADMIN,
     "select public.admin_bookings('', 'all', null, 0, 25)"),
    ('Admin: report, last 30 days', 'authenticated', ADMIN,
     'select public.admin_report(current_date - 29, current_date, null, null)'),
]


def measure(conn, runs=5):
    results = []
    for label, role, account, sql in SCENARIOS:
        times = []
        for _ in range(runs):
            conn.execute('begin')
            if account:
                conn.execute("select set_config('request.jwt.claims', %s, true)",
                             ('{"sub":"%s","role":"authenticated","aal":"aal2"}' % account,))
            conn.execute(f'set local role {role}')
            t = time.perf_counter()
            conn.execute(sql).fetchall()
            times.append((time.perf_counter() - t) * 1000)
            conn.execute('rollback')
        med = statistics.median(times)
        results.append((label, med, max(times)))
        print(f'{med:8.1f} ms  (max {max(times):7.1f})  {label}')
        if med > 50:
            conn.execute('begin')
            if account:
                conn.execute("select set_config('request.jwt.claims', %s, true)",
                             ('{"sub":"%s","role":"authenticated","aal":"aal2"}' % account,))
            conn.execute(f'set local role {role}')
            plan = conn.execute('explain (analyze, buffers, costs off) ' + sql).fetchall()
            conn.execute('rollback')
            for (line,) in plan[:25]:
                print('            ', line)
    return results


def main():
    if 'measure' not in sys.argv:
        conn, ok = run_sql.reset()
        if not ok:
            sys.exit('migrations failed')
        t = time.perf_counter()
        conn.execute(BUILD)
        print(f'workload built in {time.perf_counter() - t:.1f} s')
    conn = run_sql.connect()
    conn.autocommit = True
    counts = conn.execute("""select (select count(*) from public.offerings), (select count(*) from public.booking_periods),
        (select count(*) from auth.users), (select count(*) from public.registrations),
        (select count(*) from public.bookings), (select count(*) from public.lifecycle_events),
        (select count(*) from public.student_events)""").fetchone()
    print('rows: offerings %d, periods %d, accounts %d, registrations %d, bookings %d, history %d, signals %d' % counts)
    measure(conn)


if __name__ == '__main__':
    main()
