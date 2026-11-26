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

## The race tests (overbooking, double submission)

```
python supabase/local-postgres/concurrency_test.py            # 12 students race for 3 seats, retry storms, double registration
python supabase/local-postgres/concurrency_test.py --no-lock  # control: same race without the period lock; must overbook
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
   flutter build apk --debug --dart-define=CATALOG_REST_URL=http://10.0.2.2:3000 --dart-define=DEV_SIGNED_IN_DEMO=true
   ```

   `10.0.2.2` is the host computer as seen from the Android emulator.
   `DEV_SIGNED_IN_DEMO` starts the in-memory demo student already signed in. Neither
   switch has any effect in release builds.

## What this does not prove

Supabase's own Auth and Storage services, its hosted default privileges and its
dashboard; the real network. Those are the checklist items in
`docs/manual-verification-checklist.md`.
