"""Generates supabase/migrations/20261203000038_real_catalog_mode.sql.

Why a generator: the administrator functions that count and list records were
written in earlier migrations. Real-catalog mode needs each of them to leave out
fictional (is_demo) records when the request asks for it. Copying their bodies
by hand invites mistakes, so this script takes the CURRENT definition of each
function from the migration files, applies exact text replacements (every one
must match exactly once, or the script stops), and writes a `create or replace`
migration. The generated migration is committed and is the reviewed artifact;
run this only to regenerate it.

    python tool/build/gen_real_catalog_migration.py
"""

import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "supabase/migrations/20261203000038_real_catalog_mode.sql")

REAL = "public.catalog_real_only()"


def migration_files():
    return sorted(glob.glob(os.path.join(ROOT, "supabase/migrations/*.sql")))


def current_definition(name):
    """The last `create [or replace] function public.<name>(` ... `$$;` text."""
    found = None
    pattern = re.compile(
        r"^create (?:or replace )?function public\." + re.escape(name) + r"\(", re.M
    )
    for path in migration_files():
        if path.endswith("20261203000038_real_catalog_mode.sql"):
            continue
        text = open(path, encoding="utf-8").read().replace("\r\n", "\n")
        for m in pattern.finditer(text):
            end = text.index("\n$$;", m.start()) + len("\n$$;")
            found = text[m.start():end]
    if found is None:
        sys.exit("function not found: " + name)
    return re.sub(r"^create function", "create or replace function", found)


def patch(name, replacements, all_occurrences=False):
    body = current_definition(name)
    for old, new in replacements:
        n = body.count(old)
        if n == 0 or (n > 1 and not all_occurrences):
            sys.exit(f"{name}: expected one match of {old!r}, found {n}")
        body = body.replace(old, new)
    return body


def real(alias):
    """The condition that leaves out a fictional row of [alias] in real mode."""
    return f"(not {REAL} or not {alias}.is_demo)"


functions = []

functions.append(patch("admin_centers", [(
    "      from public.centers c\n     where btrim(coalesce(p_search, '')) = '' or c.name ilike public.like_pattern(p_search)",
    "      from public.centers c\n     where " + real("c") + "\n       and (btrim(coalesce(p_search, '')) = '' or c.name ilike public.like_pattern(p_search))",
)]))

functions.append(patch("admin_teachers", [(
    "      from public.teachers t join public.subjects s on s.id = t.main_subject_id\n     where btrim(coalesce(p_search, '')) = '' or t.name ilike public.like_pattern(p_search)",
    "      from public.teachers t join public.subjects s on s.id = t.main_subject_id\n     where " + real("t") + "\n       and (btrim(coalesce(p_search, '')) = '' or t.name ilike public.like_pattern(p_search))",
)]))

functions.append(patch("admin_branches", [(
    "     where (p_center_id is null or b.center_id = p_center_id)\n       and (btrim(coalesce(p_search, '')) = '' or (b.name",
    "     where " + real("b") + "\n       and (p_center_id is null or b.center_id = p_center_id)\n       and (btrim(coalesce(p_search, '')) = '' or (b.name",
)]))

functions.append(patch("admin_classes", [(
    "     where (p_center_id is null or c.id = p_center_id)\n       and (coalesce(p_status, 'all') = 'all' or o.status = p_status",
    "     where " + real("o") + "\n       and (p_center_id is null or c.id = p_center_id)\n       and (coalesce(p_status, 'all') = 'all' or o.status = p_status",
)]))

functions.append(patch("admin_registrations", [(
    "     where (p_center_id is null or c.id = p_center_id)\n       and (coalesce(p_status, 'all') = 'all' or r.status = p_status)",
    "     where " + real("r") + "\n       and (p_center_id is null or c.id = p_center_id)\n       and (coalesce(p_status, 'all') = 'all' or r.status = p_status)",
)]))

functions.append(patch("admin_bookings", [(
    "     where (p_center_id is null or c.id = p_center_id)\n       and (btrim(coalesce(p_search, '')) = ''",
    "     where " + real("b") + "\n       and (p_center_id is null or c.id = p_center_id)\n       and (btrim(coalesce(p_search, '')) = ''",
)]))

