"""Isolated fixtures for reviewing the apps against the LOCAL test database.

    python supabase/local-postgres/run_sql.py reset
    python supabase/local-postgres/review_fixtures.py

Every name starts with "Fixture". These rows are not demo-flagged, so that the
real-class booking rules can be exercised; the platform booking switch is turned
on HERE ONLY. Nothing in this file can reach a hosted project.
"""

import json

import run_sql

ACCOUNTS = ("admin", "center", "othercenter", "teacher", "student", "student2", "outsider")


def uid(who):
    return "00000000-0000-4000-8000-%012d" % (ACCOUNTS.index(who) + 1)


def main():
    conn = run_sql.connect()
    q = conn.execute
    born = "2010-03-01"
    for who in ACCOUNTS:
        meta = {"full_name": f"Fixture {who.title()}"}
        if who.startswith("student"):
            meta = {"account_kind": "student", "first_name": "Fixture", "second_name": "Review",
                    "last_name": who.title(), "date_of_birth": born, "area_id": "shoubra",
                    "system_id": "thanaweya-amma", "grade_id": "secondary-3",
                    "track_id": "ta-science", "whatsapp_number": "01000000000"}
        q("insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)"
          " values (%s, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', %s, now(), %s)",
          (uid(who), f"fixture-{who}@example.test", json.dumps(meta)))

    q("insert into public.centers (id, name, status, verification_status) values"
      " ('fx-center', 'Fixture Learning Center', 'published', 'verified'),"
      " ('fx-other', 'Fixture Other Center', 'published', 'verified')")
    q("insert into public.branches (id, center_id, name, area_id, address, status, verified_on) values"
      " ('fx-branch', 'fx-center', 'Fixture Shoubra Branch', 'shoubra', 'Fixture address 1', 'published', current_date),"
      " ('fx-other-branch', 'fx-other', 'Fixture Other Branch', 'ain-shams', 'Fixture address 2', 'published', current_date)")
    q("insert into public.teachers (id, name, main_subject_id, about, status, verification_status) values"
      " ('fx-teacher', 'Fixture Teacher', 'physics', 'A fictional teacher used to review the applications.',"
      " 'published', 'verified')")
    q("insert into public.teacher_center_affiliations (teacher_id, center_id, status)"
      " values ('fx-teacher', 'fx-center', 'active')")
    q("insert into public.role_grants (account_id, role, admin_level) values (%s, 'thanawia_admin', 'owner')",
      (uid("admin"),))
    q("insert into public.role_grants (account_id, role, center_id) values"
      " (%s, 'center_owner', 'fx-center'), (%s, 'center_owner', 'fx-other')",
      (uid("center"), uid("othercenter")))
    q("insert into public.role_grants (account_id, role, teacher_id) values (%s, 'teacher', 'fx-teacher')",
      (uid("teacher"),))
    q("update public.teachers set account_id = %s where id = 'fx-teacher'", (uid("teacher"),))
    q("insert into public.center_agreements (center_id, reference, signed_on, effective_from, recorded_by)"
      " values ('fx-center', 'FIXTURE-CENTER', current_date - 30, current_date - 30, %s)", (uid("admin"),))
    q("insert into public.teacher_agreements (teacher_id, reference, signed_on, effective_from, recorded_by)"
      " values ('fx-teacher', 'FIXTURE-TEACHER', current_date - 30, current_date - 30, %s)", (uid("admin"),))
    q("update public.platform_flags set real_bookings_enabled = true")

    year = q("select id from public.academic_years where current_date between starts_on and ends_on").fetchone()[0]
    classes = (
        ("fx-class-a", "Fixture group A", 20000, "sunday", "18:00", "20:00", 8),
        ("fx-class-b", "Fixture group B (one seat)", 25000, "monday", "16:00", "18:00", 1),
        ("fx-class-c", "Fixture group C", 30000, "wednesday", "17:00", "19:00", 6),
    )
    for oid, label, price, day, start, end, quota in classes:
        q("insert into public.offerings (id, teacher_id, branch_id, subject_id, group_label, price_piasters,"
          " price_unit, price_verified_on, verified_on, status, system_id, track_scope, academic_year_id,"
          " classified_at) values (%s, 'fx-teacher', 'fx-branch', 'physics', %s, %s, 'per_session',"
          " current_date, current_date, 'published', 'thanaweya-amma', 'all', %s, now())",
          (oid, label, price, year))
        q("insert into public.offering_grades (offering_id, grade_id) values (%s, 'secondary-3')", (oid,))
        q("insert into public.schedule_slots (offering_id, day, start_time, end_time) values (%s, %s, %s, %s)",
          (oid, day, start, end))
        period = f"{oid}-p"
        q("insert into public.booking_periods (id, offering_id, kind, label, starts_on, ends_on, opens_on,"
          " price_piasters, quota, quota_confirmed_on, bookings_open) values (%s, %s, 'month',"
          " 'Fixture month', current_date + 10, current_date + 38, current_date - 1, %s, %s, current_date, true)",
          (period, oid, price * 4, quota))
        for week in range(4):
            q("insert into public.period_sessions (period_id, session_date, start_time, end_time)"
              " values (%s, current_date + %s, %s, %s)", (period, 10 + 7 * week, start, end))
        q("insert into public.group_booking_settings (offering_id, bookings_enabled, requires_registration,"
          " agreement_reference) values (%s, true, false, 'FIXTURE-CENTER')", (oid,))

    # Group A stays closed (the administrator opens it during the review). Group B
    # is open and its single seat is taken. Group C is paused.
    for oid, state in (("fx-class-b", "open"), ("fx-class-c", "paused")):
        q("insert into public.class_booking_authorizations (offering_id, state, reason, updated_by)"
          " values (%s, %s, 'Fixture setup', %s)", (oid, state, uid("admin")))
    q("select set_config('request.jwt.claims', %s, false)",
      (json.dumps({"sub": uid("student2"), "role": "authenticated"}),))
    made = q("select public.request_booking('fx-class-b-p', 'fixture-key-0001')").fetchone()[0]
    print("  seat in group B:", made.get("outcome"), made.get("reason", ""))
    q("select set_config('request.jwt.claims', '', false)")
    for row in q("select o.id, s.state from public.offerings o, lateral"
                 " public.class_booking_states(o.teacher_id) s where o.id = s.offering_id"
                 " and o.teacher_id = 'fx-teacher' order by 1"):
        print("  ", *row)
    print("fixtures ready: fixture-<%s>@example.test" % "|".join(ACCOUNTS))


if __name__ == "__main__":
    main()
