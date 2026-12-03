-- Read-only check after migrations 37 and 38 are applied to a project.
-- Every row of the first result must say ok = true.
select 'migration 37 recorded' as what,
       exists (select 1 from supabase_migrations.schema_migrations where version = '20261203000037') as ok
union all select 'migration 38 recorded',
       exists (select 1 from supabase_migrations.schema_migrations where version = '20261203000038')
union all select 'countries, governorates exist',
       to_regclass('public.countries') is not null and to_regclass('public.governorates') is not null
union all select 'areas has the new columns',
       (select count(*) from information_schema.columns
         where table_schema = 'public' and table_name = 'areas'
           and column_name in ('name_ar', 'governorate_id', 'governorate_ar', 'latitude', 'longitude')) = 5
union all select 'every area has a governorate',
       not exists (select 1 from public.areas where governorate_id is null)
union all select 'existing area ids preserved',
       (select count(*) from public.areas where id in ('shoubra', 'shoubra-el-kheima', 'ain-shams')) = 3
union all select 'geography functions exist',
       (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
         where n.nspname = 'public' and p.proname in ('admin_geography', 'admin_find_similar_areas',
               'admin_save_governorate', 'admin_save_area', 'admin_set_geo_active', 'admin_delete_geo',
               'normalize_place_name', 'catalog_real_only')) = 8
union all select 'real-catalog policy on every is_demo table',
       (select count(*) from pg_policies where schemaname = 'public' and policyname = 'real_catalog_hides_fictional')
     = (select count(*) from information_schema.columns c
          join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name
         where c.table_schema = 'public' and c.column_name = 'is_demo' and t.table_type = 'BASE TABLE')
union all select 'clients cannot execute the admin geography functions anonymously',
       not has_function_privilege('anon', 'public.admin_geography()', 'execute')
union all select 'environment is still development',
       (select environment from public.platform_flags) = 'development'
union all select 'real bookings still disabled',
       not (select real_bookings_enabled from public.platform_flags);

-- The geography as it is now.
select g.name as governorate, g.name_ar, a.id, a.name, a.name_ar as area_name_ar, a.active
  from public.areas a join public.governorates g on g.id = a.governorate_id
 order by a.sort_order;
