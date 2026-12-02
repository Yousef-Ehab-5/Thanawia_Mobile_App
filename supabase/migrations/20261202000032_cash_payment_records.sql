-- Thanawia: cash payment RECORDS at the center (2 Dec 2026).
--
-- This records money a center received in cash from a student for a confirmed
-- booking. It is a record kept by the center, nothing more: Thanawia collects
-- no money, processes no card or online payment, and sends nothing (hard rule
-- 10: payment processing is a later, separately approved phase).
--
-- * payment_records: one row per receipt (amount in piasters, method 'cash',
--   a note, who recorded it, an idempotency key so a retried request cannot
--   record the same receipt twice). A receipt is voided (never deleted) with a
--   reason; voiding is for center OWNERS.
-- * bookings.payment_status stays the single summary and is changed only here:
--   not_applicable (nothing recorded), partial, received (the period's price is
--   fully recorded). The existing booking history already logs every change of
--   it. 'due' stays allowed for a later phase.
-- * Attendance and payment are independent: no function here reads or changes
--   attendance, and the attendance functions only DISPLAY the summary.
-- * A student sees their own receipts' totals (the ticket); center members see
--   their center's receipts; administrators see totals only (migration 33).
-- * Live updates: a payment_changed signal for the student, and the table is in
--   the Realtime publication for center members.
--
-- Non-destructive. Undo (development only): drop the triggers, functions and
-- the table; restore the previous check on bookings.payment_status.

begin;

alter table public.bookings drop constraint bookings_payment_status_check;
alter table public.bookings add constraint bookings_payment_status_check
  check (payment_status in ('not_applicable', 'due', 'partial', 'received'));

create table public.payment_records (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings (id) on delete cascade,
  amount_piasters integer not null check (amount_piasters > 0 and amount_piasters <= 10000000),
  method text not null default 'cash' check (method = 'cash'),
  note text check (note is null or char_length(note) <= 200),
  received_at timestamptz not null default now(),
  recorded_by uuid references auth.users (id) on delete set null,
  recorded_role text not null check (recorded_role in ('center_owner', 'center_staff')),
  status text not null default 'recorded' check (status in ('recorded', 'voided')),
  voided_by uuid references auth.users (id) on delete set null,
  voided_at timestamptz,
  void_reason text check (void_reason is null or char_length(btrim(void_reason)) between 3 and 300),
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 100),
  is_demo boolean not null default false,
  constraint payment_records_idempotent unique (booking_id, idempotency_key),
  constraint payment_records_void_whole check ((status = 'voided') = (voided_at is not null))
);
create index payment_records_booking on public.payment_records (booking_id);

alter table public.payment_records enable row level security;
revoke all on public.payment_records from public, anon, authenticated;
grant select on public.payment_records to authenticated;
create policy "students read their own receipts" on public.payment_records
  for select to authenticated
  using ((select public.is_active_account()) and exists (
    select 1 from public.bookings b where b.id = payment_records.booking_id
       and b.student_id = (select auth.uid())));
create policy "center members read their center's receipts" on public.payment_records
  for select to authenticated
  using (public.is_center_member(public.offering_center((
    select p.offering_id from public.booking_periods p join public.bookings b on b.period_id = p.id
     where b.id = payment_records.booking_id))));

