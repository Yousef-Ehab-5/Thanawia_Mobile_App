import { C, card, pill } from "../kit.mjs";
import { engFrame } from "../frames.mjs";

const AMBER = C.amber;

/** Workflow node: numbered card. */
function node(s, x, y, w, h, { n, title, body, accent = C.peri, fill = C.panel, size = 12.5, lh = 17 }) {
  card(s, x, y, w, h, { fill, rx: 12 });
  s.rect(x, y + 12, 3, h - 24, { fill: accent, rx: 1.5 });
  if (n) { s.circle(x + 26, y + 26, 12, { fill: accent }); s.text(x + 26, y + 30.5, String(n), { size: 12, weight: 600, fill: C.navy950, anchor: "middle" }); }
  s.text(x + (n ? 46 : 18), y + 31, title, { size: 15, weight: 600 });
  (Array.isArray(body) ? body : [body]).forEach((l, i) => s.text(x + 18, y + 58 + i * lh, l, { size, fill: C.navy200 }));
}
function lane(s, y, h, label, sub, color) {
  s.rect(56, y, 1488, h, { rx: 14, fill: color, op: 0.06 });
  s.rect(56, y, 1488, h, { rx: 14, stroke: C.line, sw: 1 });
  s.text(76, y + 28, label, { size: 13, weight: 600, fill: C.navy100 });
  s.text(76, y + 46, sub, { size: 11, fill: C.navy400 });
}

// ------------------------------------------------------------ registration
function registration(s) {
  engFrame(s, {
    kicker: "ENGINEERING · REGISTRATION ENGINE",
    title: "Annual center registration, step by step",
    subtitle: "A request is Pending until a center decides. Nothing is confirmed automatically.",
    evidence: "Evidence: submit_registration, decide_registration, triggers registrations_refuse_unopened_real / require_active_student (hosted functions, read-only, 9 Dec 2026); lib/data/registration/.",
  });
  lane(s, 140, 196, "STUDENT APP", "Flutter app", C.peri);
  lane(s, 346, 262, "SERVER", "PostgreSQL", C.nile);
  lane(s, 618, 208, "CENTER STAFF", "Center Dashboard", C.amber);

  node(s, 214, 172, 236, 130, { n: 1, title: "Start", body: ["Student opens a center", "and taps Register for the", "academic year."] });
  node(s, 480, 172, 236, 130, { n: 2, title: "Form and consent", body: ["Fills the form and accepts", "the consent text; its", "version is recorded."] });
  node(s, 746, 172, 236, 130, { n: 3, title: "Submit", body: ["submit_registration with", "an idempotency key, so a", "retry cannot duplicate."] });
  s.poly([[450, 237], [480, 237]], { stroke: C.peri, arrow: true });
  s.poly([[716, 237], [746, 237]], { stroke: C.peri, arrow: true });
  s.poly([[864, 302], [864, 386]], { stroke: C.peri, arrow: true });

  card(s, 746, 386, 470, 206, { fill: C.panel, stroke: C.nile, rx: 12 });
  s.circle(772, 412, 12, { fill: C.nile300 }); s.text(772, 416.5, "4", { size: 12, weight: 600, fill: C.navy950, anchor: "middle" });
  s.text(794, 417, "The server checks, in order", { size: 15, weight: 600 });
  const checks = [
    "Signed in; the same key again returns the first answer",
    "Center policy enabled and today (Cairo) inside its window",
    "Consent present and form complete",
    "No pending or confirmed registration for this student,",
    "   center and academic year",
    "Submission limit not reached (staff can grant a retry)",
    "Triggers: active student profile, not suspended, and the",
    "   center is opened for real registration",
  ];
  checks.forEach((l, i) => s.text(764, 442 + i * 18, l, { size: 11.5, fill: C.navy200 }));
  s.text(80, 520, "A refused request returns a reason code, for example", { size: 12, fill: AMBER });
  s.text(80, 538, "window_closed, already_active or", { size: 12, fill: AMBER });
  s.text(80, 556, "submission_limit_reached. Nothing is stored.", { size: 12, fill: AMBER });

  node(s, 1262, 386, 282, 130, { n: 5, title: "Saved as Pending", accent: C.nile300, body: ["Version 1 stored. Fee status:", "due or not applicable.", "The student sees Pending."] });
  s.poly([[1216, 440], [1262, 440]], { stroke: C.nile300, arrow: true });
  s.poly([[1403, 516], [1403, 648]], { stroke: C.nile300, arrow: true });

  card(s, 1262, 648, 282, 166, { fill: C.panel, rx: 12 });
  s.rect(1262, 660, 3, 142, { fill: AMBER, rx: 1.5 });
  s.circle(1288, 674, 12, { fill: AMBER }); s.text(1288, 678.5, "6", { size: 12, weight: 600, fill: C.navy950, anchor: "middle" });
  s.text(1308, 679, "Staff review and decision", { size: 15, weight: 600 });
  const outs = [["Confirm", C.nile300, "refused while a correction is pending"], ["Ask for correction", AMBER, "the student edits: a new version"], ["Reject", C.rose, "reason required; waiting bookings fail too"]];
  outs.forEach((o, i) => { s.circle(1284, 708 + i * 34, 5, { fill: o[1] }); s.text(1298, 712 + i * 34, o[0], { size: 12.5, weight: 600 }); s.text(1298, 727 + i * 34, o[2], { size: 11, fill: C.navy300 }); });
  card(s, 746, 648, 470, 130, { fill: C.navy950, stroke: C.line, rx: 12 });
  s.text(766, 678, "Staff decide with the version they saw", { size: 14, weight: 600, fill: AMBER });
  ["If the student changed the form meanwhile, the decision is refused", "(version_conflict) and staff review again. Every change is written to", "the append-only lifecycle history, and the student's app gets an", "in-app update."].forEach((l, i) => s.text(766, 702 + i * 18, l, { size: 11.5, fill: C.navy200 }));

  node(s, 1012, 172, 532, 130, { n: 7, title: "Student sees the result", accent: C.peri, body: ["Confirmed · Needs correction (edit and resubmit) · Rejected with the reason.", "The student can cancel while active, or ask for a retry when the limit", "was reached. Fee status is a separate field from the decision."], size: 12 });
  s.poly([[1544, 731], [1568, 731], [1568, 237], [1544, 237]], { stroke: C.peri, arrow: true });
  s.text(60, 842, "Demo builds run the same steps in a clearly labelled local simulation: nothing is sent and no fee is collected.", { size: 12, fill: C.navy400 });
}

