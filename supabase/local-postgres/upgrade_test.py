"""Upgrades a throw-away local database that already holds records.

    python supabase/local-postgres/upgrade_test.py

Builds `thanawia_upgrade` at migration 51 (the hosted schema), adds
representative records, applies the later migrations one by one and checks that
no existing row changed and that nothing real was opened. Local only (run_sql.py
refuses any other host).
"""

import glob
import json
import os
import sys

os.environ["THANAWIA_PG_DB"] = "thanawia_upgrade"
import run_sql  # noqa: E402  (the database name must be set first)

ROOT = run_sql.ROOT
LAST_HOSTED = 51
STUDENT = "00000000-0000-4000-8000-0000000000a1"
OPERATOR = "00000000-0000-4000-8000-0000000000a2"
ADMIN = "00000000-0000-4000-8000-0000000000a3"


def path(*parts):
    return os.path.join(ROOT, "supabase", *parts)


def number(file):
    return int(os.path.basename(file).split("_")[0][-6:])


def must(ok):
    if not ok:
        sys.exit("UPGRADE TEST FAILED")


def build():
    admin = run_sql.connect("postgres")
    admin.execute('drop database if exists "thanawia_upgrade" with (force)')
    admin.execute('create database "thanawia_upgrade"')
    admin.close()
    conn = run_sql.connect()
    must(run_sql.run_file(conn, path("local-postgres", "stubs.sql")))
    files = sorted(glob.glob(path("migrations", "*.sql")))
    for file in [f for f in files if number(f) <= LAST_HOSTED]:
        must(run_sql.run_file(conn, file))
    return conn, [f for f in files if number(f) > LAST_HOSTED]


def as_user(conn, uid):
    conn.execute(
        "select set_config('request.jwt.claims', %s, false)",
        (json.dumps({"sub": uid, "role": "authenticated", "aal": "aal2"}),),
    )


def call(conn, uid, sql, params=()):
    as_user(conn, uid)
    return conn.execute(sql, params).fetchone()[0]


