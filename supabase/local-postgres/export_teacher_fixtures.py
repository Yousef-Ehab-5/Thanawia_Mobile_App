"""Writes the answers of the teacher server functions (migration 15) for a
fixed scenario, as JSON, into apps/teacher_dashboard/test/fixtures/, so the
dashboard's mapping is tested against real PostgreSQL output. Everything runs
in one transaction that is rolled back. Local database only (run_sql.py).

    python supabase/local-postgres/export_teacher_fixtures.py
"""

import json
import os

import run_sql

OUT = os.path.join(run_sql.ROOT, 'apps', 'teacher_dashboard', 'test', 'fixtures')
TEST = os.path.join(run_sql.ROOT, 'supabase', 'tests', 'teacher_dashboard_test.sql')

sql = open(TEST, encoding='utf-8').read()
# The test's setup: everything up to the first "do $$" block that checks.
setup = sql[sql.index('create schema td_test;'):sql.index('do $$\ndeclare\n  j jsonb;\n  b1 text;')]

conn = run_sql.connect()
conn.autocommit = False
cur = conn.cursor()
cur.execute(setup)
cur.execute("""
do $$
declare j jsonb;
begin
  set local role authenticated;
  perform td_test.as_user('s1');
  j := td_test.call($q$select public.request_booking('td-p1', 'td-key-0001')$q$);
  perform set_config('td.b1', j ->> 'booking_id', true);
  perform td_test.as_user('s2');
  perform td_test.call($q$select public.request_booking('td-p1', 'td-key-0002')$q$);
  perform td_test.as_user('owner_a');
  perform td_test.call(format('select public.decide_booking(%L, true)', current_setting('td.b1')));
  perform td_test.call($q$select public.center_reschedule_session('td-p1', current_date + 14, '18:00', current_date + 15, '17:00', '19:00', 'Teacher travel')$q$);
  perform td_test.call($q$select public.center_reschedule_session('td-p1', current_date + 21, '18:00', null, null, null, 'Holiday')$q$);
  perform td_test.call($q$select public.center_request_teacher('td-a', 'td-t2')$q$);
  reset role;
end;
$$;
""")
calls = {
    'classes': "select public.teacher_classes('td-t1')",
    'schedule': "select public.teacher_schedule('td-t1', current_date, current_date + 40)",
    'roster': "select public.teacher_roster('td-t1')",
    'overview': "select public.teacher_overview('td-t1')",
    'report': "select public.teacher_report('td-t1', current_date - 29, current_date)",
    'notifications': "select public.teacher_notifications('td-t1')",
}
os.makedirs(OUT, exist_ok=True)


def run(who, stmt):
    cur.execute("set local role authenticated")
    cur.execute("select td_test.as_user(%s)", (who,))
    cur.execute(stmt)
    value = cur.fetchone()[0]
    cur.execute("reset role")
    return value


for name, stmt in calls.items():
    value = run('teacher1', stmt)
    with open(os.path.join(OUT, f'{name}.json'), 'w', encoding='utf-8') as f:
        json.dump(value, f, indent=1, ensure_ascii=False, sort_keys=True)
    print('wrote', name)
value = run('teacher2', "select public.teacher_affiliations('td-t2')")
with open(os.path.join(OUT, 'centers.json'), 'w', encoding='utf-8') as f:
    json.dump(value, f, indent=1, ensure_ascii=False, sort_keys=True)
print('wrote centers')
conn.rollback()
