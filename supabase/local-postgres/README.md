# Running the Thanawia SQL on a local PostgreSQL (no Docker)

A throw-away database on this computer for developing and testing the migrations,
the SQL tests and the catalog. **It is not Supabase.** It is a plain PostgreSQL 17
with small stand-ins (`stubs.sql`) for the Supabase parts our SQL uses: the roles
`anon`, `authenticated` and `service_role`, `auth.users`, `auth.sessions`,
`auth.uid()`, `auth.jwt()` and the `storage` tables. Real Supabase behaviour (the
Auth service, Storage API, hosted defaults) is checked separately against the
hosted project or the Docker stack (`supabase/README.md`).

Everything here refuses any host other than this computer.

## One-time setup (Windows, nothing is installed system-wide)

1. Download `embedded-postgres-binaries-windows-amd64-17.2.0.jar` from Maven Central
   (`io.zonky.test.postgres`), unzip it, then extract the `.txz` inside (a `tar` or
   Python `lzma` + `tarfile`) into a folder **outside the repository**, for example
   `D:\Thanawia_tools\pg17` (it contains `bin\postgres.exe`, `initdb.exe`, `pg_ctl.exe`).
2. `initdb.exe -D data -U postgres -A trust -E UTF8`, then start it on port 54399:
   `pg_ctl.exe -D data -o "-p 54399" start`.
   If Windows refuses the port ("could not bind ... Permission denied"), start on another one and set
   `THANAWIA_PG_PORT` (and the port in `postgrest.conf`'s `db-uri`) to match.
3. `pip install "psycopg[binary]"`.

## Commands

```
python supabase/local-postgres/run_sql.py all
```
resets the database `thanawia_test`, applies `stubs.sql`, every migration in order,
the synthetic seed, and runs every file in `supabase/tests/` (each prints its
"... tests passed" notice or the first failure). Also:

```
python supabase/local-postgres/run_sql.py reset                      # database + stubs + migrations
python supabase/local-postgres/run_sql.py file <path-to.sql>         # run one file
python supabase/local-postgres/run_sql.py export-catalog <out.json>  # the catalog as the anonymous visitor sees it
```

`test/fixtures/catalog/anon_view.json` is produced by `export-catalog` after the seed
is loaded. The Dart test `test/data/catalog/catalog_rows_test.dart` decodes it, so the
app's mapping is checked against **real PostgreSQL output** (dates as text, times as
`HH:MM:SS`, embedded grades and slots), not against my idea of it.

## Server tests (Flutter against the local database and API)

```
python supabase/local-postgres/run_server_tests.py              # both groups
python supabase/local-postgres/run_server_tests.py catalog      # real-catalog rules (5 tests)
python supabase/local-postgres/run_server_tests.py booking      # booking contract and isolation (38 tests)
```

Each group gets **its own new database and its own PostgREST** on a free port, with a
signing secret made for that run; both are removed afterwards. The groups must not share
a database: the catalog group's extra centers and the booking group's scenarios change
each other's results. Use this runner instead of pointing `flutter test` at a long-running
API.

## The race tests (overbooking, double submission)

```
python supabase/local-postgres/concurrency_test.py            # 12 students race for 3 seats, retry storms, double registration
python supabase/local-postgres/concurrency_test.py --no-lock  # control: same race without the period lock; must overbook
python supabase/local-postgres/booking_packages_concurrency.py            # overlapping packages share one seat count per lecture
python supabase/local-postgres/booking_packages_concurrency.py --no-lock  # control; run `run_sql.py reset` afterwards
```

Each simulated student is its own database connection, started at the same instant.
The control run proves the test can see overbooking; it rebuilds the test database
afterwards.

If Windows blocks the compiled Postgres driver ("An Application Control policy has
blocked this file"), use its pure-Python mode with the PostgreSQL `libpq.dll`:
`set PSYCOPG_IMPL=python` and put the PostgreSQL `bin` folder on `PATH`.

## Seeing the app read the catalog from it (optional)

PostgREST (the database REST layer Supabase uses) can serve this database to the app:

1. Download `postgrest-v12.2.3-windows-x64.zip` from the PostgREST releases to a folder
   outside the repository. It needs `libpq.dll`: put the PostgreSQL `bin` folder on `PATH`.
2. A `postgrest.conf`: `db-uri = "postgres://postgres@127.0.0.1:54399/thanawia_test"`,
   `db-schemas = "public"`, `db-anon-role = "anon"`, `server-host = "127.0.0.1"`,
   `server-port = 3000`.
3. Build the app with the development switches (debug builds only; the debug manifest
   allows plain http for this):

   ```
   flutter build apk --debug --dart-define=CATALOG_MODE=fixtures --dart-define=CATALOG_REST_URL=http://10.0.2.2:3000 --dart-define=DEV_SIGNED_IN_DEMO=true
   ```

   `10.0.2.2` is the host computer as seen from the Android emulator.
   `DEV_SIGNED_IN_DEMO` starts the in-memory demo student already signed in. Neither
   switch has any effect in release builds.

## Local test support (never a migration)

`test_support.sql` is applied after the migrations by `reset`/`all` (local only). It adds
the schema `test_support`: a movable server clock (`advance`, `reset_clock`; read by
`public.app_now()` through PostgREST's `db-pre-request`), `new_user`, `add_period`,
`new_contract_scenario` (a fresh student, operator, center and groups per test),
`take_seats`, `set_quota_confirmed`, `set_window_open` and `expire_holds_in`. All of it
is executable by the service role only. For the Dart tests, `postgrest.conf` also needs
`db-schemas = "public,test_support"`, `db-pre-request = "test_support.pre_request"` and a
`jwt-secret` (a local value of at least 32 characters, never a hosted one).

## The registration and booking tests through the REST API

With PostgREST running on this database:

```
set THANAWIA_TEST_REST_URL=http://127.0.0.1:3000
set THANAWIA_TEST_JWT_SECRET=<the jwt-secret of postgrest.conf>
flutter test --tags local_postgrest
```

runs the shared registration and booking contract against the Supabase repositories
(the same 34 tests the demo passes) and the student isolation tests. Without the two
variables they skip themselves with the reason; only `127.0.0.1`/`localhost` is accepted.

## The whole journey on the emulator (development only)

```
python supabase/local-postgres/dev_demo_journey.py
```

rebuilds the database, loads both synthetic seeds, creates the development student
(the fixed id of the app's `DEV_SIGNED_IN_DEMO` account) and makes it an operator of the
**demo** centers only, then prints the build switches, including a signed token that
only the local API accepts:

```
flutter build apk --debug --dart-define=CATALOG_MODE=fixtures --dart-define=CATALOG_REST_URL=http://10.0.2.2:3000 --dart-define=BOOKING_SOURCE=server --dart-define=DEV_SIGNED_IN_DEMO=true --dart-define=DEV_REST_TOKEN=<printed token>
```

Then: a demo teacher → Book a class → a group and period → Review booking → register →
Profile → Prototype tools → Center staff console → Confirm → Request this booking →
Confirm in the console → the Schedule tab → open the booking → Cancel booking.

## What this does not prove

Supabase's own Auth and Storage services, its hosted default privileges and its
dashboard; the real network. Those are the checklist items in
`docs/manual-verification-checklist.md`.