def add_records(conn):
    """Synthetic records of the kinds the hosted project holds."""
    for name in ("seed/dev_demo_catalog.sql", "seed/dev_demo_booking.sql",
                 "local-postgres/real_catalog_rows.sql"):
        must(run_sql.run_file(conn, path(*name.split("/"))))
    for uid, who, meta in (
        (STUDENT, "student", {
            "account_kind": "student", "first_name": "Up", "second_name": "Grade",
            "last_name": "Student", "date_of_birth": "2010-01-01", "area_id": "shoubra",
            "system_id": "thanaweya-amma", "grade_id": "secondary-3", "track_id": "ta-science",
            "whatsapp_number": "01011112222"}),
        (OPERATOR, "operator", {"full_name": "Up Operator"}),
        (ADMIN, "admin", {"full_name": "Up Admin"}),
    ):
        conn.execute(
            "insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at,"
            " raw_user_meta_data) values (%s, '00000000-0000-0000-0000-000000000000',"
            " 'authenticated', 'authenticated', %s, now(), %s)",
            (uid, f"upgrade-{who}@example.test", json.dumps(meta)),
        )
    one = lambda sql: conn.execute(sql).fetchone()
    demo_center, = one("select b.center_id from public.booking_periods p"
                       " join public.offerings o on o.id = p.offering_id"
                       " join public.branches b on b.id = o.branch_id where p.is_demo limit 1")
    conn.execute("insert into public.role_grants (account_id, role, center_id)"
                 " values (%s, 'center_owner', %s)", (OPERATOR, demo_center))
    conn.execute("insert into public.role_grants (account_id, role, admin_level)"
                 " values (%s, 'thanawia_admin', 'owner')", (ADMIN,))
    # A real center that is verified and has an enabled registration policy, and a
    # suspended, unlisted teacher with an ended assignment and one class.
    conn.execute("update public.teacher_center_affiliations set requested_by = %s, decided_by = %s"
                 " where teacher_id = 'rc-real-t'", (ADMIN, ADMIN))
    conn.execute("insert into public.registration_policies (center_id, academic_year_id, enabled,"
                 " opens_on, closes_on, submission_limit, hold_hours, cancel_notice_hours, is_demo)"
                 " select 'rc-real', id, true, current_date - 1, current_date + 30, 3, 48, 24, false"
                 " from public.academic_years where current_date between starts_on and ends_on")
    conn.execute("insert into public.teachers (id, name, main_subject_id, status, verification_status,"
                 " suspended_at, suspension_reason) values ('up-gone', 'UP Suspended', 'physics', 'draft',"
                 " 'verified', now(), 'upgrade test')")
    conn.execute("insert into public.teacher_center_affiliations (teacher_id, center_id, status)"
                 " values ('up-gone', 'rc-real', 'ended')")
    conn.execute("insert into public.offerings (id, teacher_id, branch_id, subject_id, status)"
                 " values ('up-gone-class', 'up-gone', 'rc-real-1', 'physics', 'draft')")

    # A confirmed demo registration and a confirmed demo booking.
    policy_year, = one("select academic_year_id from public.registration_policies"
                       f" where center_id = '{demo_center}'")
    form = {"student_name": "Upgrade Student", "grade_id": "secondary-3", "area_id": "shoubra",
            "guardian_name": "Upgrade Guardian", "guardian_phone": "01012345678"}
    made = call(conn, STUDENT, "select public.submit_registration(%s, %s, 'consent-v1', 'upgrade-reg-0001')",
                (demo_center, json.dumps(form)))
    registration = conn.execute("select id, version from public.registrations").fetchone()
    if registration:
        call(conn, OPERATOR, "select public.decide_registration(%s, true, %s)", registration)
    periods = [r[0] for r in conn.execute(
        "select p.id from public.booking_periods p join public.offerings o on o.id = p.offering_id"
        " join public.branches b on b.id = o.branch_id, lateral public.period_availability(p.id) a"
        " where b.center_id = %s and a.code = 'available' order by p.id", (demo_center,))]
    booked = {}
    if periods:
        booked = call(conn, STUDENT, "select public.request_booking(%s, 'upgrade-book-0001')", (periods[0],))
        row = conn.execute("select id from public.bookings").fetchone()
        if row:
            call(conn, OPERATOR, "select public.decide_booking(%s, true)", row)
    conn.execute("select set_config('request.jwt.claims', '', false)")
    state = conn.execute("select (select status from public.registrations limit 1),"
                         " (select status from public.bookings limit 1)").fetchone()
    print(f"  registration: {state[0]} ({made.get('outcome')} {made.get('reason', '')})")
    print(f"  booking: {state[1]} ({booked.get('outcome')} {booked.get('reason', '')})")
    must(state == ("confirmed", "confirmed"))

    # Attendance with its history, a cash receipt, a sign-in session and a photo.
    conn.execute(
        "insert into public.attendance_records (booking_id, period_id, session_date, start_time, status,"
        " method, recorded_by, recorded_role, is_demo)"
        " select b.id, b.period_id, s.session_date, s.start_time, 'present', 'manual', %s,"
        " 'center_owner', true from public.bookings b join lateral (select * from public.period_sessions s"
        " where s.period_id = b.period_id order by session_date, start_time limit 1) s on true", (OPERATOR,))
    conn.execute(
        "insert into public.attendance_events (record_id, booking_id, period_id, session_date, start_time,"
        " to_status, method, actor_id, actor_role)"
        " select id, booking_id, period_id, session_date, start_time, status, method, recorded_by,"
        " recorded_role from public.attendance_records")
    conn.execute(
        "insert into public.payment_records (booking_id, amount_piasters, recorded_by, recorded_role,"
        " idempotency_key, is_demo) select id, 1000, %s, 'center_owner', 'upgrade-cash-0001', true"
        " from public.bookings", (OPERATOR,))
    conn.execute("insert into auth.sessions (id, user_id, created_at) values (gen_random_uuid(), %s, now())",
                 (STUDENT,))
    conn.execute("insert into storage.objects (bucket_id, name, owner, metadata)"
                 " values ('teacher-photos', 'rc-real-t/photo.jpg', %s, '{\"size\": 10}')", (ADMIN,))
    conn.execute("insert into public.teacher_links (teacher_id, kind, label, url, status)"
                 " values ('rc-real-t', 'lms', 'Up platform', 'https://learn.upgrade-school.org', 'approved')")
    # The hosted project's bookings were made before migration 50 existed.
    conn.execute("update public.bookings set promised_first_start = null")


