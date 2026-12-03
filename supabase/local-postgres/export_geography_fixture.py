"""Exports the answer of admin_geography() from the local PostgreSQL as a test
fixture for the Admin Dashboard (real PostgreSQL output, like the other
fixtures). Everything is rolled back; nothing stays in the database.

    python supabase/local-postgres/export_geography_fixture.py out.json
"""

import json
import sys

import psycopg

conn = psycopg.connect(host="127.0.0.1", port=54399, user="postgres", dbname="thanawia_test")
conn.execute("begin")
conn.execute(
    "insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at) "
    "values ('00000000-0000-4000-8000-0000000fe001', '00000000-0000-0000-0000-000000000000', "
    "'authenticated', 'authenticated', 'fixture-owner@example.test', now())"
)
conn.execute(
    "insert into public.role_grants (account_id, role, admin_level) "
    "values ('00000000-0000-4000-8000-0000000fe001', 'thanawia_admin', 'owner')"
)
conn.execute(
    "select set_config('request.jwt.claims', "
    "'{\"sub\":\"00000000-0000-4000-8000-0000000fe001\",\"role\":\"authenticated\",\"aal\":\"aal2\"}', true)"
)
conn.execute("set local role authenticated")
for sql in [
    "select public.admin_save_governorate(null, '{\"name\":\"Giza\"}'::jsonb)",
    "select public.admin_save_area(null, '{\"name\":\"Dokki\",\"governorate_id\":\"giza\",\"latitude\":\"30.038\",\"longitude\":\"31.211\"}'::jsonb)",
    "select public.admin_set_geo_active('area', 'ain-shams', false, 'fixture')",
]:
    conn.execute(sql)
answer = conn.execute("select public.admin_geography()").fetchone()[0]
similar = conn.execute(
    "select public.admin_find_similar_areas('giza', 'Dokki', null, null)"
).fetchone()[0]
conn.execute("rollback")
with open(sys.argv[1], "w", encoding="utf-8") as out:
    json.dump(answer, out, indent=1, sort_keys=True)
    out.write("\n")
with open(sys.argv[1].replace(".json", "_similar.json"), "w", encoding="utf-8") as out:
    json.dump(similar, out, indent=1, sort_keys=True)
    out.write("\n")
print("exported", sys.argv[1])
