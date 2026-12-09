"""Single sessions and packages racing for the SAME lectures, on real connections.

    python supabase/local-postgres/run_sql.py reset
    python supabase/local-postgres/booking_packages_concurrency.py

Migration 55 counts one seat per lecture, whichever package a booking came through.
These cases start many students at one instant (a barrier) and then read the
database itself, not the answers, to prove no lecture is ever over capacity.
    python supabase/local-postgres/booking_packages_concurrency.py --no-lock
        control: removes the class lock from request_booking and expects the
        race to be LOST (an over-full lecture), proving the test can see it.

Local test database only; everything starts with "cc-" and is removed.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import concurrency_test as base  # noqa: E402

OFFSET = (10, 17, 24)  # days from today: the three lectures of the class


def add_packages(conn):
    """cc-period (older, one lecture), a single session and a three-lecture month,
    all sharing the first lecture of the class (capacity 3)."""
    conn.execute(
        "insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on, "
        "price_piasters, quota, quota_confirmed_on) values "
        "('cc-single', 'cc-group', 'lecture', 'Single', current_date + 10, current_date + 10, current_date - 1, "
        "15000, 3, current_date), "
        "('cc-month', 'cc-group', 'month', 'Month', current_date + 10, current_date + 24, current_date - 1, "
        "45000, 3, current_date)")
    conn.execute(
        "insert into public.period_sessions values "
        "('cc-single', current_date + 10, '18:00', '19:30'), "
        "('cc-month', current_date + 10, '18:00', '19:30'), "
        "('cc-month', current_date + 17, '18:00', '19:30'), "
        "('cc-month', current_date + 24, '18:00', '19:30')")


def held_per_lecture(conn):
    """The number of live holds (pending, unexpired, or confirmed) on each lecture."""
    rows = conn.execute(
        "select s.session_date - current_date, count(distinct b.id) "
        "from public.period_sessions s "
        "join public.bookings b on b.period_id = s.period_id "
        "where s.period_id in ('cc-period', 'cc-single', 'cc-month') "
        "  and (b.status = 'confirmed' or (b.status = 'pending' and b.hold_ends_at > now())) "
        "group by 1 order by 1").fetchall()
    return {int(day): int(n) for day, n in rows}


def outcomes(answers):
    result = {}
    for a in answers:
        if isinstance(a, dict) and "outcome" in a:
            key = a["outcome"] + (":" + a["reason"] if a.get("reason") else "")
        else:
            key = str(a)
        result[key] = result.get(key, 0) + 1
    return result


def remove_lock(conn):
    """Control experiment: request_booking without the class and package locks."""
    with open(os.path.join(base.ROOT, "supabase/migrations/20261209000055_booking_packages.sql"),
              encoding="utf-8") as f:
        sql = f.read()
    start = sql.index("create function public.request_booking(")
    end = sql.index("create or replace function public.decide_booking_checked")
    body = sql[start:end].replace("create function", "create or replace function", 1)
    body = body.replace("perform 1 from public.offerings o where o.id = v_offering for no key update;", "")
    body = body.replace("where id = p_period_id for update;", "where id = p_period_id;", 1)
    body = body.replace("  select * into avail from public.period_availability(p.id, at_time);",
                        "  select * into avail from public.period_availability(p.id, at_time);\n"
                        "  perform pg_sleep(0.3);", 1)
    assert "no key update" not in body and "pg_sleep" in body
    conn.execute(body)


def main():
    control = "--no-lock" in sys.argv
    conn = base.admin()
    base.cleanup(conn)
    if control:
        remove_lock(conn)
    students = base.setup(conn)
    add_packages(conn)
    failures = []

    # 1. Twelve students, four on each package, all at once: three seats at the
    #    first lecture, so exactly three succeed, however they are mixed.
    packages = ["cc-period", "cc-single", "cc-month"]
    calls = []
    for i, sid in enumerate(students):
        c = base.as_student(sid)
        calls.append((c, "select public.request_booking(%s, %s)", (packages[i % 3], f"cc-pk-key-{i}")))
    answers = base.race(calls)
    for c, _, _ in calls:
        c.close()
    got = outcomes(answers)
    held = held_per_lecture(conn)
    print(f"12 students on 3 overlapping packages for 3 seats: {got}; held per lecture {held}")
    if got.get("requested") != 3 or held.get(10) != 3 or any(n > 3 for n in held.values()):
        failures.append("overbooked or under-filled the shared lecture")
    if got.get("refused:no_seats", 0) != 9:
        failures.append("the others were not told 'no seats'")

    # 2. One student sends three requests for three packages that share a lecture:
    #    exactly one entitlement may result.
    base.cleanup(conn)
    students = base.setup(conn)
    add_packages(conn)
    sid = students[1]
    calls = []
    for i, p in enumerate(packages):
        calls.append((base.as_student(sid), "select public.request_booking(%s, %s)", (p, f"cc-same-key-{i}")))
    answers = base.race(calls)
    for c, _, _ in calls:
        c.close()
    got = outcomes(answers)
    n = conn.execute(
        "select count(*) from public.bookings where student_id = %s and status in ('pending', 'confirmed')",
        (sid,)).fetchone()[0]
    print(f"one student, three overlapping packages at once: {got}; {n} live booking(s)")
    if n != 1 or got.get("requested") != 1:
        failures.append("one student got more than one entitlement to a lecture")

    # 3. The same package request sent eight times with one key: one booking.
    base.cleanup(conn)
    students = base.setup(conn)
    add_packages(conn)
    sid = students[2]
    calls = [(base.as_student(sid), "select public.request_booking(%s, %s)", ("cc-month", "cc-one-key"))
             for _ in range(8)]
    answers = base.race(calls)
    for c, _, _ in calls:
        c.close()
    n = conn.execute("select count(*) from public.bookings where student_id = %s", (sid,)).fetchone()[0]
    ids = {a.get("booking_id") for a in answers if isinstance(a, dict)}
    print(f"one package request sent 8 times at once: {n} booking(s), {len(ids)} distinct id(s)")
    if n != 1 or len(ids) != 1:
        failures.append("a repeated request made more than one booking")

    # 4. A booking and a cancellation by the center at the same time never leave a
    #    seat counted twice or lost: after both, holds equal the live bookings.
    base.cleanup(conn)
    students = base.setup(conn)
    add_packages(conn)
    first = base.as_student(students[3])
    booking = first.execute("select public.request_booking('cc-month', 'cc-key-three')").fetchone()[0]
    first.commit()
    first.close()
    calls = [(base.as_student(s), "select public.request_booking(%s, %s)", ("cc-single", f"cc-key-single-{i}"))
             for i, s in enumerate(students[4:9])]
    cancel = base.as_student(students[3])
    calls.append((cancel, "select public.cancel_booking(%s::uuid)", (booking["booking_id"],)))
    answers = base.race(calls)
    for c, _, _ in calls:
        c.close()
    held = held_per_lecture(conn)
    live = conn.execute(
        "select count(*) from public.bookings where status in ('pending', 'confirmed') "
        "and (status = 'confirmed' or hold_ends_at > now())").fetchone()[0]
    print(f"five singles racing a cancellation of a month: held per lecture {held}, live bookings {live}")
    if any(n > 3 for n in held.values()) or held.get(10, 0) != live:
        failures.append("a cancellation and new requests miscounted the shared lecture")

    base.cleanup(conn)
    if control:
        if failures:
            print("CONTROL: the race was lost without the lock, as expected: " + "; ".join(failures))
            print("(run `run_sql.py reset` to restore the real function)")
            return
        print("CONTROL FAILED: the race was not lost without the lock; the test cannot see the problem")
        sys.exit(1)
    if failures:
        print("FAILED: " + "; ".join(failures))
        sys.exit(1)
    print("PACKAGE CONCURRENCY TESTS PASSED")


if __name__ == "__main__":
    main()
