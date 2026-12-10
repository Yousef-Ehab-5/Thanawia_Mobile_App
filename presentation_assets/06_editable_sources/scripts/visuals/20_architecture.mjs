import { C, card, pill } from "../kit.mjs";
import { engFrame, layerRow } from "../frames.mjs";

export function drawArchitecture(s, { x0 = 0, y0 = 0, scale = 1, header = true } = {}) {
  if (header)
    engFrame(s, {
      kicker: "ENGINEERING · SYSTEM ARCHITECTURE",
      title: "One Flutter codebase, one Supabase backend",
      subtitle: "Feature-first MVVM on the client; rules, security and data live in PostgreSQL.",
      evidence:
        "Evidence: lib/ (ADR-001 architecture), lib/bootstrap.dart, pubspec.yaml, supabase/migrations 1–54, hosted development project inspected read-only on 9 Dec 2026.",
    });

  // ------------------------------------------------ left: the student app
  const ax = 56, ay = 140, aw = 520;
  card(s, ax, ay, aw, 470, { fill: C.navy950, stroke: C.royal, sw: 1.5, rx: 16 });
  s.iconC("m_phone_android_outlined", ax + 34, ay + 34, 26, C.peri);
  s.text(ax + 60, ay + 32, "Student mobile application", { size: 17, weight: 600 });
  s.text(ax + 60, ay + 52, "Flutter · Dart · Android and iOS targets · one codebase", { size: 12, fill: C.navy300 });
  const rows = [
    ["m_table_chart_outlined", "Views", "Screens under features/*/presentation: render state, no business logic", C.peri],
    ["m_hub_outlined", "ViewModels · Riverpod 3", "One Notifier per screen, immutable state, intent methods", C.peri],
    ["m_rule_outlined", "Display and core rules", "Formatters, Result<T>, money in piasters, Africa/Cairo time", C.nile300],
    ["m_account_tree_outlined", "Repositories", "Interfaces with Supabase and Demo implementations", C.nile300],
    ["m_cloud_done_outlined", "Supabase client", "supabase_flutter 2.18.3 · session in secure storage · publishable key only", C.royal300],
  ];
  rows.forEach((r, i) => {
    const y = ay + 76 + i * 76;
    layerRow(s, ax + 16, y, aw - 32, 62, { icon: r[0], title: r[1], detail: r[2], accent: r[3] });
    if (i < rows.length - 1) s.line(ax + aw / 2, y + 62, ax + aw / 2, y + 76, { stroke: C.navy500, sw: 1.4, arrow: true });
  });

  // dashboards
  const dy = ay + 486;
  card(s, ax, dy, aw, 190, { fill: C.panel, stroke: C.line, rx: 16 });
  s.iconC("m_desktop_windows_outlined", ax + 34, dy + 32, 24, C.nile300);
  s.text(ax + 60, dy + 30, "Management dashboards", { size: 16, weight: 600 });
  s.text(ax + 60, dy + 50, "Three separate Flutter Web apps, same Supabase backend", { size: 12, fill: C.navy300 });
  const dash = [["Center", "bookings, classes, check-in"], ["Teacher", "classes, schedule, attendance"], ["Admin", "approvals, audit, settings"]];
  dash.forEach((d, i) => {
    const w = 156, x = ax + 16 + i * (w + 12);
    card(s, x, dy + 70, w, 78, { fill: C.panel2, stroke: C.line, rx: 10 });
    s.text(x + 12, dy + 94, d[0], { size: 14, weight: 600 });
    s.text(x + 12, dy + 114, d[1].split(", ").slice(0, 2).join(", "), { size: 11, fill: C.navy300 });
    s.text(x + 12, dy + 131, d[1].split(", ").slice(2).join(", "), { size: 11, fill: C.navy300 });
  });
  s.text(ax + 16, dy + 172, "Reuse the root package by path and packages/thanawia_dashboard_kit", { size: 11.5, fill: C.navy400 });

  // ------------------------------------------------ middle: protocols
  const gx1 = ax + aw, gx2 = 700;
  const links = [
    [250, "REST + RPC", "HTTPS · JWT bearer", false],
    [330, "Auth", "email + password", false],
    [410, "Realtime", "WebSocket signals", true],
    [490, "Photos", "public bucket URLs", true],
  ];
  links.forEach(([y, a, b, back]) => {
    s.line(back ? gx2 - 6 : gx1 + 6, y, back ? gx1 + 6 : gx2 - 6, y, { stroke: C.peri, sw: 1.8, arrow: true });
    s.text((gx1 + gx2) / 2, y - 12, a, { size: 13, weight: 600, anchor: "middle" });
    s.text((gx1 + gx2) / 2, y + 20, b, { size: 11, fill: C.navy300, anchor: "middle" });
  });

  // ------------------------------------------------ right: Supabase
  const bx = 700, by = 140, bw = 844;
  card(s, bx, by, bw, 676, { fill: C.navy950, stroke: C.nile, sw: 1.5, rx: 16 });
  s.iconC("m_cloud_outlined", bx + 34, by + 34, 26, C.nile300);
  s.text(bx + 60, by + 32, "Supabase Cloud", { size: 17, weight: 600 });
  s.text(bx + 60, by + 52, "Hosted development project · no production project exists yet", { size: 12, fill: C.navy300 });

  const svc = [
    ["m_vpn_key_outlined", "Authentication", "JWT sessions", "2-step for admins"],
    ["m_dns_outlined", "REST API", "PostgREST tables", "+ SQL functions"],
    ["m_bolt_outlined", "Realtime", "change signals,", "not the records"],
    ["m_folder_outlined", "Storage", "teacher and center", "photo buckets"],
  ];
  const tw = 190;
  svc.forEach((t, i) => {
    const x = bx + 16 + i * (tw + 12);
    card(s, x, by + 76, tw, 96, { fill: C.panel, rx: 12 });
    s.iconC(t[0], x + 28, by + 104, 22, C.nile300);
    s.text(x + 50, by + 109, t[1], { size: 14, weight: 600 });
    s.text(x + 16, by + 138, t[2], { size: 11.5, fill: C.navy300 });
    s.text(x + 16, by + 155, t[3], { size: 11.5, fill: C.navy300 });
  });
  s.line(bx + bw / 2, by + 172, bx + bw / 2, by + 196, { stroke: C.navy500, sw: 1.4, arrow: true });

  const py = by + 198;
  card(s, bx + 16, py, bw - 32, 456, { fill: C.panel, stroke: C.royal, rx: 14 });
  s.iconC("m_storage_outlined", bx + 46, py + 30, 24, C.peri);
  s.text(bx + 72, py + 28, "PostgreSQL", { size: 16, weight: 600 });
  s.text(bx + 72, py + 47, "59 tables in the public schema · extensions: pgcrypto, pg_cron, supabase_vault", { size: 12, fill: C.navy300 });

  // three columns inside the database panel
  const cw = (bw - 32 - 16 * 4) / 3;
  const cols = [
    {
      title: "Rules in SQL functions",
      icon: "m_rule_outlined",
      accent: C.nile300,
      lines: ["312 SECURITY DEFINER functions", "Registration and booking engine", "Seat availability and holds", "Tickets, check-in, attendance", "Class changes and moderation", "Admin operations and audit"],
    },
    {
      title: "Data model",
      icon: "m_table_chart_outlined",
      accent: C.peri,
      lines: ["Users, profiles, role grants", "Academic reference and areas", "Teachers · centers · branches", "Classes and offerings", "Registrations", "Periods, sessions, bookings", "Attendance, payments, history"],
    },
    {
      title: "Protection",
      icon: "m_shield_outlined",
      accent: C.royal300,
      lines: ["RLS enabled on all 59 tables", "69 policies", "Booking tables: SELECT-only grants", "Writes go through server functions", "pg_cron: 2 maintenance jobs", "Append-only history and audit"],
    },
  ];
  cols.forEach((c, i) => {
    const x = bx + 32 + i * (cw + 16), y = py + 70;
    card(s, x, y, cw, 358, { fill: C.panel2, stroke: C.line, rx: 12 });
    s.iconC(c.icon, x + 26, y + 30, 22, c.accent);
    s.text(x + 48, y + 36, c.title, { size: 14.5, weight: 600 });
    c.lines.forEach((l, j) => {
      s.circle(x + 20, y + 76 + j * 40 - 4, 3, { fill: c.accent });
      s.text(x + 34, y + 76 + j * 40, l, { size: 12.5, fill: j === 0 ? C.white : C.navy200 });
    });
  });
}

export default [
  { id: "technical_architecture", out: "02_engineering_presentation/technical_architecture", w: 1600, h: 900, build: (s) => drawArchitecture(s) },
];