-- The summary shown on tickets, rosters and scans (replaces migration 31's).
create or replace function public.booking_payment_summary(p_booking uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'status', b.payment_status,
    'price_piasters', p.price_piasters,
    'paid_piasters', coalesce(x.paid, 0),
    'due_piasters', greatest(p.price_piasters - coalesce(x.paid, 0), 0))
    from public.bookings b
    join public.booking_periods p on p.id = b.period_id
    left join lateral (select sum(r.amount_piasters)::integer as paid from public.payment_records r
                        where r.booking_id = b.id and r.status = 'recorded') x on true
   where b.id = p_booking
$$;

-- The booking's summary status follows its recorded receipts.
create function public.payment_recompute(p_booking uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_price integer;
  v_paid integer;
begin
  select p.price_piasters into v_price
    from public.bookings b join public.booking_periods p on p.id = b.period_id where b.id = p_booking;
  select coalesce(sum(r.amount_piasters), 0) into v_paid
    from public.payment_records r where r.booking_id = p_booking and r.status = 'recorded';
  update public.bookings b
     set payment_status = case when v_paid = 0 then 'not_applicable'
                               when v_paid >= v_price then 'received'
                               else 'partial' end
   where b.id = p_booking;
end;
$$;
revoke all on function public.payment_recompute(uuid) from public, anon, authenticated;

create function public.signals_from_payment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.student_events (student_id, kind, ref_id)
  select b.student_id, 'payment_changed', new.booking_id::text from public.bookings b where b.id = new.booking_id;
  return null;
end;
$$;
revoke all on function public.signals_from_payment() from public, anon, authenticated;
create trigger payment_signals
  after insert or update of status on public.payment_records
  for each row execute function public.signals_from_payment();

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public'
                      and tablename = 'payment_records') then
      alter publication supabase_realtime add table public.payment_records;
    end if;
  else
    raise notice 'no supabase_realtime publication here; nothing to do';
  end if;
end;
$$;

-- Record cash received for a confirmed booking of this center. A retried
-- request (same key) returns the receipt already recorded.
create function public.center_record_cash_payment(p_center_id text, p_booking_id uuid, p_amount_piasters integer,
                                                  p_note text, p_key text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_role text;
  b public.bookings;
  v_demo boolean;
  existing public.payment_records;
  v_summary jsonb;
  v_id uuid;
begin
  if me is null or not public.is_center_member(p_center_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  v_role := public.center_role_of(me, p_center_id);
  if v_role is null then return jsonb_build_object('reason', 'not_found'); end if;
  if char_length(coalesce(p_key, '')) not between 8 and 100 then
    return jsonb_build_object('reason', 'invalid_key');
  end if;
  select * into b from public.bookings x where x.id = p_booking_id for update;
  if b.id is null
     or public.offering_center((select p.offering_id from public.booking_periods p where p.id = b.period_id))
          is distinct from p_center_id then
    return jsonb_build_object('reason', 'not_found');
  end if;
  select * into existing from public.payment_records r
   where r.booking_id = p_booking_id and r.idempotency_key = p_key;
  if existing.id is not null then
    return jsonb_build_object('outcome', 'recorded', 'payment_id', existing.id, 'repeated', true,
                              'payment', public.booking_payment_summary(p_booking_id));
  end if;
  if b.status <> 'confirmed' then return jsonb_build_object('reason', 'not_confirmed'); end if;
  if p_amount_piasters is null or p_amount_piasters <= 0 or p_amount_piasters > 10000000 then
    return jsonb_build_object('reason', 'invalid_amount');
  end if;
  if char_length(coalesce(p_note, '')) > 200 then return jsonb_build_object('reason', 'invalid_note'); end if;
  v_summary := public.booking_payment_summary(p_booking_id);
  if p_amount_piasters > (v_summary ->> 'due_piasters')::integer then
    return jsonb_build_object('reason', 'exceeds_due', 'due_piasters', v_summary -> 'due_piasters');
  end if;
  select p.is_demo into v_demo from public.booking_periods p where p.id = b.period_id;
  insert into public.payment_records (booking_id, amount_piasters, note, received_at, recorded_by, recorded_role,
                                      idempotency_key, is_demo)
  values (p_booking_id, p_amount_piasters, nullif(btrim(coalesce(p_note, '')), ''), public.app_now(), me, v_role,
          p_key, coalesce(v_demo, false))
  returning id into v_id;
  perform public.payment_recompute(p_booking_id);
  perform public.audit(p_center_id, 'record_cash_payment', 'booking', p_booking_id::text,
                       jsonb_build_object('amount_piasters', p_amount_piasters));
  return jsonb_build_object('outcome', 'recorded', 'payment_id', v_id, 'repeated', false,
                            'payment', public.booking_payment_summary(p_booking_id));
end;
$$;

-- Void a receipt recorded by mistake (center owners).
create function public.center_void_cash_payment(p_center_id text, p_payment_id uuid, p_reason text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.payment_records;
begin
  if me is null or not public.is_center_member(p_center_id) or public.is_suspended(me) then
    return jsonb_build_object('reason', 'not_found');
  end if;
  if not public.is_center_owner(p_center_id) then
    return jsonb_build_object('reason', 'owner_only');
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    return jsonb_build_object('reason', 'reason_required');
  end if;
  select x.* into r from public.payment_records x
    join public.bookings b on b.id = x.booking_id
   where x.id = p_payment_id
     and public.offering_center((select p.offering_id from public.booking_periods p where p.id = b.period_id)) = p_center_id
   for update of x;
  if r.id is null then return jsonb_build_object('reason', 'not_found'); end if;
  if r.status = 'voided' then return jsonb_build_object('reason', 'already_voided'); end if;
  update public.payment_records x
     set status = 'voided', voided_by = me, voided_at = public.app_now(), void_reason = btrim(p_reason)
   where x.id = r.id;
  perform public.payment_recompute(r.booking_id);
  perform public.audit(p_center_id, 'void_cash_payment', 'booking', r.booking_id::text,
                       jsonb_build_object('amount_piasters', r.amount_piasters, 'reason', btrim(p_reason)));
  return jsonb_build_object('outcome', 'voided', 'payment', public.booking_payment_summary(r.booking_id));
end;
$$;

-- The receipts of one booking (with voided ones), for the center.
create function public.center_booking_payments(p_center_id text, p_booking_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_center_member(p_center_id)
     or public.offering_center((select p.offering_id from public.booking_periods p
                                  join public.bookings b on b.period_id = p.id where b.id = p_booking_id))
          is distinct from p_center_id then
    return jsonb_build_object('reason', 'not_found');
  end if;
  return jsonb_build_object('outcome', 'payments', 'payment', public.booking_payment_summary(p_booking_id),
    'rows', coalesce((select jsonb_agg(jsonb_build_object(
        'id', r.id, 'amount_piasters', r.amount_piasters, 'method', r.method, 'note', r.note,
        'received_at', r.received_at, 'status', r.status, 'void_reason', r.void_reason,
        'recorded_by', (select u.email from auth.users u where u.id = r.recorded_by),
        'recorded_role', r.recorded_role) order by r.received_at)
      from public.payment_records r where r.booking_id = p_booking_id), '[]'::jsonb));
end;
$$;

revoke all on function public.center_record_cash_payment(text, uuid, integer, text, text) from public, anon;
revoke all on function public.center_void_cash_payment(text, uuid, text) from public, anon;
revoke all on function public.center_booking_payments(text, uuid) from public, anon;
grant execute on function public.center_record_cash_payment(text, uuid, integer, text, text) to authenticated;
grant execute on function public.center_void_cash_payment(text, uuid, text) to authenticated;
grant execute on function public.center_booking_payments(text, uuid) to authenticated;

commit;
