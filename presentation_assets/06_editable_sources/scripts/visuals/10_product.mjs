import { C, darkBg, card, pill, phone, phoneFilters, phoneHeight } from "../kit.mjs";
import { engFrame } from "../frames.mjs";

const RS = "03_mobile_experience/raw_screenshots/";
const wrap = (s, x, y, text, max, o = {}) => {
  const words = text.split(" "); let line = "", ly = y;
  for (const w of words) { if ((line + " " + w).trim().length > max) { s.text(x, ly, line, o); ly += (o.lh ?? (o.size ?? 13) * 1.45); line = w; } else line = (line + " " + w).trim(); }
  s.text(x, ly, line, o);
  return ly;
};
const frame = (s, kicker, title, subtitle, evidence) => engFrame(s, { kicker, title, subtitle, evidence });

// ------------------------------------------------------------ identity
function identity(s) {
  darkBg(s);
  phoneFilters(s);
  s.image("04_brand_assets/thanawia_logo_for_dark_backgrounds_transparent.png", 70, 70, 620, 220, { par: "xMinYMid meet" });
  s.text(80, 330, "Find. Compare. Book. Learn.", { size: 52, weight: 600 });
  s.rect(80, 358, 96, 5, { rx: 2.5, fill: C.nile });
  wrap(s, 80, 412, "Helps Egyptian secondary-school students and their parents find teachers and educational centers, compare branches, schedules and prices, register for the year, and book a place in a class.", 60, { size: 19, fill: C.navy200, lh: 30 });
  let x = 80;
  ["EdTech", "Egypt", "Cross-platform mobile", "Android and iOS from one Flutter codebase"].forEach((t) => { x += pill(s, x, 590, t, { size: 14, color: C.white, stroke: C.royal300 }) + 12; });
  s.text(80, 700, "DEPI · Digital Egypt Pioneers Initiative", { size: 15, weight: 500, fill: C.navy100 });
  s.text(80, 724, "Track: Cross-Platform Mobile App Developer", { size: 15, fill: C.navy300 });
  s.text(80, 836, "Sources: docs/documents/PRD.md §1, app_identity brand manual. DEPI logo not supplied; text only.", { size: 11.5, fill: C.navy400 });
  phone(s, 1080, 90, 300, RS + "05_home.png", { rotate: 0 });
  phone(s, 1310, 190, 260, RS + "08_teacher_profile.png");
}