def columns(conn):
    result = {}
    for table, column in conn.execute(
        "select c.table_name, c.column_name from information_schema.columns c"
        " join information_schema.tables t using (table_schema, table_name)"
        " where c.table_schema = 'public' and t.table_type = 'BASE TABLE'"
        " order by c.table_name, c.ordinal_position"
    ):
        result.setdefault(table, []).append(column)
    return result


def snapshot(conn, shape):
    result = {}
    for table, names in shape.items():
        listed = ", ".join(f'"{n}"' for n in names)
        rows = conn.execute(f'select to_jsonb(r)::text from (select {listed} from public."{table}") r')
        result[table] = sorted(r[0] for r in rows)
    return result


OUTSIDE = ("auth.users", "auth.sessions", "storage.buckets", "storage.objects")


def outside(conn):
    """Accounts, sessions and storage: no migration may change them."""
    result = {
        table: sorted(r[0] for r in conn.execute(f"select to_jsonb(r)::text from {table} r"))
        for table in OUTSIDE
    }
    result["storage rules"] = sorted(r[0] for r in conn.execute(
        "select to_jsonb(p)::text from pg_policies p where schemaname in ('storage', 'auth')"))
    return result


def student_view(conn):
    """What the booked student reads through row level security."""
    as_user(conn, STUDENT)
    conn.execute("set role authenticated")
    seen = conn.execute(
        "select (select count(*) from public.bookings),"
        " (select count(*) from public.booking_periods p join public.bookings b on b.period_id = p.id),"
        " (select count(*) from public.period_sessions s join public.bookings b on b.period_id = s.period_id),"
        " (select count(*) from public.attendance_records),"
        " (select count(*) from public.registrations)").fetchone()
    conn.execute("reset role")
    conn.execute("select set_config('request.jwt.claims', '', false)")
    return seen


def checks_file(conn, name):
    with open(path("checks", name), encoding="utf-8") as handle:
        return dict(conn.execute(handle.read()).fetchall())


def availability(conn):
    return dict(conn.execute(
        "select p.id, a.code || ':' || coalesce(a.seats_left::text, '')"
        " from public.booking_periods p, lateral public.period_availability(p.id) a"))