functions.append(patch("admin_queues", [
    ("where c.verification_status = 'pending' and c.suspended_at is null",
     "where c.verification_status = 'pending' and c.suspended_at is null and " + real("c")),
    ("where t.verification_status = 'pending' and t.suspended_at is null",
     "where t.verification_status = 'pending' and t.suspended_at is null and " + real("t")),
    ("where b.status = 'pending' and now_at < b.hold_ends_at\n               and b.requested_at <= now_at - interval '24 hours'",
     "where b.status = 'pending' and now_at < b.hold_ends_at\n               and b.requested_at <= now_at - interval '24 hours' and " + real("b")),
]))

functions.append(patch("admin_overview", [
    ("join public.offerings o on o.id = p.offering_id and o.status = 'published'",
     "join public.offerings o on o.id = p.offering_id and o.status = 'published' and " + real("o")),
    ("'students_active', (select count(distinct b.student_id) from public.bookings b\n                          join public.booking_periods p on p.id = b.period_id\n                         where b.status = 'confirmed' and p.ends_on >= today),",
     "'students_active', (select count(distinct b.student_id) from public.bookings b\n                          join public.booking_periods p on p.id = b.period_id\n                         where b.status = 'confirmed' and p.ends_on >= today and " + real("b") + "),"),
    ("'teachers', (select count(*) from public.teachers),",
     "'teachers', (select count(*) from public.teachers where " + real("teachers") + "),"),
    ("'teachers_listed', (select count(*) from public.teachers where status = 'published'),",
     "'teachers_listed', (select count(*) from public.teachers where status = 'published' and " + real("teachers") + "),"),
    ("                         where g.role = 'teacher' and g.status = 'active'),",
     "                         where g.role = 'teacher' and g.status = 'active'\n                           and (not " + REAL + " or exists (select 1 from public.teachers t where t.id = g.teacher_id and not t.is_demo))),"),
    ("'centers', (select count(*) from public.centers),",
     "'centers', (select count(*) from public.centers where " + real("centers") + "),"),
    ("'centers_listed', (select count(*) from public.centers where status = 'published'),",
     "'centers_listed', (select count(*) from public.centers where status = 'published' and " + real("centers") + "),"),
    ("'centers_suspended', (select count(*) from public.centers where suspended_at is not null),",
     "'centers_suspended', (select count(*) from public.centers where suspended_at is not null and " + real("centers") + "),"),
    ("'branches', (select count(*) from public.branches),",
     "'branches', (select count(*) from public.branches where " + real("branches") + "),"),
    ("'branches_listed', (select count(*) from public.branches where status = 'published'),",
     "'branches_listed', (select count(*) from public.branches where status = 'published' and " + real("branches") + "),"),
    ("'classes_listed', (select count(*) from public.offerings where status = 'published'),",
     "'classes_listed', (select count(*) from public.offerings where status = 'published' and " + real("offerings") + "),"),
    ("'registrations_pending', (select count(*) from public.registrations where status = 'pending'),",
     "'registrations_pending', (select count(*) from public.registrations where status = 'pending' and " + real("registrations") + "),"),
    ("'registrations_confirmed', (select count(*) from public.registrations where status = 'confirmed'),",
     "'registrations_confirmed', (select count(*) from public.registrations where status = 'confirmed' and " + real("registrations") + "),"),
    ("'bookings_waiting', (select count(*) from public.bookings where status = 'pending' and now_at < hold_ends_at),",
     "'bookings_waiting', (select count(*) from public.bookings where status = 'pending' and now_at < hold_ends_at and " + real("bookings") + "),"),
    ("'bookings_confirmed', (select count(*) from public.bookings where status = 'confirmed'),",
     "'bookings_confirmed', (select count(*) from public.bookings where status = 'confirmed' and " + real("bookings") + "),"),
    ("'bookings_rejected', (select count(*) from public.bookings where status = 'rejected'),",
     "'bookings_rejected', (select count(*) from public.bookings where status = 'rejected' and " + real("bookings") + "),"),
    ("'bookings_canceled', (select count(*) from public.bookings b where b.status = 'canceled' and not b.expired_hold),",
     "'bookings_canceled', (select count(*) from public.bookings b where b.status = 'canceled' and not b.expired_hold and " + real("b") + "),"),
    ("                          where (b.status = 'pending' and now_at >= b.hold_ends_at)\n                             or (b.status = 'canceled' and b.expired_hold)),",
     "                          where ((b.status = 'pending' and now_at >= b.hold_ends_at)\n                             or (b.status = 'canceled' and b.expired_hold)) and " + real("b") + "),"),
    ("'centers_to_verify', (select count(*) from public.centers where verification_status = 'pending' and suspended_at is null),",
     "'centers_to_verify', (select count(*) from public.centers where verification_status = 'pending' and suspended_at is null and " + real("centers") + "),"),
    ("'teachers_to_verify', (select count(*) from public.teachers where verification_status = 'pending' and suspended_at is null),",
     "'teachers_to_verify', (select count(*) from public.teachers where verification_status = 'pending' and suspended_at is null and " + real("teachers") + "),"),
]))

