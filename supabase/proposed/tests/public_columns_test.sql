-- Tests for the PROPOSED migration 51. Run through run_sql.py with
-- THANAWIA_PROPOSED naming the migration (see booking_protection_test.sql).
-- Read-only apart from the rollback. Look for "public column tests passed".

begin;

do $$
declare
  who text;
  hidden record;
  t record;
  state text;
begin
  foreach who in array array['anon', 'authenticated'] loop
    -- Hidden.
    for hidden in select * from (values
        ('teachers', 'verified_at'), ('teachers', 'suspended_at'), ('teachers', 'archived_at'),
        ('centers', 'verification_status'), ('centers', 'verified_at'), ('centers', 'suspended_at'),
        ('offerings', 'classified_at'),
        ('teacher_center_affiliations', 'created_at'), ('teacher_center_affiliations', 'decided_at'),
        -- Still hidden since migration 43.
        ('teachers', 'account_id'), ('teachers', 'verification_note'), ('centers', 'verification_note'),
        ('group_booking_settings', 'agreement_reference')) v(tbl, col) loop
      if has_column_privilege(who, 'public.' || hidden.tbl, hidden.col, 'select') then
        raise exception '% can read %.%', who, hidden.tbl, hidden.col;
      end if;
    end loop;
    -- What stays readable can really be read: the policies must not depend on a
    -- column that was just taken away.
    for t in select c.table_name, string_agg(quote_ident(c.column_name), ', ') as cols
               from information_schema.column_privileges c
              where c.table_schema = 'public' and c.grantee = who and c.privilege_type = 'SELECT'
              group by c.table_name loop
      execute format('set local role %I', who);
      begin
        execute format('select %s from public.%I limit 5', t.cols, t.table_name);
        state := null;
      exception when others then
        state := sqlstate || ' ' || sqlerrm;
      end;
      reset role;
      if state is not null then raise exception '% reading %: %', who, t.table_name, state; end if;
    end loop;
    if not has_column_privilege(who, 'public.teachers', 'verification_status', 'select') then
      raise exception 'the verified badge needs teachers.verification_status';
    end if;
  end loop;
  raise notice 'public column tests passed';
end;
$$;

rollback;
