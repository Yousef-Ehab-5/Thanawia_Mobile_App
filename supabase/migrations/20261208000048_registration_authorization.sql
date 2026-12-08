-- Annual registration is authorized separately from class booking.
--
-- Until now the platform switch that real class booking needs also opened
-- annual registration at every verified center with an agreement and an
-- enabled policy. Opening one class would therefore have opened registration
-- elsewhere. A real center now also needs its own registration authorization,
-- closed until a platform owner opens it. Demo centers are unchanged. No
-- existing row is changed; policies and fees are kept.
begin;

create table public.center_registration_authorizations (
  center_id text primary key references public.centers (id) on delete cascade,
  open boolean not null default false,
  reason text not null,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now()
);
alter table public.center_registration_authorizations enable row level security;
revoke all on public.center_registration_authorizations from public, anon, authenticated;

create or replace function public.registration_open_for(p_center_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(cardinality(public.booking_block_reasons(p_center_id)) = 0, false)
     and exists (select 1 from public.centers c
                  where c.id = p_center_id
                    and (c.is_demo or exists (select 1 from public.center_registration_authorizations a
                                               where a.center_id = c.id and a.open)))
$$;

-- The state and, while closed, everything still missing.
create function public.admin_center_registration(p_center_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if not exists (select 1 from public.centers c where c.id = p_center_id) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'registration',
    'authorized', exists (select 1 from public.center_registration_authorizations a
                           where a.center_id = p_center_id and a.open),
    'open', public.registration_open_for(p_center_id),
    'block_reasons', to_jsonb(public.booking_block_reasons(p_center_id)));
end;
$$;

create function public.admin_set_center_registration(p_center_id text, p_open boolean, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate(true);
  v_reason text := btrim(coalesce(p_reason, ''));
  v_reasons text[];
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_open is null or char_length(v_reason) not between 10 and 500 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  perform 1 from public.centers c where c.id = p_center_id for update;
  if not found then return jsonb_build_object('reason', 'not_found'); end if;
  if p_open then
    v_reasons := public.booking_block_reasons(p_center_id);
    if cardinality(v_reasons) > 0 then
      return jsonb_build_object('reason', 'not_eligible', 'block_reasons', to_jsonb(v_reasons));
    end if;
  end if;
  insert into public.center_registration_authorizations (center_id, open, reason, updated_by)
  values (p_center_id, p_open, v_reason, auth.uid())
  on conflict (center_id) do update set open = excluded.open, reason = excluded.reason,
    updated_by = excluded.updated_by, updated_at = now();
  perform public.admin_audit(case when p_open then 'registration_opened' else 'registration_closed' end,
                             'center', p_center_id, p_center_id, v_reason, '{}'::jsonb);
  return jsonb_build_object('outcome', 'saved', 'open', p_open);
end;
$$;

revoke all on function public.admin_center_registration(text),
  public.admin_set_center_registration(text, boolean, text) from public, anon;
grant execute on function public.admin_center_registration(text),
  public.admin_set_center_registration(text, boolean, text) to authenticated;

commit;
