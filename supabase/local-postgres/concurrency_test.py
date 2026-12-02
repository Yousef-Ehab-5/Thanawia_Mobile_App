"""Overbooking and double-submission races (demo fixtures: the real-booking gate
of migration 29 is tested in the SQL suites; the race logic is the same), with REAL simultaneous connections.

Hard rule 7: "Overbooking is prevented on the server ... and covered by concurrency
tests." Each simulated student is its own database connection; a barrier starts
them at the same instant.

    python supabase/local-postgres/concurrency_test.py               # the real functions
    python supabase/local-postgres/concurrency_test.py --no-lock     # control: removes the
        period lock from request_booking and expects the race to be LOST (overbooking),
        proving the test can see the problem it guards against.

Runs on the local test database only (see README.md). Everything it creates starts
with "cc-" and is deleted at the end.
"""

import json
import os
import re
import sys
import threading
import time
import uuid

sys.path.insert(0, os.path.dirname(__file__))
import run_sql  # noqa: E402

ROOT = run_sql.ROOT
STUDENTS = 12
QUOTA = 3


def admin():
    return run_sql.connect()


def as_student(student_id):
    conn = run_sql.connect()
    conn.autocommit = False
    conn.execute("set role authenticated")
    conn.execute(
        "select set_config('request.jwt.claims', %s, false)",
        (json.dumps({"sub": student_id, "role": "authenticated"}),),
    )
    conn.commit()
    return conn


def setup(conn):
    born = "2010-05-03"
    meta = json.dumps({
        "first_name": "Race", "second_name": "Test", "last_name": "Student",
        "date_of_birth": born, "area_id": "shoubra", "system_id": "thanaweya-amma",
        "grade_id": "secondary-3", "track_id": "ta-science"})
    students = []
    for i in range(STUDENTS):
        sid = str(uuid.uuid4())
        conn.execute(
            "insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data) "
            "values (%s, '00000000-0000-0000-0000-000000000000', 'authenticated', "
            "'authenticated', %s, %s)",
            (sid, f"cc-student-{i}@example.test", meta),
        )
        students.append(sid)
    conn.execute("""
      insert into public.centers (id, name, status, is_demo) values ('cc-center', 'CC Center', 'published', true);
      insert into public.branches (id, center_id, name, area_id, status, verified_on, is_demo)
        values ('cc-branch', 'cc-center', 'CC', 'shoubra', 'published', current_date, true);
      insert into public.teachers (id, name, main_subject_id, status, is_demo)
        values ('cc-teacher', 'CC Teacher', 'physics', 'published', true);
      insert into public.teacher_center_affiliations (teacher_id, center_id, status)
        values ('cc-teacher', 'cc-center', 'active');
      insert into public.offerings (id, teacher_id, branch_id, subject_id, status, verified_on, is_demo)
        values ('cc-group', 'cc-teacher', 'cc-branch', 'physics', 'published', current_date, true);
      insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration, agreement_reference)
        values ('cc-group', true, false, 'AGR-CONCURRENCY-TEST');
      insert into public.role_grants (account_id, role, center_id)
        select id, 'center_owner', 'cc-center' from auth.users where email = 'cc-student-0@example.test';
    """)
    conn.execute(
        "insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on, "
        "price_piasters, quota, quota_confirmed_on) values ('cc-period', 'cc-group', 'month', 'Race', "
        "current_date + 10, current_date + 40, current_date - 1, 50000, %s, current_date)",
        (QUOTA,),
    )
    conn.execute(
        "insert into public.period_sessions values ('cc-period', current_date + 10, '18:00', '19:30')")
    return students


def cleanup(conn):
    # The audit log is append-only; this local test removes only its own "cc-"
    # entries, with the guard lifted for that statement (never on a real project).
    conn.execute("alter table public.audit_log disable trigger audit_log_append_only")
    conn.execute("delete from public.audit_log where center_id = 'cc-center'")
    conn.execute("alter table public.audit_log enable trigger audit_log_append_only")
    conn.execute("delete from public.centers where id = 'cc-center'")
    conn.execute("delete from public.teachers where id = 'cc-teacher'")
    conn.execute("delete from auth.users where email like 'cc-%%@example.test'")