functions.append(patch(
    "admin_report",
    [("and (p_area_id is null or br.area_id = p_area_id)",
      "and (p_area_id is null or br.area_id = p_area_id)\n       and " + real("o"))],
    all_occurrences=True,
))

HEADER = """-- Real-catalog mode (3 Dec 2026).
--
-- WHY
-- The owner is refining Thanawia on the existing development project with REAL
-- centers, teachers, branches and classes entered through the dashboards. The
-- fictional fixtures (is_demo = true) stay in the database for tests, but must
-- never appear in discovery, search, the student's own lists or the
-- administrator's counts when the application runs in real-catalog mode.
--
-- HOW
--   * A request says it wants the real catalog with the header
--     `x-thanawia-catalog: real` (the applications send it when built with
--     CATALOG_MODE=real). public.catalog_real_only() reads it. The header can only
--     HIDE fictional rows, never reveal anything: a client may always ask to see
--     less, so a spoofed header is harmless.
--   * Every table that has an is_demo column gets a RESTRICTIVE select policy
--     (it is ANDed with the existing policies): in real mode its fictional rows
--     do not exist for anybody who reads through row level security (students,
--     center and teacher dashboards, anonymous visitors). Tables without the
--     column follow their parent through the existing policies.
--   * The administrator functions (security definer, so row level security does
--     not apply to them) apply the same rule where they list or count records.
--   * Without the header nothing changes: the testing configuration sees
--     everything exactly as before.
--
-- NOT a production activation: platform_flags.environment stays 'development'.
-- Migration 36's production protections are untouched. The generated function
-- bodies below come from tool/build/gen_real_catalog_migration.py.

begin;

create function public.catalog_real_only()
returns boolean
language plpgsql
stable
set search_path = ''
as $$
begin
  return coalesce(
    nullif(current_setting('request.headers', true), '')::jsonb ->> 'x-thanawia-catalog', '') = 'real';
exception when others then
  return false;
end;
$$;
revoke all on function public.catalog_real_only() from public, anon, authenticated;
grant execute on function public.catalog_real_only() to anon, authenticated;

do $$
declare
  t record;
begin
  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables x
        on x.table_schema = c.table_schema and x.table_name = c.table_name
     where c.table_schema = 'public' and c.column_name = 'is_demo'
       and x.table_type = 'BASE TABLE'
  loop
    execute format(
      'create policy real_catalog_hides_fictional on public.%I as restrictive for select '
      'to anon, authenticated using (not is_demo or not (select public.catalog_real_only()))',
      t.table_name);
  end loop;
end
$$;

"""

with open(OUT, "w", encoding="utf-8", newline="\n") as out:
    out.write(HEADER)
    for f in functions:
        out.write(f + "\n\n")
    out.write("commit;\n")
print("wrote", OUT, len(functions), "functions")
