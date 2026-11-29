"""Writes the answers of the admin server functions (migration 17) for a fixed
scenario, as JSON, into apps/admin_dashboard/test/fixtures/, so the
dashboard's mapping is tested against real PostgreSQL output. Everything runs
in one transaction that is rolled back. Local database only (run_sql.py).
Invitation codes are never written (the invite answer is not exported).

    python supabase/local-postgres/export_admin_fixtures.py
"""

import json
import os

import run_sql

OUT = os.path.join(run_sql.ROOT, 'apps', 'admin_dashboard', 'test', 'fixtures')
TEST = os.path.join(run_sql.ROOT, 'supabase', 'tests', 'admin_dashboard_test.sql')

sql = open(TEST, encoding='utf-8').read()
# The test's setup: everything up to the first "do $$" block that checks.
setup = sql[sql.index('create schema ad_test;'):sql.index('do $$\ndeclare\n  j jsonb;\n  w text;')]

conn = run_sql.connect()
conn.autocommit = False
cur = conn.cursor()
cur.execute(setup)
cur.execute("""
do $$
declare j jsonb;
begin
  set local role authenticated;
  perform ad_test.as_user('student');
  j := ad_test.call($q$select public.request_booking('ad-p', 'ad-key-0001')$q$);
  perform set_config('ad.booking', j ->> 'booking_id', true);
  perform ad_test.as_user('co_a');
  perform ad_test.call(format('select public.decide_booking(%L, true)', current_setting('ad.booking')));
  perform ad_test.as_user('owner');
  perform ad_test.call($q$select public.admin_save_center(null, 'AD New Center', 'Fictional', true)$q$);
  perform ad_test.call($q$select public.admin_save_teacher(null, 'AD New Teacher', 'math', 'Bio', true)$q$);
  perform ad_test.call($q$select public.admin_invite('center_owner', 'ad-a', 'ad-newowner@example.test')$q$);
  perform ad_test.call($q$select public.admin_set_center_state('ad-a', 'unlist', 'Fixture reason')$q$);
  perform ad_test.call($q$select public.admin_set_center_state('ad-a', 'publish', null)$q$);
  reset role;
end;
$$;
""")
calls = {
    'overview': "select public.admin_overview()",
    'queues': "select public.admin_queues()",
    'status': "select public.admin_system_status()",
    'students': "select public.admin_students('', 'all', 0, 25)",
    'student_detail': "select public.admin_student_detail(current_setting('ad.student')::uuid)",
    'centers': "select public.admin_centers('AD', 'all', 0, 25)",
    'center_detail': "select public.admin_center_detail('ad-a')",
    'branches': "select public.admin_branches('A one', null, 0, 25)",
    'teachers': "select public.admin_teachers('AD', 'all', 0, 25)",
    'teacher_detail': "select public.admin_teacher_detail('ad-tx')",
    'invitations': "select public.admin_invitations('all', 'all', 0, 25)",
    'classes': "select public.admin_classes('AD', null, 'all', 0, 25)",
    'registrations': "select public.admin_registrations('', 'all', null, 0, 5)",
    'bookings': "select public.admin_bookings('AD', 'all', null, 0, 25)",
    'booking_detail': "select public.admin_booking_detail(current_setting('ad.booking')::uuid)",
    'booking_history': "select public.admin_lifecycle_history('booking', current_setting('ad.booking')::uuid)",
    'catalog': "select public.admin_catalog()",
    'grants': "select public.admin_grants('all', 'active', 'ad-', 0, 25)",
    'audit': "select public.admin_audit_log(null, 'all', 'all', null, null, 0, 25)",
    'report': "select public.admin_report(current_date - 29, current_date, null, null)",
    'whoami': "select public.admin_whoami()",
    'class_catalog': "select public.class_catalog()",
}
os.makedirs(OUT, exist_ok=True)


def run(who, stmt):
    cur.execute("set local role authenticated")
    cur.execute("select ad_test.as_user(%s)", (who,))
    cur.execute(stmt)
    value = cur.fetchone()[0]
    cur.execute("reset role")
    return value


for name, stmt in calls.items():
    value = run('owner', stmt)
    assert value.get('outcome') or name == 'whoami', (name, value)
    with open(os.path.join(OUT, f'{name}.json'), 'w', encoding='utf-8') as f:
        json.dump(value, f, indent=1, ensure_ascii=False, sort_keys=True)
    print('wrote', name)
conn.rollback()
