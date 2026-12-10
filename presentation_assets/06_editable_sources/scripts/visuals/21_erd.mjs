import { C } from "../kit.mjs";
import { engFrame } from "../frames.mjs";
import { table, link, mermaid, DOMAIN_COLOR as D } from "../erd.mjs";

// Column lists are copied from the hosted development schema (read-only
// inspection, 9 Dec 2026), reduced to keys and the most meaningful columns.
export const T = {
  auth: { name: "auth.users", tag: "Supabase Auth", ext: true, color: D.ext, rows: [{ n: "id", t: "uuid", k: "pk" }, { n: "email", t: "text" }] },
  student: { name: "student_profiles", tag: "students only", color: D.people, rows: [
    { n: "id", t: "uuid", k: "pkfk" }, { n: "first_name · second · last", t: "text" }, { n: "area_id", t: "text", k: "fk" },
    { n: "system_id", t: "text", k: "fk" }, { n: "grade_id", t: "text", k: "fk" }, { n: "track_id", t: "text", k: "fk" },
    { n: "whatsapp_number", t: "text" }, { n: "status", t: "text" }] },
  roles: { name: "role_grants", tag: "who may act", color: D.people, rows: [
    { n: "id", t: "uuid", k: "pk" }, { n: "account_id", t: "uuid", k: "fk" }, { n: "role", t: "text" },
    { n: "center_id", t: "text", k: "fk" }, { n: "teacher_id", t: "text", k: "fk" }, { n: "status", t: "text" }, { n: "admin_level", t: "text" }] },
  reg: { name: "registrations", tag: "annual", color: D.registration, rows: [
    { n: "id", t: "uuid", k: "pk" }, { n: "student_id", t: "uuid", k: "fk" }, { n: "center_id", t: "text", k: "fk" },
    { n: "academic_year_id", t: "text", k: "fk" }, { n: "status", t: "text" }, { n: "fee_status", t: "text" },
    { n: "version", t: "int" }, { n: "previous_id", t: "uuid", k: "fk" }] },
  year: { name: "academic_years", color: D.academic, rows: [{ n: "id", t: "text", k: "pk" }, { n: "label", t: "text" }, { n: "starts_on", t: "date" }, { n: "ends_on", t: "date" }] },
  policy: { name: "registration_policies", color: D.registration, rows: [
    { n: "center_id", t: "text", k: "pkfk" }, { n: "academic_year_id", t: "text", k: "pkfk" }, { n: "enabled", t: "bool" },
    { n: "opens_on · closes_on", t: "date" }, { n: "fee_piasters", t: "int" }, { n: "hold_hours", t: "int" }, { n: "cancel_notice_hours", t: "int" }] },
  center: { name: "centers", color: D.supply, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "name", t: "text" }, { n: "verification_status", t: "text" }, { n: "status", t: "text" }, { n: "is_demo", t: "bool" }] },
  branch: { name: "branches", color: D.supply, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "center_id", t: "text", k: "fk" }, { n: "area_id", t: "text", k: "fk" },
    { n: "name", t: "text" }, { n: "address", t: "text" }, { n: "status", t: "text" }] },
  area: { name: "areas", color: D.academic, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "governorate_id", t: "text", k: "fk" }, { n: "name", t: "text" }, { n: "name_ar", t: "text" }] },
  teacher: { name: "teachers", color: D.supply, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "account_id", t: "uuid", k: "fk" }, { n: "main_subject_id", t: "text", k: "fk" },
    { n: "name", t: "text" }, { n: "verification_status", t: "text" }, { n: "archived_at", t: "tstz" }] },
  offering: { name: "offerings", tag: "a class", color: D.classes, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "teacher_id", t: "text", k: "fk" }, { n: "branch_id", t: "text", k: "fk" },
    { n: "subject_id", t: "text", k: "fk" }, { n: "system_id", t: "text", k: "fk" }, { n: "academic_year_id", t: "text", k: "fk" },
    { n: "group_label", t: "text" }, { n: "price_piasters", t: "int" }, { n: "status", t: "text" }] },
  subject: { name: "subjects", color: D.academic, rows: [{ n: "id", t: "text", k: "pk" }, { n: "name", t: "text" }, { n: "name_ar", t: "text" }, { n: "icon_key", t: "text" }] },
  period: { name: "booking_periods", tag: "month or course", color: D.booking, rows: [
    { n: "id", t: "text", k: "pk" }, { n: "offering_id", t: "text", k: "fk" }, { n: "kind", t: "text" }, { n: "starts_on · ends_on", t: "date" },
    { n: "quota", t: "int" }, { n: "price_piasters", t: "int" }, { n: "join_deadline", t: "tstz" }, { n: "bookings_open", t: "bool" }] },
  session: { name: "period_sessions", tag: "lecture dates", color: D.booking, rows: [
    { n: "period_id", t: "text", k: "pkfk" }, { n: "session_date", t: "date", k: "pk" }, { n: "start_time", t: "time", k: "pk" }, { n: "end_time", t: "time" }] },
  booking: { name: "bookings", color: D.booking, rows: [
    { n: "id", t: "uuid", k: "pk" }, { n: "period_id", t: "text", k: "fk" }, { n: "student_id", t: "uuid", k: "fk" },
    { n: "status", t: "text" }, { n: "payment_status", t: "text" }, { n: "hold_ends_at", t: "tstz" },
    { n: "idempotency_key", t: "text" }, { n: "decided_by", t: "uuid", k: "fk" }] },
};

