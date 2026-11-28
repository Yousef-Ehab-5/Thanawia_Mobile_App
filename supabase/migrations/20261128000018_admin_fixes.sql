-- Thanawia: fixes found while building the Admin Dashboard (Phase 6).
--
-- admin_add_contact: a fictional demo center or teacher never has a contact
-- channel (hard rule 2, enforced by the contact_channels trigger of
-- migration 5). The function now answers 'demo_no_contact' instead of
-- failing with a database error. Privileges are kept (create or replace).

begin;

create or replace function public.admin_add_contact(p_owner_kind text, p_owner_id text, p_kind text, p_phone text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  g text := public.admin_gate();
  v_phone text := regexp_replace(coalesce(p_phone, ''), '[\s-]', '', 'g');
  v_id uuid;
begin
  if g is not null then return jsonb_build_object('reason', g); end if;
  if p_kind not in ('call', 'whatsapp') or v_phone !~ '^\+[1-9][0-9]{7,14}$' then
    return jsonb_build_object('reason', 'invalid_phone');
  end if;
  -- Fictional demo listings never have contact channels (hard rule 2; the
  -- contact_channels trigger refuses them): say so instead of failing.
  if (p_owner_kind = 'center' and exists (select 1 from public.centers c where c.id = p_owner_id and c.is_demo))
     or (p_owner_kind = 'teacher' and exists (select 1 from public.teachers t where t.id = p_owner_id and t.is_demo)) then
    return jsonb_build_object('reason', 'demo_no_contact');
  end if;
  if p_owner_kind = 'center' and exists (select 1 from public.centers c where c.id = p_owner_id) then
    insert into public.contact_channels (center_id, kind, phone_number, verified_on)
    values (p_owner_id, p_kind, v_phone, public.cairo_today(public.app_now())) returning id into v_id;
  elsif p_owner_kind = 'teacher' and exists (select 1 from public.teachers t where t.id = p_owner_id) then
    insert into public.contact_channels (teacher_id, kind, phone_number, verified_on)
    values (p_owner_id, p_kind, v_phone, public.cairo_today(public.app_now())) returning id into v_id;
  else
    return jsonb_build_object('reason', 'not_found');
  end if;
  perform public.admin_audit('add_contact', p_owner_kind, p_owner_id,
                             case when p_owner_kind = 'center' then p_owner_id end, null,
                             jsonb_build_object('kind', p_kind));
  return jsonb_build_object('outcome', 'saved', 'contact_id', v_id);
end;
$$;

commit;
