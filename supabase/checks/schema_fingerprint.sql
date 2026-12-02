-- A read-only fingerprint of the public schema: one row per kind of object
-- with a count and an md5 over a sorted description of every object. Run the
-- SAME file on two databases (the local one built from the migration files and
-- the hosted project) and compare the rows. For a kind that differs, list its
-- objects with a per-object md5 on both sides and diff them.
--
-- It describes: functions (signature, body, security definer, privileges),
-- columns (type, nullability, default), constraints, indexes, policies,
-- triggers, table privileges. Normalized so that real differences show:
-- carriage returns in function bodies (the SQL editor keeps the file's Windows
-- line endings), and Supabase's default service_role grant on every table.
-- Known, documented difference: the default of ticket_keys.secret (hosted
-- shows it without the "extensions." schema prefix).
select kind, count(*) as objects, md5(string_agg(item, E'\n' order by item)) as fingerprint
from (
  select 'function' as kind,
         p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')|' || md5(replace(p.prosrc, chr(13), '')) || '|'
         || p.prosecdef::text || '|' || coalesce(p.proacl::text, '') || '|' || coalesce(p.proconfig::text, '') as item
    from pg_proc p where p.pronamespace = 'public'::regnamespace
  union all
  select 'column', c.relname || '.' || a.attname || ':' || format_type(a.atttypid, a.atttypmod) || ':' || a.attnotnull::text
         || ':' || coalesce(pg_get_expr(d.adbin, d.adrelid), '')
    from pg_attribute a
    join pg_class c on c.oid = a.attrelid and c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
    left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
   where a.attnum > 0 and not a.attisdropped
  union all
  select 'constraint', c.relname || '.' || k.conname || ':' || pg_get_constraintdef(k.oid)
    from pg_constraint k join pg_class c on c.oid = k.conrelid and c.relnamespace = 'public'::regnamespace
  union all
  select 'index', indexdef from pg_indexes where schemaname = 'public'
  union all
  select 'policy', c.relname || '.' || po.polname || ':' || po.polcmd::text || ':' || po.polroles::regrole[]::text || ':'
         || coalesce(pg_get_expr(po.polqual, po.polrelid), '') || ':' || coalesce(pg_get_expr(po.polwithcheck, po.polrelid), '')
    from pg_policy po join pg_class c on c.oid = po.polrelid and c.relnamespace = 'public'::regnamespace
  union all
  select 'trigger', c.relname || '.' || pg_get_triggerdef(t.oid)
    from pg_trigger t join pg_class c on c.oid = t.tgrelid and c.relnamespace = 'public'::regnamespace
   where not t.tgisinternal
  union all
  select 'table-privileges', c.relname || ':' || coalesce(replace(regexp_replace(c.relacl::text, 'service_role=[a-zA-Z]+/postgres,', '', 'g'), ',service_role=Dxtm/postgres', ''), '') || ':' || c.relrowsecurity::text
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v')
) x
group by kind
order by kind;
