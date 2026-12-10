import { C, darkBg, card, pill } from "../kit.mjs";
import { engFrame } from "../frames.mjs";

const BRAND = { flutter: "#54C5F8", dart: "#2CB7F6", supabase: "#3ECF8E", postgresql: "#6C9BD2", git: "#F5603B", github: "#FFFFFF", android: "#3DDC84", apple: "#E8EAF2" };
const wrap = (s, x, y, text, max, o = {}) => {
  const words = text.split(" "); let line = "", ly = y;
  for (const w of words) { if ((line + " " + w).trim().length > max) { s.text(x, ly, line, o); ly += (o.lh ?? (o.size ?? 13) * 1.45); line = w; } else line = (line + " " + w).trim(); }
  s.text(x, ly, line, o);
  return ly;
};
function logoTile(s, x, y, w, h, { name, icon, color, sub, dash }) {
  card(s, x, y, w, h, { fill: C.panel, stroke: C.line, rx: 12, dash });
  s.iconC(icon, x + 34, y + h / 2, 30, color);
  s.text(x + 66, y + h / 2 + (sub ? -2 : 5), name, { size: 15, weight: 600 });
  if (sub) s.text(x + 66, y + h / 2 + 16, sub, { size: 11.5, fill: C.navy300 });
}

// ---------------------------------------------------------------- stack
function stack(s) {
  engFrame(s, {
    kicker: "ENGINEERING · TECHNOLOGY STACK",
    title: "What Thanawia is built with",
    subtitle: "Taken from pubspec.yaml, the migrations and the toolchain in use. Nothing here is aspirational.",
    evidence: "Evidence: pubspec.yaml (flutter_riverpod 3.5.0, go_router 18.1.4, supabase_flutter 2.18.3), SDK ^3.12.2, supabase/migrations, supabase/local-postgres, git remote. Brand marks: simple_icons (CC0). No AI services are used.",
  });
  const groups = [
    ["Client", C.peri, [
      ["Flutter 3.44", "s_flutter", BRAND.flutter, "UI toolkit, one codebase"],
      ["Dart 3.12", "s_dart", BRAND.dart, "language, sound null safety"],
      ["Riverpod 3.5", "m_hub_outlined", C.peri, "state and dependency injection"],
      ["go_router 18", "m_route_outlined", C.peri, "navigation and guards"],
      ["supabase_flutter 2.18", "s_supabase", BRAND.supabase, "client for Auth and REST"],
      ["Local packages", "m_layers_outlined", C.peri, "secure storage, QR, intl, url launcher"],
    ]],
    ["Backend", C.nile300, [
      ["Supabase", "s_supabase", BRAND.supabase, "Auth, REST API, Realtime, Storage"],
      ["PostgreSQL", "s_postgresql", BRAND.postgresql, "59 tables, RLS, constraints"],
      ["SQL and PL/pgSQL", "m_rule_outlined", C.nile300, "351 functions hold the rules"],
      ["REST API", "m_dns_outlined", C.nile300, "PostgREST tables and rpc calls"],
      ["pg_cron", "m_schedule_outlined", C.nile300, "hold expiry and signal cleanup"],
      ["pgcrypto and Vault", "m_key_outlined", C.nile300, "extensions installed on the project"],
    ]],
    ["Platforms", C.amber, [
      ["Android", "s_android", BRAND.android, "run and captured on emulators"],
      ["iOS", "s_apple", BRAND.apple, "project present; no iOS build made here"],
      ["Flutter Web", "m_web_outlined", C.amber, "three management dashboards only"],
    ]],
    ["Tooling", C.royal300, [
      ["Visual Studio Code", "m_computer_outlined", C.royal300, "editor with the Dart tooling"],
      ["Git", "s_git", BRAND.git, "214 commits on this repository"],
      ["GitHub", "s_github", BRAND.github, "remote repository (origin)"],
      ["Local PostgreSQL tests", "m_science_outlined", C.royal300, "SQL and race tests, never on hosted"],
    ]],
  ];
  const colX = [56, 570, 1084, 1084];
  let y1 = 150, y2 = 150;
  groups.forEach((g, gi) => {
    const x = gi < 2 ? 56 + gi * 514 : 1084;
    const y = gi === 2 ? 150 : gi === 3 ? 150 + 3 * 60 + 40 : 150;
    s.text(x, y + 6, g[0].toUpperCase(), { size: 12.5, weight: 600, fill: g[1], ls: 1.6 });
    g[2].forEach((t, i) => logoTile(s, x, y + 22 + i * 60, 460, 52, { name: t[0], icon: t[1], color: t[2], sub: t[3] }));
  });
  s.text(56, 650, "", {});
  card(s, 56, 690, 1488, 130, { fill: C.navy950, stroke: C.line, rx: 14 });
  s.text(78, 720, "NOT IN THE STACK", { size: 12, weight: 600, fill: C.amber, ls: 1.4 });
  wrap(s, 78, 748, "No Edge Functions, no AI or machine-learning services, no online payment provider, no push-notification service (notifications are in-app only), no GPS or in-app maps. A CAPTCHA provider (Cloudflare Turnstile) and a transactional email provider are planned release items, not integrated production services.", 175, { size: 13.5, fill: C.navy200, lh: 22 });
}