export const RELS = [
  // parent, child, label
  ["auth.users", "student_profiles", "is", "1", "01"],
  ["auth.users", "role_grants", "granted"],
  ["auth.users", "registrations", "registers"],
  ["auth.users", "bookings", "books"],
  ["academic_years", "registrations", "year"],
  ["academic_years", "registration_policies", "year"],
  ["centers", "registrations", "at"],
  ["centers", "registration_policies", "sets"],
  ["centers", "role_grants", "staffed by"],
  ["centers", "branches", "has"],
  ["areas", "branches", "located in"],
  ["teachers", "role_grants", "account of"],
  ["teachers", "offerings", "teaches"],
  ["branches", "offerings", "hosts"],
  ["subjects", "offerings", "subject"],
  ["offerings", "booking_periods", "offers"],
  ["booking_periods", "period_sessions", "lists"],
  ["booking_periods", "bookings", "holds seats"],
];

const H = (t) => 30 + t.rows.length * 19 + 8;

function build(s) {
  engFrame(s, {
    kicker: "ENGINEERING · DATA MODEL",
    title: "Presentation ERD: from a student to a seat",
    subtitle: "15 of the 59 public tables. Reference data is reduced to the keys the booking engine uses.",
    evidence: "Evidence: hosted development schema (information_schema and pg_constraint, read-only, 9 Dec 2026) compared with supabase/migrations 1–54. Full detail: database_erd_detailed.png.",
  });
  const top = 158, gap = 54, W = 250;
  const X = [48, 340, 632, 924, 1276];
  const g = {};
  let y = top;
  const stack = (col, w, keys) => {
    let yy = top;
    for (const k of keys) { g[k] = table(s, X[col], yy, w, T[k]); yy += H(T[k]) + gap; }
  };
  stack(0, 236, ["auth", "student", "roles"]);
  stack(1, W, ["reg", "year", "policy"]);
  stack(2, W, ["center", "branch", "area"]);
  stack(3, W, ["teacher", "offering", "subject"]);
  stack(4, 270, ["period", "session", "booking"]);

  const L = (gg, side, row, frac) => ({ g: gg, side, row, frac });
  // identity
  link(s, L(g.auth, "b", null, 0.5), L(g.student, "t", null, 0.5), "1", "01", { stub: 8 });
  link(s, L(g.auth, "l", "id"), L(g.roles, "l", "account_id"), "1", "n", { stub: 14, mid: 30 });
  link(s, L(g.auth, "r", "id"), L(g.reg, "l", "student_id"), "1", "n", { mid: 312 });
  // auth.users -> bookings along the top and the right edge
  const cx = g.auth.x + 118;
  link(s, L(g.auth, "t", null, 0.5), L(g.booking, "r", "student_id"), "1", "n", { stub: 0, pts: [[cx, 140], [1584, 140], [1584, g.booking.rowY("student_id")]] });
  // registration
  link(s, L(g.reg, "r", "center_id"), L(g.center, "l", "id"), "n", "1", { mid: 603 });
  link(s, L(g.reg, "b", null, 0.5), L(g.year, "t", null, 0.5), "n", "1", { stub: 12 });
  link(s, L(g.policy, "t", null, 0.5), L(g.year, "b", null, 0.5), "n", "1", { stub: 12 });
  link(s, L(g.policy, "r", "center_id"), L(g.center, "l", "id"), "n", "1", { mid: 620 });
  // authorization links (dashed): role_grants -> centers, -> teachers
  const gapY = g.year.y + g.year.h + gap / 2;
  link(s, L(g.roles, "r", "center_id"), L(g.center, "l", "id"), "n", "1", { stub: 0, color: C.navy400, dash: "5 4",
    pts: [[310, g.roles.rowY("center_id")], [310, gapY], [611, gapY], [611, g.center.rowY("id")]] });
  const bY = Math.max(...Object.values(g).map((q) => q.y + q.h)) + 24;
  link(s, L(g.roles, "b", null, 0.5), L(g.teacher, "l", "id"), "n", "1", { stub: 0, color: C.navy400, dash: "5 4",
    pts: [[g.roles.x + 118, bY], [912, bY], [912, g.teacher.rowY("id")]] });
  // supply
  link(s, L(g.center, "b", null, 0.5), L(g.branch, "t", null, 0.5), "1", "n", { stub: 12 });
  link(s, L(g.area, "t", null, 0.5), L(g.branch, "b", null, 0.5), "1", "n", { stub: 12 });
  link(s, L(g.branch, "r", "id"), L(g.offering, "l", "branch_id"), "1", "n", { mid: 896 });
  link(s, L(g.teacher, "b", null, 0.5), L(g.offering, "t", null, 0.5), "1", "n", { stub: 12 });
  link(s, L(g.subject, "t", null, 0.5), L(g.offering, "b", null, 0.5), "1", "n", { stub: 12 });
  // classes and booking
  link(s, L(g.offering, "r", "id"), L(g.period, "l", "offering_id"), "1", "n", { mid: 1225 });
  link(s, L(g.period, "b", null, 0.5), L(g.session, "t", null, 0.5), "1", "n", { stub: 12 });
  link(s, L(g.period, "r", "id"), L(g.booking, "r", "period_id"), "1", "n", { stub: 0, pts: [[1566, g.period.rowY("id")], [1566, g.booking.rowY("period_id")]] });

  // legend
  const ly = 828;
  s.text(48, ly, "READING GUIDE", { size: 11, weight: 600, fill: C.navy400, ls: 1.4 });
  const items = [["Users and access", D.people], ["Academic reference", D.academic], ["Teachers and centers", D.supply], ["Classes", D.classes], ["Registration", D.registration], ["Booking", D.booking]];
  let lx = 48;
  items.forEach(([label, col]) => { s.rect(lx, ly + 14, 14, 14, { rx: 3, fill: col }); s.text(lx + 22, ly + 26, label, { size: 12, fill: C.navy200 }); lx += 30 + label.length * 7.6; });
  s.text(48, ly + 52, "PK primary key · FK foreign key · crow's foot = many, double bar = exactly one, circle = optional · dashed grey = authorization link (role_grants).", { size: 12, fill: C.navy300 });
  s.text(48, ly + 72, "Teachers and centers are also linked many-to-many through teacher_center_affiliations (shown in the detailed ERD). auth.users belongs to Supabase Auth (schema auth).", { size: 12, fill: C.navy300 });
}

export default [
  {
    id: "database_erd", out: "02_engineering_presentation/database_erd", w: 1600, h: 960, build,
    files: () => ({
      "02_engineering_presentation/database_erd.mmd":
        "%% Thanawia presentation ERD (15 of 59 public tables). Source: hosted development schema, 9 Dec 2026.\n" +
        mermaid(Object.values(T), RELS),
    }),
  },
];
