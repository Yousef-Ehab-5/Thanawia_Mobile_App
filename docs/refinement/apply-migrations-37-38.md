> **Done (7 Dec 2026):** the owner applied and recorded 37 and 38 with the Supabase CLI; verified in `hosted-verification-2026-12-07.md`. Kept as a record.

# Applying migrations 37 and 38 to the development project (one action for you)

The Supabase connector declined these two migrations (as it did 29 and 35), so I did not retry or split them. Apply them from the files with the Supabase CLI; this is the exact route that avoids copied-text problems (finding 56) and records the migration history with the right versions.

**This is the existing development project (`aqrbdpgqtdbzohkoyzbb`). Nothing is bought, no new project is created, nothing is deleted.** Both migrations are additive: new tables and functions, new columns on `areas`, restrictive read policies, and replacement bodies for nine administrator functions. Existing data is preserved (checked on a clean database and in the SQL tests).

## Steps (PowerShell, in `D:\Thanawia_app`)

```powershell
npx supabase@latest login
npx supabase@latest link --project-ref aqrbdpgqtdbzohkoyzbb      # asks for the DEVELOPMENT database password
npx supabase@latest db push --remote --dry-run
```

**Check the dry run:** it must list **exactly two** migrations: `20261203000037_geography.sql` and `20261203000038_real_catalog_mode.sql`. (Migration 36 is already applied and recorded.) If it lists anything else, stop and tell me.

```powershell
npx supabase@latest db push --remote
npx supabase@latest migration list --remote                      # 38 rows; local and remote equal
```

* `--remote` is required (the CLI targets the local database by default).
* Do **not** use `--include-seed`, and **never** run `supabase config push` from this repository (its `config.toml` holds development auth settings).
* If the direct database address is unreachable on your network (IPv6 only), tell me the exact message; the CLI normally falls back to the pooler by itself.

## Then

Tell me it is done. I will then (all read-only or rolled back, on the development project):

1. Run `supabase/checks/geography_real_catalog_check.sql` (every line must say `ok = true`).
2. Compare the schema with the files (`supabase/checks/schema_fingerprint.sql`).
3. Check, with the real REST API of the project and disposable test accounts, that a request with `x-thanawia-catalog: real` sees no fictional record and one without it still does.
4. Run the apps against the project in real-catalog mode and record the result in `docs/manual-verification-checklist.md` (section T).

Until then the fictional records still appear on the hosted project (the header has nothing to act on), and the geography functions do not exist there.

## If you prefer the SQL editor

Do **not** paste these two files: they are 27 KB and 33 KB and the copy route has corrupted text before. Use the CLI. (Migration 37 contains Arabic names written as hexadecimal on purpose, so the file is plain ASCII.)
