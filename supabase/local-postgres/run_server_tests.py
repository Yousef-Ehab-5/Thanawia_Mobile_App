"""Runs the Flutter server tests, each group on its own database and its own API.

    python supabase/local-postgres/run_server_tests.py              # every group
    python supabase/local-postgres/run_server_tests.py catalog      # one group
    python supabase/local-postgres/run_server_tests.py booking

For each group it creates a new database (stubs, migrations, test support, then
the group's own rows), starts a PostgREST on a free port with a signing secret
made for this run only, runs that group's test files, stops the PostgREST and
drops the database. No group can see another group's rows, whatever the order.

Needs the local PostgreSQL of README.md running, and:
  THANAWIA_POSTGREST  path of postgrest.exe
                      (default D:/Thanawia_tools/postgrest/artifacts/postgrest-windows-x64/postgrest.exe)
  THANAWIA_FLUTTER    path of flutter.bat (default C:/Developement/flutter/bin/flutter.bat)
Only this computer is ever contacted (run_sql.py refuses any other database host).
"""

import os
import secrets
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_sql  # noqa: E402  (also refuses a database that is not local)

POSTGREST = os.environ.get(
    "THANAWIA_POSTGREST",
    "D:/Thanawia_tools/postgrest/artifacts/postgrest-windows-x64/postgrest.exe",
)
FLUTTER = os.environ.get("THANAWIA_FLUTTER", "C:/Developement/flutter/bin/flutter.bat")

GROUPS = {
    "catalog": {
        "rows": ["supabase/local-postgres/real_catalog_rows.sql"],
        "tests": ["test/supabase_integration/local_real_catalog_test.dart"],
    },
    "booking": {
        "rows": [],
        "tests": [
            "test/supabase_integration/local_registration_booking_contract_test.dart",
            "test/supabase_integration/local_booking_packages_test.dart",
            "test/supabase_integration/local_student_isolation_test.dart",
        ],
    },
}


def free_port():
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        return probe.getsockname()[1]


def wait_until_ready(url, process, seconds=60):
    """A table read answers 200 once the API has loaded the schema."""
    deadline = time.time() + seconds
    while time.time() < deadline:
        if process.poll() is not None:
            return False
        try:
            with urllib.request.urlopen(url + "/subjects?select=id&limit=1", timeout=5) as reply:
                if reply.status == 200:
                    return True
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            pass
        time.sleep(0.5)
    return False


def build_database(name, rows):
    run_sql.DB = name
    original = run_sql.connect
    # run_sql.connect() binds the default database name when it is defined.
    run_sql.connect = lambda db=None: original(db or name)
    try:
        conn, ok = run_sql.reset()
        for path in rows:
            ok = run_sql.run_file(conn, os.path.join(run_sql.ROOT, path)) and ok
        conn.close()
    finally:
        run_sql.connect = original
    return ok


def drop_database(name):
    admin = run_sql.connect("postgres")
    admin.execute(f'drop database if exists "{name}" with (force)')
    admin.close()


def run_group(name, group):
    database = f"thanawia_srv_{name}"
    print(f"\n=== {name}: database {database}", flush=True)
    if not build_database(database, group["rows"]):
        print(f"FAIL {name}: the database could not be built")
        return False

    port = free_port()
    url = f"http://127.0.0.1:{port}"
    secret = secrets.token_hex(32)
    with tempfile.TemporaryDirectory() as folder:
        config = os.path.join(folder, "postgrest.conf")
        with open(config, "w", encoding="utf-8") as out:
            out.write(
                f'db-uri = "postgres://{run_sql.USER}@{run_sql.HOST}:{run_sql.PORT}/{database}"\n'
                'db-schemas = "public,test_support"\n'
                'db-anon-role = "anon"\n'
                'db-pre-request = "test_support.pre_request"\n'
                'server-host = "127.0.0.1"\n'
                f"server-port = {port}\n"
                "db-max-rows = 1000\n"
                f'jwt-secret = "{secret}"\n'
            )
        log_path = os.path.join(folder, "postgrest.log")
        with open(log_path, "w", encoding="utf-8") as log:
            api = subprocess.Popen([POSTGREST, config], stdout=log, stderr=subprocess.STDOUT)
            try:
                if not wait_until_ready(url, api):
                    log.flush()
                    with open(log_path, encoding="utf-8", errors="replace") as text:
                        print(text.read()[-2000:])
                    print(f"FAIL {name}: the local API did not become ready")
                    return False
                env = dict(os.environ)
                env["THANAWIA_TEST_REST_URL"] = url
                env["THANAWIA_TEST_JWT_SECRET"] = secret
                result = subprocess.run(
                    [FLUTTER, "test", "--concurrency=1", *group["tests"]],
                    cwd=run_sql.ROOT,
                    env=env,
                )
                return result.returncode == 0
            finally:
                api.terminate()
                api.wait(timeout=20)
                drop_database(database)


def main():
    names = sys.argv[1:] or list(GROUPS)
    unknown = [n for n in names if n not in GROUPS]
    if unknown:
        sys.exit("unknown group: " + ", ".join(unknown))
    results = {name: run_group(name, GROUPS[name]) for name in names}
    print()
    for name, ok in results.items():
        print(("PASSED " if ok else "FAILED ") + name)
    sys.exit(0 if all(results.values()) else 1)


if __name__ == "__main__":
    main()