def main():
    conn, pending = build()
    add_records(conn)
    shape = columns(conn)
    before = snapshot(conn, shape)
    seats_before = availability(conn)
    outside_before = outside(conn)
    # The same queries the owner runs on hosted, before and after.
    counts_before = checks_file(conn, "upgrade_counts.sql")
    seen_before = student_view(conn)
    must(all(outside_before[t] for t in OUTSIDE) and all(seen_before))
    print(f"  existing rows: {sum(map(len, before.values()))} in "
          f"{sum(1 for r in before.values() if r)} tables")

    failed = False
    for file in pending:
        must(run_sql.run_file(conn, file))
        after = snapshot(conn, shape)
        for table in shape:
            if after[table] != before[table]:
                failed = True
                gone = len(set(before[table]) - set(after[table]))
                new = len(set(after[table]) - set(before[table]))
                print(f"  CHANGED {table}: {gone} rows gone or altered, {new} new")
        before = after
        if outside(conn) != outside_before:
            failed = True
            print("  CHANGED accounts or storage")

    new_tables = {t: n for t, n in columns(conn).items() if t not in shape}
    filled = {t: len(r) for t, r in snapshot(conn, new_tables).items() if r}
    print(f"  new tables: {', '.join(sorted(new_tables))}")
    print(f"  rows in new tables: {filled or 'none'}")

    seats_after = availability(conn)
    changed = {k: (v, seats_after.get(k)) for k, v in seats_before.items() if seats_after.get(k) != v}
    print(f"  period availability changed: {changed or 'none'}")

    seen_after = student_view(conn)
    print(f"  the booked student reads (bookings, periods, lectures, attendance, registrations): {seen_after}")

    counts_after = checks_file(conn, "upgrade_counts.sql")
    different = [k for k, v in counts_before.items() if counts_after[k] != v]
    after_check = checks_file(conn, "upgrade_after_check.sql")
    # No history table here; the invented records include a demo period only.
    not_true = [k for k, v in after_check.items() if v is not True and "history" not in k]
    print(f"  hosted check files: {len(counts_before)} fingerprints, differing: {different or 'none'};"
          f" {len(after_check)} checks, not true: {not_true or 'none'}")

    one = lambda sql: conn.execute(sql).fetchone()[0]
    checks = {
        "the hosted fingerprints are unchanged": not different,
        "the hosted after-check passes": not not_true,
        "accounts, sessions and storage are unchanged": outside(conn) == outside_before,
        "the booked student reads the same records": seen_after == seen_before,
        "existing bookings keep their earlier cancellation rule":
            one("select count(*) = 0 from public.bookings where promised_first_start is not null"),
        "visitors cannot read moderation dates":
            one("select not has_column_privilege('anon', 'public.teachers', 'suspended_at', 'select')"
                " and not has_column_privilege('anon', 'public.centers', 'verified_at', 'select')"),
        "global real booking switch is off":
            one("select not real_bookings_enabled from public.platform_flags"),
        "no class is authorized for booking":
            one("select count(*) = 0 from public.class_booking_authorizations"),
        "no center is authorized for registration":
            one("select count(*) = 0 from public.center_registration_authorizations"),
        "no real center offers registration":
            one("select count(*) = 0 from public.centers c where not c.is_demo"
                " and public.registration_open_for(c.id)"),
        "no real period is bookable":
            one("select count(*) = 0 from public.booking_periods p,"
                " lateral public.period_availability(p.id) a"
                " where not p.is_demo and a.code = 'available'"),
        # Migration 55: nothing existing is repriced, and every booking keeps what was agreed.
        "existing periods stay fixed-price (nothing recalculated)":
            one("select count(*) = 0 from public.booking_periods where pricing_model <> 'fixed'"),
        "existing bookings keep the price agreed with their period":
            one("select count(*) > 0 and bool_and(b.agreed_price_piasters = p.price_piasters"
                " and b.agreed_kind = p.kind and b.agreed_pricing_model = 'fixed'"
                " and b.agreed_session_count = (select count(*) from public.period_sessions s"
                " where s.period_id = p.id)) from public.bookings b join public.booking_periods p"
                " on p.id = b.period_id"),
        "every class with a package has a capacity of its largest quota":
            one("select count(*) = 0 from public.offerings o where exists (select 1 from"
                " public.booking_periods p where p.offering_id = o.id) and public.lecture_capacity(o.id) <"
                " (select max(p.quota) from public.booking_periods p where p.offering_id = o.id)"),
        "the capacity table is closed to visitors and students":
            one("select not has_table_privilege('anon', 'public.class_capacity', 'select')"
                " and not has_table_privilege('authenticated', 'public.class_capacity', 'select')"),
    }
    for label, ok in checks.items():
        print(f"  {'ok  ' if ok else 'FAIL'} {label}")
        failed = failed or not ok
    conn.close()
    print("UPGRADE TEST FAILED" if failed else "UPGRADE TEST PASSED")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