// ------------------------------------------------------------- problem
function problem(s) {
  frame(s, "PRODUCT · THE PROBLEM", "Finding the right teacher is scattered work", "What students and parents face today, and what Thanawia replaces it with.",
    "Sources: docs/documents/PRD.md §2 (problems solved). The four problems are the product brief's; no market figures are claimed.");
  const items = [
    ["m_forum_outlined", "Fragmented information", "Teachers and centers are spread across Facebook pages, WhatsApp groups and word of mouth.", "One catalog of teachers, centers and branches."],
    ["m_search_outlined", "Hard teacher discovery", "No single place to see who teaches what, where and when, branch by branch.", "Search and filter by subject, grade, area and mode."],
    ["m_edit_calendar_outlined", "Manual registration and booking", "Seats are reserved by phone and chat, so availability is unclear.", "Annual registration and booking requests that a center confirms."],
    ["m_calendar_month_outlined", "Disorganized schedules", "Lessons are tracked in chats and notes; prices need many calls.", "A personal Schedule of confirmed lectures, with prices up front."],
  ];
  items.forEach((it, i) => {
    const x = 56 + i * 372, y = 160;
    card(s, x, y, 352, 320, { fill: C.panel, stroke: C.line, rx: 16 });
    s.iconC(it[0], x + 44, y + 52, 34, C.amber);
    s.text(x + 24, y + 112, it[1], { size: 18, weight: 600 });
    wrap(s, x + 24, y + 144, it[2], 34, { size: 13.5, fill: C.navy200, lh: 21 });
    s.line(x + 24, y + 232, x + 328, y + 232, { stroke: C.line, sw: 1 });
    s.text(x + 24, y + 258, "THANAWIA", { size: 11, weight: 600, fill: C.nile300, ls: 1.4 });
    wrap(s, x + 24, y + 282, it[3], 36, { size: 13.5, fill: C.white, lh: 20 });
  });
  card(s, 56, 520, 1488, 150, { fill: C.navy950, stroke: C.line, rx: 16 });
  s.text(80, 556, "WHAT THANAWIA IS NOT", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  wrap(s, 80, 584, "Not a learning-management system, not a video-course platform and not a payments platform. Payment is arranged directly with the center; cash receipts are recorded by centers. Real registration and booking open per center only after a written agreement exists.", 160, { size: 14, fill: C.navy200, lh: 22 });
}

// ------------------------------------------------------------ ecosystem
function ecosystem(s) {
  frame(s, "PRODUCT · ECOSYSTEM", "One platform between families, teachers and centers", "Solid edges exist in the codebase today. Dashed edges are intended and not yet delivered.",
    "Sources: CLAUDE.md (four interfaces on one backend), PRD §4, docs/decisions/ADR-002-management-apps.md, hosted development schema (read-only). No production release exists.");
  const cx = 800, cy = 450;
  // center hub
  card(s, cx - 230, cy - 120, 460, 240, { fill: C.panel, stroke: C.royal, sw: 2, rx: 20 });
  s.symbol(cx - 150, cy - 96, 60, "dark");
  s.wordmark(cx - 60, cy - 84, 38, "white");
  s.text(cx, cy - 6, "Supabase backend · server-enforced rules", { size: 13, fill: C.navy200, anchor: "middle" });
  ["Student app", "Center Dashboard", "Teacher Dashboard", "Admin Dashboard"].forEach((t, i) => {
    const w = 104, x = cx - 218 + i * 112;
    s.rect(x, cy + 24, w, 56, { rx: 10, fill: C.panel2, stroke: C.line });
    wrap(s, x + w / 2 - 0, cy + 48, t, 11, { size: 11.5, anchor: "middle", lh: 15 });
  });
  s.text(cx, cy + 104, "Role-based access · Row Level Security", { size: 11.5, fill: C.navy400, anchor: "middle" });
  // left: students and parents
  const side = (x, y, w, h, icon, title, lines, solid, accent) => {
    card(s, x, y, w, h, { fill: C.panel, stroke: accent, rx: 16, dash: solid ? undefined : "6 4" });
    s.iconC(icon, x + 40, y + 44, 30, accent);
    s.text(x + 72, y + 50, title, { size: 17, weight: 600 });
    lines.forEach((l, i) => s.text(x + 24, y + 96 + i * 22, l, { size: 13, fill: C.navy200 }));
  };
  side(56, 190, 420, 190, "m_school_outlined", "Students", ["Own the account, registrations and bookings", "Find, compare, register, book, follow a Schedule", "Flutter app for Android and iOS (iOS not built here)"], true, C.peri);
  side(56, 410, 420, 150, "m_groups_outlined", "Parents", ["Use discovery; no parent account type yet", "Parent-managed accounts are deferred"], false, C.navy400);
  side(1124, 190, 420, 190, "m_menu_book_outlined", "Teachers", ["Teacher Dashboard: classes, schedule, rosters,", "attendance, invitations, profile and links", "Independent private-group and online classes"], true, C.nile300);
  side(1124, 410, 420, 190, "m_apartment_outlined", "Educational centers", ["Center Dashboard: requests, classes, seats,", "check-in by QR, cash receipts, staff", "Real centers onboarded by the owner"], true, C.amber);
  // links
  [[476, 285, 570, 400], [476, 485, 570, 480], [1124, 285, 1030, 400], [1124, 505, 1030, 480]].forEach((l, i) => {
    s.poly([[l[0], l[1]], [l[2] - 20, l[1]], [l[2] - 20, l[3]], [l[2], l[3]]], { stroke: i === 1 ? C.navy400 : C.peri, dash: i === 1 ? "5 4" : undefined, arrow: true, arrowStart: true });
  });
  // bottom: intended
  card(s, 56, 640, 1488, 170, { fill: C.navy950, stroke: C.amber, rx: 16, dash: "6 4" });
  s.text(80, 674, "INTENDED, NOT YET DELIVERED", { size: 12, weight: 600, fill: C.amber, ls: 1.4 });
  ["Public Google Play and App Store release (no store listing exists)", "A production Supabase project (only a development project exists)", "Written agreements and first real centers onboarding at scale",
   "Online payments, parent-managed accounts, ratings and reviews (out of scope)"].forEach((l, i) => s.text(80 + (i % 2) * 740, 706 + Math.floor(i / 2) * 30, "◇  " + l, { size: 14, fill: C.navy100 }));
}

// ------------------------------------------------------------- features
function features(s) {
  frame(s, "PRODUCT · FEATURES", "What the student app does today", "Verified in the source tree and seen running on Android. Names match the app.",
    "Evidence: lib/features/* (account, auth, booking, center_profile, explore, home, notifications, onboarding, registration, schedule, teacher_profile, ticket), screenshots in 03_mobile_experience.");
  const f = [
    ["m_vpn_key_outlined", "Accounts and study profile", ["Sign up, sign in, password reset", "Grade, system, track and area", "Delete account"], "02_sign_in.png"],
    ["m_search_outlined", "Teacher discovery", ["Search; subject, grade, area, mode, price filters", "Teacher profile with classes and prices", "Online and in-person classes"], "06_explore.png"],
    ["m_apartment_outlined", "Educational centers", ["Centers and branches", "Classes you can book", "Branch chooser, address and prices"], "11_center_details.png"],
    ["m_how_to_reg_outlined", "Registration and booking", ["Annual registration at a center", "Booking packages (session, month, term, year)", "Held seat; staff confirm"], "15_booking_review.png"],
    ["m_event_available_outlined", "Schedule and tickets", ["Week view of confirmed lectures", "QR ticket for check-in", "In-app notifications"], "17_schedule.png"],
    ["m_manage_accounts_outlined", "Account management", ["Study preferences", "Notifications and registrations", "Sign out, delete account"], "19_profile.png"],
  ];
  f.forEach((it, i) => {
    const col = i % 3, row = Math.floor(i / 3);
    const x = 56 + col * 500, y = 150 + row * 340, w = 476, h = 320;
    card(s, x, y, w, h, { fill: C.panel, stroke: C.line, rx: 16 });
    s.iconC(it[0], x + 38, y + 44, 28, C.nile300);
    s.text(x + 68, y + 50, it[1], { size: 18, weight: 600 });
    it[2].forEach((l, j) => { s.circle(x + 28, y + 100 + j * 30 - 4, 3, { fill: C.peri }); s.text(x + 42, y + 100 + j * 30, l, { size: 13.5, fill: C.navy200 }); });
    s.add(`<clipPath id="fc${i}"><rect x="${x + 24}" y="${y + 206}" width="${w - 48}" height="92" rx="10"/></clipPath>`);
    s.add(`<image href="{{ROOT}}/${RS}${it[3]}" x="${x + 24}" y="${y + 190}" width="${w - 48}" height="${(w - 48) * 2.2444}" preserveAspectRatio="xMidYMin slice" clip-path="url(#fc${i})"/>`);
  });
}

// -------------------------------------------------------------- journey
function journey(s) {
  frame(s, "PRODUCT · STUDENT JOURNEY", "From account to a confirmed lecture", "A center decides on registrations and bookings: nothing is confirmed automatically.",
    "Evidence: lib/features, request_booking and decide_booking_checked (hosted, read-only). Screens: 03_mobile_experience (demo-data build).");
  const steps = [
    ["Create account", "Names, birth date, WhatsApp, study details", "03_create_account.png"],
    ["Discover teachers", "Search and filter in Explore", "06_explore.png"],
    ["Select center and class", "Teacher or center page, choose a group", "13c_package_selected.png"],
    ["Register", "Once a year per center. Pending until staff decide", "14b_registration_form.png"],
    ["Book a package", "Held seat for up to 48 h; request only", "15_booking_review.png"],
    ["Confirmation", "Center staff confirm or reject with a reason", "16_booking_status.png"],
    ["My schedule", "Confirmed lectures and QR ticket", "17_schedule.png"],
  ];
  const w = 196, gap = 19, y = 170;
  steps.forEach((st, i) => {
    const x = 56 + i * (w + gap);
    const accent = i === 5 ? C.amber : i === 6 ? C.nile300 : C.peri;
    card(s, x, y, w, 520, { fill: C.panel, stroke: i === 5 ? C.amber : C.line, rx: 16 });
    s.circle(x + 28, y + 30, 14, { fill: accent });
    s.text(x + 28, y + 35, String(i + 1), { size: 14, weight: 600, fill: C.navy950, anchor: "middle" });
    wrap(s, x + 50, y + 28, st[0], 14, { size: 15, weight: 600, lh: 18 });
    wrap(s, x + 16, y + 78, st[1], 22, { size: 12, fill: C.navy300, lh: 16 });
    s.add(`<clipPath id="jc${i}"><rect x="${x + 16}" y="${y + 150}" width="${w - 32}" height="352" rx="12"/></clipPath>`);
    s.add(`<image href="{{ROOT}}/${RS}${st[2]}" x="${x + 16}" y="${y + 150}" width="${w - 32}" height="${(w - 32) * 2.2444}" preserveAspectRatio="xMidYMin slice" clip-path="url(#jc${i})"/>`);
    s.rect(x + 16, y + 150, w - 32, 352, { rx: 12, stroke: C.line, sw: 1 });
    if (i < steps.length - 1) s.line(x + w + 1, y + 30, x + w + gap - 1, y + 30, { stroke: C.peri, sw: 1.6, arrow: true });
  });
  card(s, 56, 716, 1488, 100, { fill: C.navy950, stroke: C.amber, rx: 14, dash: "6 4" });
  s.text(78, 748, "APPROVAL STEPS", { size: 12, weight: 600, fill: C.amber, ls: 1.4 });
  wrap(s, 78, 774, "Steps 4 and 6 involve a person at the center. A registration or booking stays Pending until staff decide, and a booking can only be confirmed with a confirmed registration and a free seat. Screens come from the demo-data build, where staff decisions are simulated.", 190, { size: 13, fill: C.navy200, lh: 20 });
}

// -------------------------------------------------------------- roadmap
function roadmap(s) {
  frame(s, "PRODUCT · ROADMAP", "Six phases, with honest status", "Status comes from repository evidence. No dates or percentages are claimed.",
    "Evidence: docs/documents/PRD.md, CLAUDE.md, docs/milestones, docs/refinement, git history (214 commits), hosted migration list 1 to 54. Production launch is planned only.");
  const ph = [
    ["01", "Discovery and planning", "Done", C.nile300, ["PRD and development plan", "Phase and decision records", "Source priority and scope rules"]],
    ["02", "System and UI/UX design", "Done", C.nile300, ["Design system and screen specs", "Brand Identity V1.0", "Architecture decision ADR-001"]],
    ["03", "Mobile development", "Done for the student app", C.nile300, ["Feature-first Flutter app", "Registration, booking, Schedule, ticket", "Three Flutter Web dashboards"]],
    ["04", "Backend integration", "Done on a development project", C.nile300, ["Supabase Auth and 54 applied migrations", "RLS and server functions", "Migration 55 not yet applied"]],
    ["05", "Testing and refinement", "In progress", C.amber, ["Unit, widget, SQL and security tests", "Owner manual acceptance pending", "Hosted checks still being closed"]],
    ["06", "Production launch", "Planned", C.navy400, ["No production project yet", "No Play Store or App Store listing", "Needs legal and owner decisions"]],
  ];
  s.line(120, 250, 1480, 250, { stroke: C.line, sw: 3 });
  ph.forEach((p, i) => {
    const x = 56 + i * 250, w = 232;
    s.circle(x + 30, 250, 14, { fill: p[3] === C.navy400 ? C.navy950 : p[3], stroke: p[3], sw: 3, dash: p[2] === "Planned" ? "3 3" : undefined });
    s.text(x + 30, 218, "PHASE " + p[0], { size: 12, weight: 600, fill: p[3], ls: 1.4 });
    card(s, x, 290, w, 360, { fill: C.panel, stroke: p[3], rx: 14, dash: p[2] === "Planned" ? "6 4" : undefined });
    wrap(s, x + 18, 326, p[1], 18, { size: 17, weight: 600, lh: 22 });
    pill(s, x + 18, 382, p[2].length > 20 ? p[2].slice(0, 20) : p[2], { size: 11.5, color: p[3], stroke: p[3] });
    if (p[2].length > 20) s.text(x + 18, 424, p[2].slice(20).trim(), { size: 11.5, fill: p[3] });
    p[3];
    p[4].forEach((l, j) => { s.circle(x + 22, 462 + j * 56 - 4, 3, { fill: p[3] }); wrap(s, x + 34, 462 + j * 56, l, 22, { size: 12.5, fill: C.navy200, lh: 16 }); });
  });
  card(s, 56, 690, 1488, 120, { fill: C.navy950, stroke: C.line, rx: 14 });
  s.text(78, 722, "READING THE STATUS", { size: 12, weight: 600, fill: C.nile300, ls: 1.4 });
  wrap(s, 78, 748, "Done means built and reviewed in the repository, not released. The production launch needs a separate production project, the written agreements with centers, privacy and retention decisions and a store listing. None of these exists yet.", 190, { size: 13, fill: C.navy200, lh: 20 });
}

// ------------------------------------------------------------ business value
function value(s) {
  frame(s, "PRODUCT · INTENDED VALUE", "Who benefits, and how", "Intended business benefits. These are goals, not measured results.",
    "Sources: docs/documents/PRD.md §1 to §2. No usage, revenue or satisfaction figures exist or are claimed.");
  const panels = [
    ["Students and parents", "m_school_outlined", C.peri, ["Simpler teacher discovery", "Transparent class information: place, time, price", "Convenient digital booking requests", "A personal schedule that keeps study organized"]],
    ["Teachers and educational centers", "m_apartment_outlined", C.nile300, ["More digital visibility", "Simpler registration intake", "Organized booking requests and seat counts", "Improved accessibility for new students"]],
  ];
  panels.forEach((p, i) => {
    const x = 56 + i * 756, w = 732;
    card(s, x, 160, w, 520, { fill: C.panel, stroke: p[2], rx: 20 });
    s.iconC(p[1], x + 56, 220, 40, p[2]);
    s.text(x + 100, 230, p[0], { size: 24, weight: 600 });
    p[3].forEach((l, j) => {
      const y = 300 + j * 88;
      s.circle(x + 50, y - 6, 6, { fill: p[2] });
      s.text(x + 72, y, l, { size: 19, weight: 500 });
      s.line(x + 40, y + 34, x + w - 40, y + 34, { stroke: C.line, sw: 1 });
    });
  });
  s.text(800, 730, "Intended benefits. Measured outcomes will need real centers, real usage and a production release.", { size: 15, fill: C.navy300, anchor: "middle" });
}

// ------------------------------------------------------------------ hero
function hero(s) {
  darkBg(s);
  phoneFilters(s);
  s.symbol(64, 54, 40, "dark");
  s.wordmark(64 + s.symbolWidth(40) + 18, 60, 30, "white");
  s.text(64, 150, "Find. Compare.", { size: 52, weight: 600 });
  s.text(64, 212, "Book. Learn.", { size: 52, weight: 600, fill: C.nile300 });
  wrap(s, 64, 262, "A local education-discovery app for Egyptian secondary-school students and parents: teachers, centers, branches, schedules and prices in one place, with registration and booking confirmed by the center.", 52, { size: 16, fill: C.navy200, lh: 25 });
  const caps = [["Discover", "teachers and centers"], ["Register", "once a year per center"], ["Book", "packages, confirmed by staff"], ["Follow", "schedule and QR ticket"]];
  caps.forEach((c, i) => {
    const x = 64 + (i % 2) * 300, y = 420 + Math.floor(i / 2) * 96;
    card(s, x, y, 284, 80, { fill: C.panel, stroke: C.line, rx: 14 });
    s.text(x + 18, y + 34, c[0], { size: 18, weight: 600, fill: C.nile300 });
    s.text(x + 18, y + 58, c[1], { size: 12.5, fill: C.navy200 });
  });
  s.text(64, 660, "Journey: Create account → Discover → Select class → Register → Book → Staff confirm → My schedule", { size: 12.5, fill: C.navy300 });
  [["EdTech", 64], ["Egypt", 150], ["Cross-platform mobile", 226]].forEach(([t, x]) => pill(s, x, 700, t, { size: 12.5, color: C.white, stroke: C.royal300 }));
  s.text(64, 770, "DEPI · Digital Egypt Pioneers Initiative · Cross-Platform Mobile App Developer", { size: 13, fill: C.navy300 });
  s.text(64, 850, "Real app screens (demo data, labelled in the app). Real registration and booking are not open to the public.", { size: 11.5, fill: C.navy400 });
  phone(s, 676, 200, 270, RS + "05_home.png");
  phone(s, 976, 120, 330, RS + "08_teacher_profile.png");
  phone(s, 1330, 210, 250, RS + "17_schedule.png");
}

export default [
  { id: "product_identity", out: "01_product_presentation/product_identity", w: 1600, h: 900, build: identity },
  { id: "business_problem", out: "01_product_presentation/business_problem", w: 1600, h: 900, build: problem },
  { id: "product_ecosystem", out: "01_product_presentation/product_ecosystem", w: 1600, h: 900, build: ecosystem },
  { id: "features_overview", out: "01_product_presentation/features_overview", w: 1600, h: 900, build: features },
  { id: "student_journey", out: "01_product_presentation/student_journey", w: 1600, h: 900, build: journey },
  { id: "development_roadmap", out: "01_product_presentation/development_roadmap", w: 1600, h: 900, build: roadmap },
  { id: "business_value", out: "01_product_presentation/business_value", w: 1600, h: 900, build: value },
  { id: "product_presentation_hero", out: "01_product_presentation/product_presentation_hero", w: 1600, h: 900, pngWidth: 2560, build: hero },
];
