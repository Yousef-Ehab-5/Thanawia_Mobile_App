// Live sync on the HOSTED development project with real sessions: the student's,
// the teacher's and the center staff's Realtime subscriptions all hear one
// check-in. Prints latencies; never prints tokens or QR text.
import fs from 'node:fs';

const cfg = JSON.parse(fs.readFileSync(new URL('../../env/supabase.json', import.meta.url), 'utf8'));
const URL_ = cfg.SUPABASE_URL, KEY = cfg.SUPABASE_PUBLISHABLE_KEY;
const acc = JSON.parse(fs.readFileSync(process.argv[2], 'utf8')).accounts;
const BOOKING = '9dbc6f59-8135-49ca-a6d6-2087799d2804';
const today = new Date(Date.now() + 2 * 3600e3).toISOString().slice(0, 10);

async function login(role) {
  const r = await fetch(`${URL_}/auth/v1/token?grant_type=password`, {
    method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: acc[role].email, password: acc[role].password }) });
  return (await r.json()).access_token;
}
async function rpc(token, fn, body) {
  const r = await fetch(`${URL_}/rest/v1/rpc/${fn}`, { method: 'POST',
    headers: { apikey: KEY, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  return r.json();
}

function subscribe(label, token, change) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`${URL_.replace('https', 'wss')}/realtime/v1/websocket?apikey=${KEY}&vsn=1.0.0`);
    const state = { label, ws, heard: [], ready: false };
    let ref = 1;
    ws.onopen = () => {
      ws.send(JSON.stringify({ topic: `realtime:live-${label}`, event: 'phx_join', ref: String(ref++), join_ref: '1',
        payload: { config: { broadcast: { self: false }, presence: { key: '' }, postgres_changes: [change] }, access_token: token } }));
      state.hb = setInterval(() => ws.send(JSON.stringify({ topic: 'phoenix', event: 'heartbeat', payload: {}, ref: String(ref++) })), 20000);
    };
    ws.onmessage = (m) => {
      const msg = JSON.parse(m.data);
      if (msg.event === 'phx_reply' && msg.topic === `realtime:live-${label}`) {
        if (msg.payload.status === 'ok') { state.ready = true; resolve(state); } else reject(new Error(label + ' join failed ' + JSON.stringify(msg.payload).slice(0, 120)));
      }
      if (msg.event === 'postgres_changes') state.heard.push({ at: Date.now(), table: msg.payload.data.table, type: msg.payload.data.type });
    };
    ws.onerror = (e) => reject(new Error(label + ' socket error'));
    setTimeout(() => reject(new Error(label + ' join timeout')), 15000);
  });
}

const [tC, tT, tS] = await Promise.all([login('studentc'), login('teacher'), login('staff')]);
const subs = await Promise.all([
  subscribe('student', tC, { event: 'INSERT', schema: 'public', table: 'student_events', filter: `student_id=eq.${acc.studentc.id}` }),
  subscribe('teacher', tT, { event: 'INSERT', schema: 'public', table: 'teacher_events', filter: 'teacher_id=eq.rh-t' }),
  subscribe('center', tS, { event: '*', schema: 'public', table: 'attendance_records', filter: 'period_id=eq.rh-p1' }),
]);
console.log('subscribed:', subs.map((s) => s.label).join(', '));
await new Promise((r) => setTimeout(r, 1500));

const ticket = await rpc(tC, 'my_ticket', { p_booking_id: BOOKING, p_date: today, p_start: '15:31' });
if (!ticket.token) { console.log('FAIL no ticket token', JSON.stringify(ticket).slice(0, 100)); process.exit(1); }
const pv = await rpc(tS, 'center_scan_ticket', { p_center_id: 'rh-c', p_token: ticket.token, p_period_id: 'rh-p1', p_date: today, p_start: '15:31' });
const t0 = Date.now();
const done = await rpc(tS, 'center_scan_ticket', { p_center_id: 'rh-c', p_token: ticket.token, p_confirm: pv.confirm, p_period_id: 'rh-p1', p_date: today, p_start: '15:31' });
console.log('confirm answered:', done.outcome, done.status, `${Date.now() - t0} ms`);
await new Promise((r) => setTimeout(r, 6000));
let ok = done.outcome === 'checked_in';
for (const s of subs) {
  const h = s.heard[0];
  console.log(`${s.label}: ${h ? `heard ${h.type} on ${h.table} ${h.at - t0} ms after the confirmation was sent` : 'heard NOTHING'}`);
  ok = ok && !!h;
  clearInterval(s.hb); s.ws.close();
}
const t2 = await rpc(tC, 'my_ticket', { p_booking_id: BOOKING, p_date: today, p_start: '15:31' });
console.log('the student ticket now says:', t2.state);
ok = ok && t2.state === 'checked_in';
console.log(ok ? 'PASS live sync: student, teacher and center all heard the check-in' : 'FAIL live sync');
process.exit(ok ? 0 : 1);