// ------------------------------------------------------------ deployment
function deployment(s) {
  engFrame(s, {
    kicker: "ENGINEERING · DEPLOYMENT",
    title: "What exists, what is for testing, what is planned",
    subtitle: "One hosted development backend exists. There is no production project and no store release.",
    evidence: "Evidence: supabase/migrations and the hosted project (read-only), docs/production/ (plans, paused), android/app/build.gradle.kts (com.thanawia.app and .dev), build outputs. Nothing planned here has been purchased or deployed.",
  });
  const lg = [["Existing hosted infrastructure", C.nile300, undefined], ["Development and testing", C.peri, undefined], ["Planned, not delivered", C.amber, "5 4"]];
  lg.forEach(([t, col, d], i) => { s.rect(56 + i * 330, 134, 22, 14, { rx: 3, fill: d ? "none" : col, stroke: col, sw: 1.5, dash: d }); s.text(86 + i * 330, 146, t, { size: 12.5, fill: C.navy100 }); });
  const box = (x, y, w, h, title, lines, col, dash, icon) => {
    card(s, x, y, w, h, { fill: C.panel, stroke: col, sw: 1.6, rx: 14, dash });
    s.iconC(icon, x + 34, y + 38, 26, col);
    s.text(x + 62, y + 44, title, { size: 15.5, weight: 600 });
    lines.forEach((l, i) => s.text(x + 22, y + 82 + i * 20, l, { size: 12, fill: C.navy200 }));
  };
  // left: clients
  box(56, 180, 420, 130, "Student app (debug build)", ["Runs on Android emulators and devices", "Application id com.thanawia.app.dev", "Reads the development backend"], C.peri, undefined, "m_phone_android_outlined");
  box(56, 330, 420, 130, "Dashboards (Flutter Web)", ["Center, Teacher and Admin apps", "Run from local builds against the", "development backend; no web hosting"], C.peri, undefined, "m_desktop_windows_outlined");
  box(56, 480, 420, 130, "Local test stack", ["PostgreSQL and PostgREST on the PC for", "SQL, security and race tests.", "Never pointed at the hosted project"], C.peri, undefined, "m_science_outlined");
  // middle: hosted
  box(590, 180, 420, 150, "Supabase development project", ["Hosted. Migrations 1 to 54 applied;", "55 (booking packages) is local only", "Auth, REST API, Realtime, Storage"], C.nile300, undefined, "m_cloud_outlined");
  box(590, 350, 420, 130, "PostgreSQL database", ["59 tables, RLS on all, 351 functions", "pg_cron: hold expiry, signal cleanup", "Synthetic demo rows are flagged is_demo"], C.nile300, undefined, "m_storage_outlined");
  s.line(800, 330, 800, 350, { stroke: C.nile300, sw: 1.6, arrow: true });
  box(590, 500, 420, 110, "Supabase Storage", ["Photo buckets for teachers and centers"], C.nile300, undefined, "m_folder_outlined");
  s.poly([[476, 245], [590, 245]], { stroke: C.peri, arrow: true, arrowStart: true });
  s.poly([[476, 395], [533, 395], [533, 290], [590, 290]], { stroke: C.peri, arrow: true, arrowStart: true });
  // right: planned
  box(1124, 180, 420, 130, "Production Supabase project", ["Separate project, own keys and accounts", "Proposal only; provisioning paused", "No production data exists"], C.amber, "5 4", "m_rocket_launch_outlined");
  box(1124, 330, 420, 130, "Google Play and App Store", ["Public distribution is planned.", "No store listing or upload exists.", "Release signing needs owner accounts"], C.amber, "5 4", "m_phone_android_outlined");
  box(1124, 480, 420, 130, "Dashboard web hosting", ["Hosting for the three dashboards is", "proposed (static hosting), not set up", "Domain ownership is undecided"], C.amber, "5 4", "m_public_outlined");
  s.poly([[1010, 245], [1124, 245]], { stroke: C.amber, dash: "5 4", arrow: true });
  card(s, 56, 640, 1488, 170, { fill: C.navy950, stroke: C.line, rx: 14 });
  s.text(78, 672, "HONEST STATUS", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  wrap(s, 78, 700, "The hosted backend is a development project that also holds the owner's real catalog entries and fictional demo rows. The platform switch for real bookings reads ON there, one class has a booking authorization and no center has opened annual registration. Environment guards stop a production build from using the development project.", 175, { size: 13.5, fill: C.navy200, lh: 22 });
}

// --------------------------------------------------------------- testing
function testing(s) {
  engFrame(s, {
    kicker: "ENGINEERING · TESTING AND QUALITY",
    title: "How the system is tested",
    subtitle: "Counts are from this repository on 9 Dec 2026. Results are from a run in a scratch copy; hosted tests were not run.",
    evidence: "Evidence: test/ (130 root test files, 28 in apps and packages), supabase/tests (36 SQL files), supabase/local-postgres (Python), flutter test and flutter analyze run in a scratch copy of the working tree.",
  });
  const bars = [["data (repositories, rules, fakes)", 42], ["features (screens)", 28], ["design_system", 18], ["display (formatters)", 14], ["supabase_integration", 6], ["core", 5], ["journeys", 4], ["policy", 4], ["tool", 3], ["brand", 2], ["routing", 2], ["performance · production · root", 3]];
  card(s, 56, 140, 760, 560, { fill: C.panel, stroke: C.line, rx: 16 });
  s.text(80, 174, "ROOT PACKAGE TEST FILES BY AREA", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  bars.forEach(([n, v], i) => {
    const y = 200 + i * 40;
    s.text(80, y + 18, n, { size: 12.5, fill: C.navy100 });
    s.rect(330, y + 4, v * 10, 18, { rx: 5, fill: i < 2 ? C.nile : C.royal300, op: 0.9 });
    s.text(336 + v * 10, y + 19, String(v), { size: 12.5, weight: 600 });
  });
  const stat = (x, y, big, label, sub, col) => {
    card(s, x, y, 340, 130, { fill: C.panel, stroke: col, rx: 14 });
    s.text(x + 22, y + 58, big, { size: 38, weight: 600, fill: col });
    s.text(x + 22, y + 86, label, { size: 14, weight: 600 });
    s.text(x + 22, y + 108, sub, { size: 11.5, fill: C.navy300 });
  };
  stat(850, 140, "2123", "tests passed", "flutter test, root package", C.nile300);
  stat(1204, 140, "63", "skipped", "integration tests need a local database", C.amber);
  stat(850, 290, "2", "failed", "read files left out of the scratch copy", C.rose);
  stat(1204, 290, "10", "analyzer hints", "info level, in one uncommitted test file", C.peri);
  card(s, 850, 440, 694, 260, { fill: C.panel, stroke: C.line, rx: 14 });
  s.text(872, 472, "OTHER LAYERS (EXIST, NOT RUN HERE)", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  ["36 SQL test files for RLS, booking rules, grants and security", "Python concurrency and race tests on a local PostgreSQL", "Dashboard and package tests: 28 files under apps/ and packages/", "Hosted real-session checks (tool/hosted_*): not run, they touch the hosted project"].forEach((l, i) => {
    s.circle(878, 500 + i * 40 - 4, 3.5, { fill: C.peri }); wrap(s, 892, 500 + i * 40, l, 66, { size: 12.5, fill: C.navy100, lh: 16 });
  });
  card(s, 56, 724, 1488, 86, { fill: C.navy950, stroke: C.amber, rx: 14, dash: "6 4" });
  s.text(78, 756, "LIMITS", { size: 12, weight: 600, fill: C.amber, ls: 1.4 });
  wrap(s, 78, 780, "The two failures come from running in a copy without app_identity/ and docs/; they were not re-run in the repository. Manual acceptance (camera scanner, dashboards, admin analytics) is still pending according to the project notes.", 190, { size: 12.5, fill: C.navy200, lh: 18 });
}

// ------------------------------------------------------------------ hero
function hero(s) {
  darkBg(s);
  s.symbol(56, 40, 34, "dark");
  s.wordmark(56 + s.symbolWidth(34) + 16, 45, 26, "white");
  s.text(56, 124, "How Thanawia is built, integrated and protected", { size: 34, weight: 600 });
  s.text(56, 154, "One Flutter codebase, one Supabase backend, the rules in PostgreSQL.", { size: 16, fill: C.navy300 });
  const P = (x, y, w, h, title, col, fn) => { card(s, x, y, w, h, { fill: C.panel, stroke: col, rx: 16 }); s.text(x + 22, y + 34, title, { size: 12, weight: 600, fill: col, ls: 1.5 }); fn(x, y, w, h); };
  // architecture
  P(56, 190, 480, 300, "ARCHITECTURE", C.peri, (x, y) => {
    ["Views", "ViewModels · Riverpod", "Repositories", "Supabase client"].forEach((t, i) => {
      s.rect(x + 22, y + 56 + i * 54, 200, 42, { rx: 9, fill: C.panel2, stroke: C.line });
      s.text(x + 122, y + 82 + i * 54, t, { size: 13, anchor: "middle", weight: 500 });
      if (i < 3) s.line(x + 122, y + 98 + i * 54, x + 122, y + 110 + i * 54, { stroke: C.navy500, arrow: true });
    });
    s.line(x + 222, y + 233, x + 262, y + 233, { stroke: C.peri, sw: 1.8, arrow: true });
    s.rect(x + 262, y + 56, 196, 216, { rx: 12, fill: C.navy950, stroke: C.nile });
    ["Auth", "REST + RPC", "Realtime", "Storage", "PostgreSQL"].forEach((t, i) => s.text(x + 360, y + 92 + i * 38, t, { size: 13.5, anchor: "middle", fill: i === 4 ? C.nile300 : C.white, weight: i === 4 ? 600 : 400 }));
  });
  // database
  P(556, 190, 480, 300, "DATA MODEL", C.nile300, (x, y) => {
    [["59", "tables"], ["110", "foreign keys"], ["69", "RLS policies"], ["351", "SQL functions"]].forEach((n, i) => {
      const cx = x + 22 + (i % 2) * 222, cy = y + 56 + Math.floor(i / 2) * 110;
      s.rect(cx, cy, 206, 94, { rx: 12, fill: C.panel2, stroke: C.line });
      s.text(cx + 18, cy + 52, n[0], { size: 36, weight: 600, fill: C.nile300 });
      s.text(cx + 18, cy + 76, n[1], { size: 13, fill: C.navy200 });
    });
    s.text(x + 22, y + 284, "9 domains from accounts to attendance and audit", { size: 12, fill: C.navy300 });
  });
  // booking engine
  P(1056, 190, 488, 300, "BOOKING ENGINE", C.amber, (x, y) => {
    const st = [["Pending", C.peri], ["Confirmed", C.nile300], ["Rejected", C.rose], ["Canceled", C.navy300]];
    st.forEach((t, i) => { const cx = x + 22 + (i % 2) * 226, cy = y + 56 + Math.floor(i / 2) * 64; s.rect(cx, cy, 210, 48, { rx: 24, fill: "none", stroke: t[1], sw: 1.8 }); s.text(cx + 105, cy + 30, t[0], { size: 14, weight: 600, anchor: "middle", fill: t[1] }); });
    ["Seat lock per period, idempotency key", "Hold 48 h; staff re-check the seat", "Confirmation and payment are separate"].forEach((l, i) => { s.circle(x + 30, y + 202 + i * 28 - 4, 3.5, { fill: C.amber }); s.text(x + 44, y + 202 + i * 28, l, { size: 13, fill: C.navy100 }); });
  });
  // security
  P(56, 510, 480, 300, "SECURITY LAYERS", C.royal300, (x, y) => {
    ["Client: publishable key only", "Auth: JWT, PKCE links, 2-step admins", "API: SELECT-only grants on bookings", "RLS: 59 of 59 tables", "Functions: 312 SECURITY DEFINER", "History: append-only audit"].forEach((l, i) => {
      s.rect(x + 22, y + 52 + i * 38, 436, 30, { rx: 8, fill: C.panel2, stroke: C.line });
      s.circle(x + 40, y + 67 + i * 38, 5, { fill: i % 2 ? C.nile300 : C.peri });
      s.text(x + 56, y + 72 + i * 38, l, { size: 13, fill: C.navy100 });
    });
  });
  // stack
  P(556, 510, 480, 300, "STACK", C.peri, (x, y) => {
    [["s_flutter", BRAND.flutter, "Flutter"], ["s_dart", BRAND.dart, "Dart"], ["s_supabase", BRAND.supabase, "Supabase"], ["s_postgresql", BRAND.postgresql, "PostgreSQL"], ["s_android", BRAND.android, "Android"], ["s_apple", BRAND.apple, "iOS"], ["s_git", BRAND.git, "Git"], ["s_github", BRAND.github, "GitHub"]].forEach((t, i) => {
      const cx = x + 22 + (i % 4) * 110, cy = y + 56 + Math.floor(i / 4) * 100;
      s.rect(cx, cy, 98, 84, { rx: 12, fill: C.panel2, stroke: C.line });
      s.iconC(t[0], cx + 49, cy + 30, 32, t[1]);
      s.text(cx + 49, cy + 68, t[2], { size: 12, anchor: "middle", fill: C.navy100 });
    });
    s.text(x + 22, y + 282, "Riverpod · go_router · supabase_flutter", { size: 12, fill: C.navy300 });
  });
  // deployment
  P(1056, 510, 488, 300, "DEPLOYMENT", C.nile300, (x, y) => {
    s.rect(x + 22, y + 56, 210, 52, { rx: 10, fill: C.panel2, stroke: C.peri }); s.text(x + 127, y + 87, "App (emulator)", { size: 13, anchor: "middle" });
    s.rect(x + 256, y + 56, 210, 52, { rx: 10, fill: C.panel2, stroke: C.nile }); s.text(x + 361, y + 87, "Supabase dev project", { size: 13, anchor: "middle" });
    s.line(x + 232, y + 82, x + 256, y + 82, { stroke: C.nile300, arrow: true });
    s.rect(x + 22, y + 140, 210, 52, { rx: 10, stroke: C.amber, dash: "5 4" }); s.text(x + 127, y + 171, "Play Store · App Store", { size: 13, anchor: "middle", fill: C.amber });
    s.rect(x + 256, y + 140, 210, 52, { rx: 10, stroke: C.amber, dash: "5 4" }); s.text(x + 361, y + 171, "Production project", { size: 13, anchor: "middle", fill: C.amber });
    s.text(x + 22, y + 232, "Solid: exists today. Dashed: planned only.", { size: 13, fill: C.navy100 });
    s.text(x + 22, y + 256, "No store listing and no production project yet.", { size: 12, fill: C.navy300 });
  });
  s.text(56, 850, "Counts from the hosted development schema (read-only, 9 Dec 2026) and the repository. Details: 02_engineering_presentation.", { size: 11.5, fill: C.navy400 });
}

export default [
  { id: "technology_stack", out: "02_engineering_presentation/technology_stack", w: 1600, h: 900, build: stack },
  { id: "deployment_architecture", out: "02_engineering_presentation/deployment_architecture", w: 1600, h: 900, build: deployment },
  { id: "testing_strategy", out: "02_engineering_presentation/testing_strategy", w: 1600, h: 900, build: testing },
  { id: "engineering_presentation_hero", out: "02_engineering_presentation/engineering_presentation_hero", w: 1600, h: 900, pngWidth: 2560, build: hero },
];
