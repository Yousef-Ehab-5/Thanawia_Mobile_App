import { C, card } from "../kit.mjs";
import { engFrame, layerRow } from "../frames.mjs";

function nodeBox(s, x, y, w, h, { title, body, accent = C.peri, icon, fill = C.panel, dash }) {
  card(s, x, y, w, h, { fill, rx: 12, dash });
  s.rect(x, y + 12, 3, h - 24, { fill: accent, rx: 1.5 });
  if (icon) s.iconC(icon, x + 30, y + 28, 22, accent);
  s.text(x + (icon ? 52 : 18), y + 33, title, { size: 14.5, weight: 600 });
  body.forEach((l, i) => s.text(x + 18, y + 58 + i * 17, l, { size: 12, fill: C.navy200 }));
}

function auth(s) {
  engFrame(s, {
    kicker: "ENGINEERING · AUTHENTICATION",
    title: "Accounts, sessions and recovery",
    subtitle: "Supabase Auth handles identity. The database decides what an account may do.",
    evidence: "Evidence: lib/data/auth/ (supabase_auth_repository, auth_links, account_rules), lib/routing/app_router.dart, migrations 24 and 28. Email-confirmation status of the hosted project is a setting that was not re-read here.",
  });
  const nw = 212, nh = 124, xs = [226, 478, 730, 982];
  const rows = [
    { y: 146, label: "SIGN UP", color: C.peri, nodes: [
      { t: "Create account", b: ["Names, birth date (10 to 30),", "WhatsApp, email, password,", "area, system, grade, track."], i: "m_person_add_alt_outlined" },
      { t: "Supabase Auth sign-up", b: ["Email and password. The link", "returns to thanawia://auth-callback.", "CAPTCHA only if a key is set."], i: "m_vpn_key_outlined" },
      { t: "Profiles written", b: ["A database function copies the", "details into account_profiles and", "student_profiles, then clears them."], i: "m_table_chart_outlined" },
      { t: "Confirm or continue", b: ["Confirmation on: neutral message,", "the emailed link signs in (PKCE).", "Off (development): signed in."], i: "m_email_outlined" },
    ] },
    { y: 296, label: "SIGN IN", color: C.nile300, nodes: [
      { t: "Email and password", b: ["Same message for a wrong email", "or password; too many attempts", "are told to wait."], i: "m_login_outlined" },
      { t: "signInWithPassword", b: ["Supabase Auth checks the", "credentials and issues a JWT", "and a refresh token."], i: "m_vpn_key_outlined" },
      { t: "Session kept safely", b: ["Stored with flutter_secure_storage.", "Every request carries the JWT;", "auth.uid() is the caller."], i: "m_shield_outlined" },
      { t: "Router guard", b: ["Active student profile? Go on.", "No profile: Complete your student", "profile. Suspended: refused."], i: "m_rule_outlined" },
    ] },
    { y: 446, label: "RECOVER · LEAVE", color: C.amber, nodes: [
      { t: "Forgot password", b: ["Asks for the email only. The", "answer never says whether an", "account exists."], i: "m_lock_outlined" },
      { t: "Reset link", b: ["Opens the app, exchanges the", "one-time code with the secret", "verifier held on the phone."], i: "m_link_outlined" },
      { t: "Sign out", b: ["Ends the session on the phone", "and clears stored tokens."], i: "m_logout_outlined" },
      { t: "Delete account", b: ["Password asked again, then", "delete_my_account removes the", "account and its own records."], i: "m_block_outlined" },
    ] },
  ];
  rows.forEach((r) => {
    s.rect(56, r.y, 150, nh, { rx: 12, fill: r.color, op: 0.12 });
    s.rect(56, r.y, 150, nh, { rx: 12, stroke: r.color, sw: 1.2 });
    s.text(131, r.y + nh / 2 + 5, r.label, { size: 12.5, weight: 600, fill: r.color, anchor: "middle", ls: 1.4 });
    r.nodes.forEach((n, i) => {
      nodeBox(s, xs[i], r.y, nw, nh, { title: n.t, body: n.b, accent: r.color, icon: n.i });
      if (i < 3) s.poly([[xs[i] + nw, r.y + nh / 2], [xs[i + 1], r.y + nh / 2]], { stroke: r.color, arrow: true });
    });
  });
  // sign-up result continues into sign-in session
  s.poly([[1088, 270], [1088, 296]], { stroke: C.peri, arrow: true });

  // authorization boundaries
  card(s, 1226, 146, 318, 424, { fill: C.navy950, stroke: C.royal, sw: 1.4, rx: 14 });
  s.iconC("m_admin_panel_settings_outlined", 1256, 178, 24, C.peri);
  s.text(1278, 184, "Authorization boundaries", { size: 15, weight: 600 });
  const bl = [
    ["Identity is not permission", "Sign-up details are copied, then cleared; they never decide access."],
    ["Roles come from role_grants", "Only through invitations, never from sign-up or client code."],
    ["Students see their own rows", "RLS compares auth.uid() and an active account."],
    ["Suspension is one meaning", "Roles are ignored and new requests refused."],
    ["Administrators need two steps", "A second factor (aal2) for every admin function."],
  ];
  let by = 224;
  bl.forEach(([t, b]) => {
    s.circle(1246, by - 4, 3.5, { fill: C.nile300 });
    s.text(1260, by, t, { size: 12.5, weight: 600 });
    const words = b.split(" "); let line = "", ly = by + 17;
    for (const w of words) { if ((line + " " + w).length > 40) { s.text(1260, ly, line, { size: 11.5, fill: C.navy300 }); ly += 15; line = w; } else line = line ? line + " " + w : w; }
    s.text(1260, ly, line, { size: 11.5, fill: C.navy300 });
    by = ly + 32;
  });

  // bottom notes
  card(s, 56, 604, 1488, 212, { fill: C.panel, stroke: C.line, rx: 14 });
  s.text(78, 634, "WHAT IS DEFENDED, AND WHERE", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  const cols = [
    ["No account probing", "Sign-up with an existing address, password reset and sign-in give the same neutral answers. Invitations for staff, teachers and administrators use one-time codes that expire in 7 days and are rate limited."],
    ["Links cannot be stolen", "Email links use PKCE: the code in the link is useless without a secret that never leaves the student's phone. The implicit token flow is refused. Verified App Links are planned before release."],
    ["Known limits", "Development uses a custom link scheme. CAPTCHA is off in development. Email confirmation must be on before real students. These are release items, not finished work."],
  ];
  cols.forEach((c, i) => {
    const x = 78 + i * 490;
    s.text(x, 668, c[0], { size: 14, weight: 600 });
    const words = c[1].split(" "); let line = "", ly = 692;
    for (const w of words) { if ((line + " " + w).length > 58) { s.text(x, ly, line, { size: 12, fill: C.navy200 }); ly += 18; line = w; } else line = line ? line + " " + w : w; }
    s.text(x, ly, line, { size: 12, fill: C.navy200 });
  });
}

function security(s) {
  engFrame(s, {
    kicker: "ENGINEERING · SECURITY ARCHITECTURE",
    title: "Six layers between a request and the data",
    subtitle: "Each layer is verified in the repository or the hosted development schema. None is a claim of completeness.",
    evidence: "Evidence: hosted development schema counts (read-only, 9 Dec 2026); supabase/migrations; docs/decisions/accounts-security-review.md. Production security review is not complete (docs/release/production-readiness.md).",
  });
  const layers = [
    ["m_phone_android_outlined", "1 · Client", "Publishable key only; no service-role key in any app. Views never touch the database. Session in secure storage.", C.peri],
    ["m_vpn_key_outlined", "2 · Identity and transport", "HTTPS to Supabase. A JWT on every request; PKCE email links; administrators need a second factor (aal2).", C.royal300],
    ["m_dns_outlined", "3 · API exposure", "Public catalog tables are readable by anon. Student-record tables give authenticated users SELECT only. 16 of 351 functions run for anon; 192 for authenticated.", C.nile300],
    ["m_shield_outlined", "4 · Row Level Security", "Enabled on 59 of 59 tables, 69 policies. Students read their own rows; centers their center's; teachers their own classes. A restrictive policy hides demo rows in real-catalog mode.", C.nile300],
    ["m_rule_outlined", "5 · Server-side rules", "312 SECURITY DEFINER functions with a fixed search path make every status change. Triggers refuse unauthorized real bookings and registrations, suspended accounts and demo data in production.", C.amber],
    ["m_fact_check_outlined", "6 · Integrity and audit", "110 foreign keys, status CHECK constraints, unique idempotency keys. Append-only lifecycle, audit and attendance histories record who did what.", C.amber],
  ];
  layers.forEach((l, i) => {
    const y = 140 + i * 100, w = 1000 - i * 0;
    card(s, 56, y, 1000, 88, { fill: i % 2 ? C.panel : C.panel2, stroke: l[3], rx: 14 });
    s.rect(56, y + 14, 4, 60, { fill: l[3], rx: 2 });
    s.iconC(l[0], 98, y + 44, 28, l[3]);
    s.text(134, y + 34, l[1], { size: 16, weight: 600 });
    const words = l[2].split(" "); let line = "", ly = y + 56;
    for (const wd of words) { if ((line + " " + wd).length > 100) { s.text(134, ly, line, { size: 12.5, fill: C.navy200 }); ly += 17; line = wd; } else line = line ? line + " " + wd : wd; }
    s.text(134, ly, line, { size: 12.5, fill: C.navy200 });
    if (i < 5) s.line(556, y + 88, 556, y + 100, { stroke: C.navy500, sw: 1.4, arrow: true });
  });
  // right: roles + limits
  card(s, 1086, 140, 458, 316, { fill: C.navy950, stroke: C.royal, sw: 1.4, rx: 14 });
  s.text(1108, 170, "WHO MAY DO WHAT", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  const roles = [
    ["Student", "own profile, registrations, bookings, tickets", C.peri],
    ["Teacher", "own classes; minimum fields of confirmed students; no payments", C.nile300],
    ["Center owner or staff", "one center only; decisions through functions", C.amber],
    ["Administrator", "approvals, audit, settings; no bypass of center or teacher checks", C.rose],
  ];
  roles.forEach((r, i) => {
    const y = 198 + i * 62;
    s.circle(1114, y + 4, 6, { fill: r[2] });
    s.text(1132, y + 9, r[0], { size: 14, weight: 600 });
    const words = r[1].split(" "); let line = "", ly = y + 29;
    for (const wd of words) { if ((line + " " + wd).length > 56) { s.text(1132, ly, line, { size: 12, fill: C.navy300 }); ly += 15; line = wd; } else line = line ? line + " " + wd : wd; }
    s.text(1132, ly, line, { size: 12, fill: C.navy300 });
  });
  card(s, 1086, 476, 458, 264, { fill: C.panel, stroke: C.amber, rx: 14, dash: "6 4" });
  s.iconC("m_warning_amber_outlined", 1112, 506, 22, C.amber);
  s.text(1134, 512, "Not claimed", { size: 15, weight: 600, fill: C.amber });
  ["This is the hosted development project. No production", "project exists. A production security review, email", "confirmation, CAPTCHA and verified app links are", "release items still to do.",
   "", "How the three dashboards keep browser sessions", "was not reviewed for this package."].forEach((l, i) => s.text(1108, 542 + i * 18, l, { size: 12, fill: C.navy200 }));
}

export default [
  { id: "authentication_flow", out: "02_engineering_presentation/authentication_flow", w: 1600, h: 900, build: auth,
    files: () => ({ "02_engineering_presentation/authentication_flow.mmd": `%% Thanawia authentication flow. Source: lib/data/auth, lib/routing/app_router.dart, migrations 24 and 28.
flowchart LR
  subgraph SignUp
    A[Create account form] --> B[Supabase Auth signUp<br/>redirect thanawia://auth-callback]
    B --> C[DB function writes account_profiles + student_profiles, clears metadata]
    C --> D{Email confirmation on?}
    D -- yes --> E[Neutral message; emailed PKCE link signs in]
    D -- no, development --> F[Signed in]
  end
  subgraph SignIn
    G[Email + password] --> H[signInWithPassword]
    H --> I[JWT + refresh token in secure storage]
    I --> J{Active student profile?}
    J -- yes --> K[App]
    J -- no --> L[Complete your student profile]
  end
  subgraph Recover
    M[Forgot password] --> N[Reset link, PKCE exchange] --> O[Set new password]
    P[Delete account] --> Q[Password again, delete_my_account]
  end
  E --> I
  F --> I
` }) },
  { id: "security_architecture", out: "02_engineering_presentation/security_architecture", w: 1600, h: 900, build: security },
];
