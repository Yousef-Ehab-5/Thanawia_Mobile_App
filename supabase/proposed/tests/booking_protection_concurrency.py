"""A booking request and a class edit at the same moment, on two real connections.

    set THANAWIA_PROPOSED=supabase/proposed/20261209000050_booking_protection.sql
    python supabase/local-postgres/run_sql.py reset
    python supabase/proposed/tests/booking_protection_concurrency.py

In each case the first connection keeps its transaction open; the second must
WAIT for it and then decide with what the first one wrote. Without migration 50
the "booking first" cases fail, because the edit goes through. Local test
database only; everything it creates starts with "cc-" and is removed.
"""

import os
import sys
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "local-postgres"))
import concurrency_test as base  # noqa: E402

REQUEST = ("select public.request_booking('cc-period', %s)", ("cc-key-protect-1",))
PRICE = (
    "select public.center_save_period('cc-group', 'cc-period', 'month', 'Race', current_date + 10, "
    "current_date + 40, current_date - 1, 60000, 3, true)",
    (),
)
TIMES = (
    "select public.center_set_slots('cc-group', "
    "'[{\"day\":\"sunday\",\"start\":\"10:00\",\"end\":\"11:00\"}]'::jsonb)",
    (),
)


def second_waits(first, second):
    """Runs `first` without committing, then `second`; returns both answers and
    whether the second had to wait."""
    first_conn, first_call = first
    second_conn, second_call = second
    first_answer = first_conn.execute(*first_call).fetchone()[0]
    answer = {}

    def run():
        try:
            answer["value"] = second_conn.execute(*second_call).fetchone()[0]
            second_conn.commit()
        except Exception as error:  # noqa: BLE001
            second_conn.rollback()
            answer["value"] = {"error": str(error).splitlines()[0]}

    thread = threading.Thread(target=run)
    thread.start()
    thread.join(1.5)
    waited = thread.is_alive()
    first_conn.commit()
    thread.join(30)
    return first_answer, answer.get("value"), waited


def case(label, booking_first, edit):
    admin = base.admin()
    base.cleanup(admin)
    students = base.setup(admin)
    # Student 0 is the center owner of the fixture.
    owner = base.as_student(students[0])
    student = base.as_student(students[1])
    booking = (student, REQUEST)
    editing = (owner, edit)
    try:
        if booking_first:
            requested, edited, waited = second_waits(booking, editing)
        else:
            edited, requested, waited = second_waits(editing, booking)
        price = admin.execute(
            "select price_piasters from public.booking_periods where id = 'cc-period'").fetchone()[0]
        ok = waited and requested.get("outcome") == "requested"
        if booking_first:
            ok = ok and edited.get("reason") in ("price_committed", "times_committed") and price == 50000
        else:
            ok = ok and edited.get("outcome") == "saved"
        print(f"{'ok  ' if ok else 'FAIL'} {label}: waited={waited} request={requested.get('outcome')} "
              f"edit={edited.get('reason') or edited.get('outcome')} price={price}")
        return ok
    finally:
        owner.close()
        student.close()
        base.cleanup(admin)
        admin.close()


def main():
    results = [
        case("booking first, then a price change", True, PRICE),
        case("booking first, then new weekly times", True, TIMES),
        case("price change first, then a booking", False, PRICE),
        case("new weekly times first, then a booking", False, TIMES),
    ]
    print("ALL OK" if all(results) else "SOME FAILED")
    sys.exit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