// ----------------------------------------------------------------- booking
function bookingFlow(s) {
  engFrame(s, {
    kicker: "ENGINEERING · BOOKING ENGINE",
    title: "From request to a confirmed seat",
    subtitle: "A seat is held for one booking period. Staff confirmation is manual and re-checks the seat.",
    evidence: "Evidence: request_booking, period_availability, decide_booking_checked, cancel_booking, class_booking_block_reasons, booking_holds_seat (hosted, read-only, 9 Dec 2026); lib/data/booking/booking_rules.dart.",
  });
  // eligibility band
  card(s, 56, 136, 1488, 232, { fill: C.panel, stroke: C.line, rx: 14 });
  s.text(78, 164, "ELIGIBILITY: ALL OF THESE MUST HOLD", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  const cols = [
    ["The student", C.peri, ["Active student profile", "Account not suspended", "Registration pending or confirmed at the", "class's center (when the class requires it)", "Not already booked in this period"]],
    ["The class", C.nile300, ["Published; teacher published and", "verified, not suspended or archived", "Bookings opened for this class", "(real classes need the platform switch,", "an agreement and a class authorization)"]],
    ["The booking period", AMBER, ["Bookings open; opening date reached", "Before the join deadline / first lecture", "Seat quota confirmed in the last 14 days", "A seat free: quota minus confirmed and", "live holds · no overlapping period"]],
  ];
  cols.forEach((c, i) => {
    const x = 78 + i * 490;
    s.circle(x + 6, 196, 6, { fill: c[1] });
    s.text(x + 20, 201, c[0], { size: 14.5, weight: 600 });
    c[2].forEach((l, j) => s.text(x + 20, 228 + j * 22, l, { size: 12, fill: C.navy200 }));
  });
  // pipeline
  const y = 396, h = 236, w = 276, gap = 27;
  const steps = [
    ["1", "Request", C.peri, ["Student sends request_booking", "with an idempotency key.", "The period row is locked,", "so two requests cannot take", "the last seat."]],
    ["2", "Pending with a hold", C.peri, ["A pending request holds a seat", "until hold_ends_at: the center's", "hold hours (default 48), never", "later than the join deadline.", "Past it, the hold is ignored."]],
    ["3", "Staff decision", AMBER, ["Center staff (or the class's own", "organizer) confirm or reject.", "Confirm re-checks: registration", "confirmed and confirmed seats", "are still below the quota."]],
    ["4", "Outcome", C.nile300, ["Confirmed: in My schedule, with", "a QR ticket for each lecture.", "Rejected: reason required,", "seat released.", "Expired: released automatically."]],
    ["5", "Cancellation", C.rose, ["Student: pending any time; confirmed", "until the cancel notice (default 24 h)", "before the first lecture, then", "contact the center. Center and", "administrator cancel with a reason."]],
  ];
  steps.forEach((st, i) => {
    const x = 56 + i * (w + gap);
    node(s, x, y, w, h, { n: st[0], title: st[1], accent: st[2], body: st[3], size: 13.5, lh: 23 });
    if (i < steps.length - 1) s.poly([[x + w, y + 130], [x + w + gap, y + 130]], { stroke: C.peri, arrow: true });
  });
  // bottom strip
  card(s, 56, 660, 1488, 150, { fill: C.navy950, stroke: C.line, rx: 14 });
  const notes = [
    ["Confirmation and payment are separate", "bookings.status and payment_status are different fields. Cash receipts are recorded by centers; there is no online payment."],
    ["The server decides, the app only asks", "Authenticated clients have SELECT-only table access to bookings. Every status change goes through a server function."],
    ["Idempotent and race-safe", "Same key = same answer. A unique (student, key) constraint and the period lock stop duplicates and overbooking."],
  ];
  notes.forEach((n, i) => {
    const x = 78 + i * 490;
    s.text(x, 700, n[0], { size: 13.5, weight: 600, fill: C.nile300 });
    const words = n[1].split(" "); let line = "", ly = 726;
    for (const wd of words) { if ((line + " " + wd).length > 62) { s.text(x, ly, line, { size: 12, fill: C.navy200 }); ly += 18; line = wd; } else line = line ? line + " " + wd : wd; }
    s.text(x, ly, line, { size: 12, fill: C.navy200 });
  });
}

// ---------------------------------------------------------------- sequence
const PARTS = [
  ["Student app", "Flutter · Notifier", C.peri],
  ["Repository", "SupabaseBookingRepository", C.peri],
  ["Supabase API", "PostgREST · JWT", C.royal300],
  ["SQL function", "SECURITY DEFINER", C.nile300],
  ["PostgreSQL", "tables · row locks", C.nile300],
  ["Center Dashboard", "staff, Flutter Web", AMBER],
];
const SEQ = [
  // [from, to, text, kind]  kind: undefined | "ret" | "self" | "note"
  ["div", "A · The student requests a seat"],
  [0, 1, "requestBooking(period)"],
  [1, 2, "POST /rpc/request_booking  {period, idempotency key}  + JWT"],
  [2, 3, "auth.uid() is the signed-in student"],
  [3, 4, "SELECT booking_periods … FOR UPDATE   (serializes this period)"],
  [3, 4, "same (student, key) already stored? return the first answer"],
  [3, 4, "period_availability: open, deadline, quota confirmed ≤ 14 days, seats left"],
  [3, 4, "registration ok? already booked? overlapping period?"],
  [3, 4, "INSERT bookings (pending, hold_ends_at) + triggers (gate, student, suspension, history)"],
  [3, 0, "{ outcome: requested, booking_id }  → shown as Pending", "ret"],
  ["div", "B · Center staff decide (later)"],
  [5, 2, "POST /rpc/decide_booking  {booking, confirm, reason}  + JWT"],
  [2, 3, "decide_booking → decide_booking_checked"],
  [3, 4, "lock the period row · is_center_member · pending and hold not expired"],
  [3, 4, "confirm: registration confirmed? confirmed seats of others < quota?"],
  [3, 4, "UPDATE bookings → confirmed (or rejected with reason) + student_events signal"],
  [4, 0, "Realtime signal → app reloads: Confirmed, ticket available", "ret"],
];
function sequence(s) {
  engFrame(s, {
    kicker: "ENGINEERING · BOOKING SEQUENCE",
    title: "One booking, end to end",
    subtitle: "Every rule runs inside one transaction per call, on the server.",
    evidence: "Evidence: request_booking and decide_booking_checked (hosted function definitions, read-only, 9 Dec 2026); lib/data/supabase/supabase_booking_repositories.dart. Refusals return a reason code instead of a row.",
  });
  const x0 = 150, dx = 260, top = 150;
  const X = PARTS.map((_, i) => x0 + i * dx);
  PARTS.forEach((p, i) => {
    card(s, X[i] - 100, top, 200, 54, { fill: C.panel, stroke: p[2], rx: 10 });
    s.text(X[i], top + 24, p[0], { size: 14, weight: 600, anchor: "middle" });
    s.text(X[i], top + 42, p[1], { size: 10.5, fill: C.navy300, anchor: "middle" });
    s.line(X[i], top + 54, X[i], 950, { stroke: C.line, sw: 1.2, dash: "5 5" });
  });
  let y = top + 90;
  let k = 0;
  const insertAt = s.parts.length;
  const bars = [];
  let barStart = null;
  for (const m of SEQ) {
    if (m[0] === "div") {
      y += 6;
      s.rect(56, y - 16, 1488, 28, { rx: 8, fill: C.royal, op: 0.18 });
      s.text(72, y + 3, m[1], { size: 13, weight: 600, fill: C.royal200 });
      if (barStart !== null) { bars.push([barStart, y - 30]); barStart = null; }
      y += 42; continue;
    }
    const [a, b, text, kind] = m;
    k++;
    const xa = X[a], xb = X[b];
    const ret = kind === "ret";
    if (a === 3 && barStart === null) barStart = y - 14;
    if (a === 2 && b === 3 && barStart === null) barStart = y - 14;
    const label = `${k}  ${text}`;
    const tw = label.length * 6.55 + 16, tx = (xa + xb) / 2;
    s.line(xa, y, xb, y, { stroke: ret ? C.nile300 : C.peri, sw: 1.6, arrow: true, dash: ret ? "6 4" : undefined });
    s.rect(tx - tw / 2, y - 25, tw, 19, { rx: 6, fill: C.navy950, op: 0.92 });
    s.text(tx, y - 11, label, { size: 12, fill: ret ? C.nile300 : C.white, anchor: "middle" });
    y += 41;
  }
  if (barStart !== null) bars.push([barStart, y - 20]);
  bars.forEach(([y1, y2]) => { s.rect(X[3] - 5, y1, 10, y2 - y1, { rx: 3, fill: C.nile, op: 0.6 }); s.parts.splice(insertAt, 0, s.parts.pop()); });
}
function mermaidSeq() {
  return `%% Thanawia booking sequence. Source: request_booking / decide_booking_checked (hosted development project, 9 Dec 2026).
sequenceDiagram
  autonumber
  participant S as Student app (Flutter Notifier)
  participant R as SupabaseBookingRepository
  participant A as Supabase API (PostgREST, JWT)
  participant F as SQL function (SECURITY DEFINER)
  participant D as PostgreSQL tables
  participant C as Center Dashboard (staff)
  Note over S,D: A. The student requests a seat
  S->>R: requestBooking(period)
  R->>A: POST /rpc/request_booking {period, idempotency key} + JWT
  A->>F: auth.uid() is the signed-in student
  F->>D: SELECT booking_periods ... FOR UPDATE (serializes the period)
  F->>D: same (student, key) already stored? return the first answer
  F->>D: period_availability: open, deadline, quota confirmed <= 14 days, seats left
  F->>D: registration ok? already booked? overlapping period?
  F->>D: INSERT bookings (pending, hold_ends_at) + triggers
  F-->>S: { outcome: requested, booking_id } shown as Pending
  Note over C,D: B. Center staff decide (later)
  C->>A: POST /rpc/decide_booking {booking, confirm, reason} + JWT
  A->>F: decide_booking -> decide_booking_checked
  F->>D: lock period row, is_center_member, pending and hold not expired
  F->>D: confirm: registration confirmed? confirmed seats of others < quota?
  F->>D: UPDATE bookings -> confirmed (or rejected with reason) + student_events signal
  D-->>S: Realtime signal, app reloads: Confirmed, ticket available
`;
}

// ------------------------------------------------------------ state machine
function states(s) {
  engFrame(s, {
    kicker: "ENGINEERING · BOOKING STATES",
    title: "Booking status transitions",
    subtitle: "Four stored statuses. “Expired” is derived from the hold time and never counts as a taken seat.",
    evidence: "Evidence: bookings_status_check, decide_booking_checked, cancel_booking, cancel_booking_by_center, admin_cancel_booking, expire_holds (hosted, read-only, 9 Dec 2026).",
  });
  const o = 36;
  const box = (x, y, w, h, name, sub, col, dash) => {
    s.rect(x, y, w, h, { rx: 16, fill: C.panel, stroke: col, sw: 2, dash });
    s.text(x + 22, y + 40, name, { size: 22, weight: 600 });
    sub.forEach((l, i) => s.text(x + 22, y + 68 + i * 19, l, { size: 12.5, fill: C.navy200 }));
  };
  const lab = (x, y, t, a) => s.text(x, y, t, { size: 12, fill: C.navy200, anchor: a });
  s.circle(90, 330 + o, 9, { fill: C.white });
  box(220, 240 + o, 330, 190, "Pending", ["Seat held until hold_ends_at", "(center hold hours, default 48 h,", "capped at the join deadline)"], C.peri);
  box(820, 150 + o, 340, 170, "Confirmed", ["Seat taken. Appears in My schedule;", "tickets and attendance can follow."], C.nile300);
  box(820, 370 + o, 340, 150, "Rejected", ["Staff rejected, reason required.", "Seat released."], C.rose);
  box(1230, 250 + o, 314, 190, "Canceled", ["Seat released. ended_by records", "who ended it: student, center", "or system."], C.navy300);
  box(220, 560 + o, 330, 150, "Expired (derived)", ["Not a stored status. A pending hold past", "hold_ends_at is shown as Expired and", "ignored by every seat check."], C.amber, "6 5");

  s.poly([[99, 366], [220, 366]], { stroke: C.white, arrow: true });
  lab(104, 352, "request_booking");
  // pending -> confirmed
  s.poly([[550, 326], [770, 326], [770, 271], [820, 271]], { stroke: C.nile300, arrow: true });
  lab(566, 306, "staff confirm: registration");
  lab(566, 322 - 0, ""); lab(566, 345, "confirmed and a seat free");
  // pending -> rejected
  s.poly([[550, 400], [770, 400], [770, 481], [820, 481]], { stroke: C.rose, arrow: true });
  lab(566, 392, "staff reject with a reason");
  lab(566, 420, "(or the registration is rejected)");
  // student cancels pending (over the top)
  s.poly([[385, 276], [385, 150], [1387, 150], [1387, 286]], { stroke: C.navy300, arrow: true, dash: "6 4" });
  lab(886, 141, "student cancels a pending request", "middle");
  // pending -> expired
  s.poly([[385, 466], [385, 596]], { stroke: C.amber, arrow: true });
  lab(400, 540, "hold time passes");
  // expired -> canceled
  s.poly([[550, 670], [1387, 670], [1387, 476]], { stroke: C.amber, arrow: true, dash: "6 4" });
  lab(968, 662, "swept as canceled by system (expired_hold) · job every 5 minutes", "middle");
  // confirmed -> canceled
  s.poly([[1160, 340], [1230, 340]], { stroke: C.navy300, arrow: true });
  // legend card
  card(s, 820, 700, 724, 124, { fill: C.navy950, stroke: C.line, rx: 14 });
  s.text(842, 728, "Confirmed → Canceled", { size: 14, weight: 600, fill: C.nile300 });
  ["Student: until the cancel notice before the first lecture (default 24 h), then contact the center.",
   "Center staff: cancel_booking_by_center, reason required. Administrator: admin_cancel_booking.",
   "Payment is separate: payment_status moves not_applicable → due → partial → received."].forEach((l, i) => s.text(842, 752 + i * 20, l, { size: 11.5, fill: C.navy200 }));
  s.text(60, 782, "Every transition is written to the append-only lifecycle history by a trigger.", { size: 12.5, fill: C.navy300 });
  s.text(60, 804, "Confirming counts the confirmed bookings of others against the quota.", { size: 12.5, fill: C.navy300 });
}

export default [
  { id: "registration_workflow", out: "02_engineering_presentation/registration_workflow", w: 1600, h: 900, build: registration },
  { id: "booking_workflow", out: "02_engineering_presentation/booking_workflow", w: 1600, h: 900, build: bookingFlow },
  { id: "booking_sequence_diagram", out: "02_engineering_presentation/booking_sequence_diagram", w: 1600, h: 1010, build: sequence,
    files: () => ({ "02_engineering_presentation/booking_sequence_diagram.mmd": mermaidSeq() }) },
  { id: "booking_state_machine", out: "02_engineering_presentation/booking_state_machine", w: 1600, h: 900, build: states },
];
