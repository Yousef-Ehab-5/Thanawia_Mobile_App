"""Runs Thanawia SQL files on a local, throw-away PostgreSQL (not Supabase).

    python supabase/local-postgres/run_sql.py reset
    python supabase/local-postgres/run_sql.py file supabase/tests/accounts_test.sql
    python supabase/local-postgres/run_sql.py all          # reset, migrations, seed, every SQL test
    python supabase/local-postgres/run_sql.py json "select ..." out.json

It talks to the server named by the environment (defaults: 127.0.0.1:54399, user
postgres, database thanawia_test). It refuses any other host than this computer,
so it can never touch the hosted project. See README.md in this folder.
Needs: pip install "psycopg[binary]".
"""

import glob
import json
import os
import sys

import psycopg

HOST = os.environ.get("THANAWIA_PG_HOST", "127.0.0.1")
PORT = os.environ.get("THANAWIA_PG_PORT", "54399")
USER = os.environ.get("THANAWIA_PG_USER", "postgres")
DB = os.environ.get("THANAWIA_PG_DB", "thanawia_test")
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

if HOST not in ("127.0.0.1", "localhost"):
    sys.exit("Refusing to run: only a PostgreSQL on this computer is accepted.")


def connect(db=DB):
    conn = psycopg.connect(
        host=HOST, port=PORT, user=USER, dbname=db, autocommit=True
    )
    conn.add_notice_handler(
        lambda n: print("  NOTICE:", n.message_primary or n.message_primary)
    )
    return conn


def run_text(conn, sql, label):
    """Runs a whole file with the simple query protocol (several statements)."""
    result = conn.pgconn.exec_(sql.encode("utf-8"))
    status = result.status
    if status in (psycopg.pq.ExecStatus.FATAL_ERROR, psycopg.pq.ExecStatus.BAD_RESPONSE):
        msg = result.error_message.decode("utf-8", "replace").strip()
        print(f"FAIL {label}\n  {msg}")
        # Leave the connection usable for the next file.
        conn.pgconn.exec_(b"rollback")
        return False
    print(f"ok   {label}")
    return True


def run_file(conn, path):
    with open(path, encoding="utf-8") as handle:
        return run_text(conn, handle.read(), os.path.relpath(path, ROOT))


def proposed():
    return [p for p in os.environ.get("THANAWIA_PROPOSED", "").split(",") if p]


def reset():
    admin = connect("postgres")
    admin.execute(f'drop database if exists "{DB}" with (force)')
    admin.execute(f'create database "{DB}"')
    admin.close()
    conn = connect()
    ok = run_file(conn, os.path.join(ROOT, "supabase/local-postgres/stubs.sql"))
    for path in sorted(glob.glob(os.path.join(ROOT, "supabase/migrations/*.sql"))):
        ok = run_file(conn, path) and ok
    # Migrations still awaiting approval, only when named: comma-separated paths.
    for path in proposed():
        ok = run_file(conn, os.path.join(ROOT, path)) and ok
    # Local test support (movable clock, contract scenarios). Never a migration.
    ok = run_file(conn, os.path.join(ROOT, "supabase/local-postgres/test_support.sql")) and ok
    return conn, ok


# What the app asks the database API for, one query per table (see
# lib/data/listings/supabase_listings_repository.dart), run as the anonymous
# visitor so only what the public may see is exported, in the JSON shape the API
# returns (dates as text, times as HH:MM:SS, embedded grades and slots).
CATALOG_QUERIES = {
    "subjects": "select to_jsonb(t) from (select id,name,curriculum_order,icon_key from public.subjects order by id) t",
    "areas": "select to_jsonb(t) from (select id,name,governorate,sort_order from public.areas order by id) t",
    "grades": "select to_jsonb(t) from (select id,name,level from public.grades order by id) t",
    "centers": "select to_jsonb(t) from (select id,name,description,cover_path,status,is_demo from public.centers order by id) t",
    "branches": "select to_jsonb(t) from (select id,center_id,name,area_id,address,opening_information,sort_order,verified_on,status,is_demo from public.branches order by id) t",
    "teachers": "select to_jsonb(t) from (select id,name,main_subject_id,about,photo_path,status,is_demo from public.teachers order by id) t",
    "offerings": """select to_jsonb(t) from (
        select o.id,o.teacher_id,o.branch_id,o.subject_id,o.group_label,o.price_piasters,
               o.price_unit,o.price_verified_on,o.verified_on,o.center_handles_inquiries,
               o.status,o.is_demo,
               coalesce((select jsonb_agg(jsonb_build_object('grade_id', g.grade_id) order by g.grade_id)
                           from public.offering_grades g where g.offering_id = o.id), '[]'::jsonb) as offering_grades,
               coalesce((select jsonb_agg(jsonb_build_object('day', s.day, 'start_time', s.start_time,
                           'end_time', s.end_time, 'valid_from', s.valid_from, 'valid_until', s.valid_until)
                           order by s.day, s.start_time)
                           from public.schedule_slots s where s.offering_id = o.id), '[]'::jsonb) as schedule_slots
          from public.offerings o order by o.id) t""",
    "contact_channels": "select to_jsonb(t) from (select id,teacher_id,center_id,branch_id,kind,phone_number,verified_on from public.contact_channels order by id) t",
}


def export_catalog(out_path):
    """Exports the catalog as the anonymous visitor sees it."""
    conn = connect()
    conn.execute("set role anon")
    result = {}
    for table, query in CATALOG_QUERIES.items():
        result[table] = [r[0] for r in conn.execute(query).fetchall()]
    conn.execute("reset role")
    with open(out_path, "w", encoding="utf-8") as out:
        json.dump(result, out, indent=1, sort_keys=True, default=str)
        out.write("\n")
    print("exported", {k: len(v) for k, v in result.items()}, "->", out_path)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "all"
    if cmd == "reset":
        _, ok = reset()
        sys.exit(0 if ok else 1)
    if cmd == "file":
        conn = connect()
        sys.exit(0 if run_file(conn, sys.argv[2]) else 1)
    if cmd == "json":
        conn = connect()
        rows = conn.execute(sys.argv[2]).fetchall()
        with open(sys.argv[3], "w", encoding="utf-8") as out:
            json.dump([r[0] for r in rows], out, default=str)
        return
    if cmd == "export-catalog":
        export_catalog(sys.argv[2])
        return
    if cmd == "all":
        conn, ok = reset()
        for name in ("dev_demo_catalog.sql", "dev_demo_booking.sql"):
            seed = os.path.join(ROOT, "supabase/seed", name)
            if os.path.exists(seed):
                ok = run_file(conn, seed) and ok
        tests = sorted(glob.glob(os.path.join(ROOT, "supabase/tests/*.sql")))
        if proposed():
            tests += sorted(glob.glob(os.path.join(ROOT, "supabase/proposed/tests/*.sql")))
        for path in tests:
            ok = run_file(conn, path) and ok
        print("ALL OK" if ok else "SOME FAILED")
        sys.exit(0 if ok else 1)
    sys.exit("unknown command: " + cmd)


if __name__ == "__main__":
    main()