def race(calls):
    """Runs every (connection, sql, params) at the same instant; returns answers."""
    barrier = threading.Barrier(len(calls))
    answers = [None] * len(calls)

    def run(i, conn, sql, params):
        barrier.wait()
        try:
            row = conn.execute(sql, params).fetchone()
            conn.commit()
            answers[i] = row[0]
        except Exception as error:  # noqa: BLE001
            conn.rollback()
            answers[i] = {"error": str(error).splitlines()[0]}

    threads = [threading.Thread(target=run, args=(i, *c)) for i, c in enumerate(calls)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    return answers


def remove_lock(conn):
    """Control experiment: the same function without its period lock."""
    with open(os.path.join(ROOT, "supabase/migrations/20261126000006_registration_booking.sql"),
              encoding="utf-8") as f:
        sql = f.read()
    start = sql.index("create function public.request_booking")
    end = sql.index("create function public.cancel_booking")
    body = sql[start:end].replace("create function", "create or replace function", 1)
    body = body.replace("where id = p_period_id for update;", "where id = p_period_id;")
    # Make the race window wide enough to be seen every time.
    body = body.replace(
        "  if avail.code <> 'available' then",
        "  perform pg_sleep(0.3);\n  if avail.code <> 'available' then", 1)
    assert "for update" not in body.split("-- Serialize")[1].split("if not found")[0]
    conn.execute(body)


def main():
    control = "--no-lock" in sys.argv
    conn = admin()
    cleanup(conn)
    students = setup(conn)
    if control:
        remove_lock(conn)
    ok = True
    try:
        # 1. Twelve students race for three seats.
        conns = [as_student(s) for s in students]
        answers = race([
            (c, "select public.request_booking('cc-period', %s)", (f"cc-key-{i:04d}",))
            for i, c in enumerate(conns)
        ])
        won = [a for a in answers if a.get("outcome") == "requested"]
        lost = [a for a in answers if a.get("reason") == "no_seats"]
        held = conn.execute(
            "select count(*) from public.bookings where period_id = 'cc-period' "
            "and status = 'pending'").fetchone()[0]
        print(f"race for {QUOTA} seats by {STUDENTS} students: {len(won)} booked, "
              f"{len(lost)} told no seats, {held} seats held in the database")
        if control:
            if held > QUOTA:
                print(f"CONTROL OK: without the lock the database was overbooked ({held} > {QUOTA})")
            else:
                print("CONTROL INCONCLUSIVE: no overbooking observed without the lock")
                ok = False
        elif not (len(won) == QUOTA and held == QUOTA and len(lost) == STUDENTS - QUOTA):
            print("FAIL: overbooking or a lost request")
            ok = False

        if not control:
            # 2. One student sends the same request eight times at once (a retry storm).
            conn.execute("delete from public.bookings where period_id = 'cc-period'")
            same = [as_student(students[1]) for _ in range(8)]
            answers = race([(c, "select public.request_booking('cc-period', 'cc-same-key-1')", ())
                            for c in same])
            ids = {a.get("booking_id") for a in answers}
            rows = conn.execute(
                "select count(*) from public.bookings where idempotency_key = 'cc-same-key-1'").fetchone()[0]
            print(f"same request sent 8 times at once: {rows} booking row(s), {len(ids)} distinct answer(s)")
            if rows != 1 or len(ids) != 1:
                print("FAIL: a repeated request created more than one booking or different answers")
                ok = False

            # 3. One student submits the same registration six times at once.
            conn.execute(
                "insert into public.registration_policies (center_id, academic_year_id, enabled, opens_on, "
                "closes_on, submission_limit) select 'cc-center', y.id, true, current_date - 1, "
                "current_date + 30, 10 from public.academic_years y "
                "where current_date between y.starts_on and y.ends_on")
            year = conn.execute(
                "select id from public.academic_years where current_date between starts_on and ends_on"
            ).fetchone()[0]
            subs = [as_student(students[2]) for _ in range(6)]
            form = json.dumps({"student_name": "Race Student", "grade_id": "secondary-3",
                               "area_id": "shoubra", "guardian_name": "Race Guardian",
                               "guardian_phone": "01012345678"})
            # Six different submissions (different keys) at the same instant.
            answers = race([(c, "select public.submit_registration('cc-center', %s, 'consent-v1', %s)",
                             (form, f"cc-reg-key-{i:04d}")) for i, c in enumerate(subs)])
            del year
            active = conn.execute(
                "select count(*) from public.registrations where center_id = 'cc-center' "
                "and status in ('pending', 'confirmed')").fetchone()[0]
            accepted = sum(1 for a in answers if a.get("outcome") == "accepted")
            print(f"registration submitted 6 times at once: {accepted} accepted, {active} active in the database")
            if active != 1 or accepted != 1:
                print("FAIL: more than one active registration")
                ok = False

            # 4. Maintenance (migration 27): two runs of a job at once, and a run
            # meeting a booking that a center is deciding at that moment.
            booking = conn.execute(
                "select id from public.bookings where idempotency_key = 'cc-same-key-1'").fetchone()[0]
            conn.execute("update public.bookings set hold_ends_at = now() - interval '1 hour' "
                         "where id = %s", (booking,))
            first, second = run_sql.connect(), run_sql.connect()
            first.autocommit = second.autocommit = False
            first.execute("select public.run_maintenance('prune_signals')").fetchone()  # holds its job lock
            overlap = second.execute("select public.run_maintenance('prune_signals')").fetchone()[0]
            second.commit()
            first.commit()
            print(f"two runs of a job at once: the second answered {overlap.get('outcome')!r}")
            if overlap.get("outcome") != "skipped":
                print("FAIL: overlapping maintenance runs")
                ok = False
            # A center holds the row (as decide_booking does with FOR UPDATE).
            first.execute("select 1 from public.bookings where id = %s for update", (booking,))
            started = time.monotonic()
            run = second.execute("select public.run_maintenance('expire_holds')").fetchone()[0]
            second.commit()
            waited = time.monotonic() - started
            untouched = conn.execute("select status from public.bookings where id = %s",
                                     (booking,)).fetchone()[0]
            first.rollback()
            run2 = second.execute("select public.run_maintenance('expire_holds')").fetchone()[0]
            second.commit()
            closed = conn.execute("select status, expired_hold from public.bookings where id = %s",
                                  (booking,)).fetchone()
            print(f"hold expiry while a center holds the booking: done in {waited:.2f} s, booking "
                  f"{untouched}; next run: {run2.get('outcome')}, booking {closed[0]} (expired {closed[1]})")
            if (run.get("outcome") != "done" or waited > 2 or untouched != "pending"
                    or closed != ("canceled", True)):
                print("FAIL: maintenance waited on, or raced with, a decision")
                ok = False
            first.close()
            second.close()

            # 5. Tickets (migration 31): the same QR scanned by eight staff
            # connections at the same instant is ONE check-in; two cash receipts
            # (migration 32) of 50 000 against a 50 000 price, with different
            # keys at the same instant, are ONE receipt; the same receipt sent
            # eight times is one row.
            conn.execute("update public.booking_periods set price_piasters = 50000 where id = 'cc-period'")
            conn.execute("delete from public.bookings where period_id = 'cc-period'")
            conn.execute("insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, "
                         "opens_on, price_piasters, quota, quota_confirmed_on, is_demo) values ('cc-period-now', "
                         "'cc-group', 'month', 'Now', current_date, current_date + 30, current_date - 1, 50000, 5, "
                         "current_date, true) on conflict do nothing")
            today = conn.execute("select public.cairo_today(public.app_now())").fetchone()[0]
            conn.execute("delete from public.period_sessions where period_id = 'cc-period-now'")
            conn.execute("insert into public.period_sessions (period_id, session_date, start_time, end_time) "
                         "select 'cc-period-now', public.cairo_today(now()), "
                         "date_trunc('minute', (now() at time zone 'Africa/Cairo'))::time - interval '3 minutes', "
                         "date_trunc('minute', (now() at time zone 'Africa/Cairo'))::time + interval '50 minutes'")
            start = conn.execute("select to_char(start_time, 'HH24:MI') from public.period_sessions "
                                 "where period_id = 'cc-period-now'").fetchone()[0]
            conn.execute("insert into public.bookings (student_id, period_id, status, hold_ends_at, "
                         "idempotency_key, is_demo) values (%s, 'cc-period-now', 'confirmed', now() + interval '1 day', "
                         "'cc-ticket-key-1', true)", (students[3],))
            booking = conn.execute("select id from public.bookings where idempotency_key = 'cc-ticket-key-1'"
                                   ).fetchone()[0]
            token = conn.execute("select public.ticket_token(%s, %s, %s::time)", (booking, today, start)).fetchone()[0]
            staff = [as_student(students[0]) for _ in range(8)]
            # Recording needs the confirmation of a preview (migration 35).
            preview = staff[0].execute("select public.center_scan_ticket('cc-center', %s)", (token,)).fetchone()[0]
            staff[0].commit()
            answers = race([(c, "select public.center_scan_ticket('cc-center', %s, %s)", (token, preview["confirm"]))
                            for c in staff])
            first_in = sum(1 for a in answers if a.get("outcome") == "checked_in")
            dup = sum(1 for a in answers if a.get("outcome") == "already_checked_in")
            rows = conn.execute("select count(*) from public.attendance_records where booking_id = %s",
                                (booking,)).fetchone()[0]
            events = conn.execute("select count(*) from public.attendance_events where booking_id = %s",
                                  (booking,)).fetchone()[0]
            print(f"one QR scanned 8 times at once: {first_in} check-in, {dup} duplicates, "
                  f"{rows} attendance row(s), {events} history row(s)")
            if first_in != 1 or dup != 7 or rows != 1 or events != 1:
                print("FAIL: a simultaneous scan was recorded more than once")
                ok = False
            pays = [as_student(students[0]) for _ in range(2)]
            answers = race([(pays[i], "select public.center_record_cash_payment('cc-center', %s, 50000, null, %s)",
                             (booking, f"cc-pay-diff-{i:04d}")) for i in range(2)])
            recorded = conn.execute("select count(*), coalesce(sum(amount_piasters), 0) from public.payment_records "
                                    "where booking_id = %s and status = 'recorded'", (booking,)).fetchone()
            print(f"two receipts of 50000 against a 50000 price at once: {recorded[0]} recorded, total {recorded[1]}")
            if recorded[0] != 1 or recorded[1] != 50000:
                print("FAIL: a booking was paid beyond its price")
                ok = False
            conn.execute("delete from public.payment_records where booking_id = %s", (booking,))
            conn.execute("update public.bookings set payment_status = 'not_applicable' where id = %s", (booking,))
            same = [as_student(students[0]) for _ in range(8)]
            answers = race([(c, "select public.center_record_cash_payment('cc-center', %s, 20000, null, 'cc-pay-same-0001')",
                             (booking,)) for c in same])
            rows = conn.execute("select count(*) from public.payment_records where booking_id = %s",
                                (booking,)).fetchone()[0]
            print(f"the same receipt sent 8 times at once: {rows} row(s)")
            if rows != 1:
                print("FAIL: a repeated receipt was recorded more than once")
                ok = False
    finally:
        if control:
            # Put the real functions back (this recreates the whole test database,
            # so there is nothing left to clean up).
            conn.close()
            run_sql.reset()
        else:
            cleanup(conn)
    print("CONCURRENCY TESTS PASSED" if ok else "CONCURRENCY TESTS FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
