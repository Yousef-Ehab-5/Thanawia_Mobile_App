"""Prepares the LOCAL test database for the end-to-end journey on the emulator,
and prints the token the app needs. Development only; synthetic data only.

    python supabase/local-postgres/dev_demo_journey.py

It rebuilds the local database (migrations, local test support), loads the
synthetic catalog and booking seeds (every row is_demo = true), creates the
development student (fixed id, matching the app's DEV_SIGNED_IN_DEMO account) and
makes that same account a center operator of the DEMO centers only, so the
journey's "approve" steps can be done in the app's Center staff console. Real
(non-demo) centers are never touched, and real groups stay closed.

Then start the local REST API (see README.md) and build the app with the printed
--dart-define values.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import run_sql  # noqa: E402
from dev_token import token  # noqa: E402

DEV_STUDENT = "00000000-0000-4000-8000-00000000d001"


def main():
    conn, ok = run_sql.reset()
    for name in ("dev_demo_catalog.sql", "dev_demo_booking.sql"):
        ok = run_sql.run_file(conn, os.path.join(run_sql.ROOT, "supabase/seed", name)) and ok
    meta = json.dumps({
        "first_name": "Mariam", "second_name": "Adel", "last_name": "Hassan",
        "date_of_birth": "2010-05-03", "area_id": "shoubra", "system_id": "thanaweya-amma",
        "grade_id": "secondary-3", "track_id": "ta-science"})
    conn.execute(
        "insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data) "
        "values (%s, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', "
        "'demo.student@example.test', %s)",
        (DEV_STUDENT, meta),
    )
    # Operator of the DEMO centers only (never a real center).
    n = conn.execute(
        "insert into public.role_grants (account_id, role, center_id) "
        "select %s, 'center_owner', c.id from public.centers c where c.is_demo returning id",
        (DEV_STUDENT,),
    ).fetchall()
    print(f"development student {DEV_STUDENT}: operator of {len(n)} demo centers")
    if not ok:
        sys.exit("setup failed")
    print("\nBuild the app with:")
    print("  --dart-define=CATALOG_MODE=fixtures")
    print("  --dart-define=CATALOG_REST_URL=http://10.0.2.2:3000")
    print("  --dart-define=BOOKING_SOURCE=server")
    print("  --dart-define=DEV_SIGNED_IN_DEMO=true")
    print(f"  --dart-define=DEV_REST_TOKEN={token(DEV_STUDENT)}")


if __name__ == "__main__":
    main()
