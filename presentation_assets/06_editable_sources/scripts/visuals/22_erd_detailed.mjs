import { C, card } from "../kit.mjs";
import { engFrame } from "../frames.mjs";
import { DOMAINS, TABLES, FKS, FACTS } from "../../data/schema_data.mjs";

const CW = 232, GAP = 12, PAD = 20, PW = CW * 3 + GAP * 2 + PAD * 2, PGAP = 24, MARGIN = 56;
const domOf = (t) => (t === "auth.users" ? null : TABLES[t]?.[0]);
const colorOf = (t) => DOMAINS.find((d) => d.id === domOf(t))?.color ?? C.navy400;

function wrapPk(pk) {
  const parts = pk.split(" + "), lines = [];
  let cur = "";
  for (const p of parts) {
    const next = cur ? cur + " + " + p : p;
    if (next.length > 30 && cur) { lines.push(cur + " +"); cur = p; } else cur = next;
  }
  lines.push(cur);
  return lines;
}
function cardHeight(name) {
  const [, pk] = TABLES[name];
  return 28 + wrapPk(pk).length * 15 + (FKS[name]?.length ?? 0) * 15 + 20;
}

function layout() {
  const colH = [0, 0, 0], panels = [];
  const top = 150;
  for (const d of DOMAINS) {
    const names = Object.keys(TABLES).filter((t) => TABLES[t][0] === d.id);
    // shelf packing: 3 cards per row
    const cards = [];
    let y = 52, rowMax = 0, i = 0;
    for (const n of names) {
      const col = i % 3;
      if (col === 0 && i > 0) { y += rowMax + GAP; rowMax = 0; }
      const h = cardHeight(n);
      cards.push({ name: n, x: PAD + col * (CW + GAP), y, w: CW, h });
      rowMax = Math.max(rowMax, h);
      i++;
    }
    const ph = y + rowMax + PAD;
    const c = colH.indexOf(Math.min(...colH));
    panels.push({ d, c, y: top + colH[c], h: ph, cards });
    colH[c] += ph + PGAP;
  }
  return { panels, height: top + Math.max(...colH) + 70 };
}
const L = layout();

function build(s) {
  engFrame(s, {
    kicker: "ENGINEERING · DATA MODEL (DETAILED)",
    title: "All 59 public tables, grouped by domain",
    subtitle: `${FACTS.foreignKeys} foreign keys · ${FACTS.policies} Row Level Security policies · RLS enabled on every table. Each foreign key names its target table; dots show the target's domain.`,
    evidence: "Evidence: hosted development schema (pg_constraint, pg_policies, information_schema; read-only; 9 Dec 2026), identical in structure to supabase/migrations 1–54. auth.users is Supabase Auth.",
  });
  for (const p of L.panels) {
    const x = MARGIN + p.c * (PW + PGAP);
    card(s, x, p.y, PW, p.h, { fill: C.navy950, stroke: p.d.color, sw: 1.2, rx: 16, op: 1 });
    s.circle(x + PAD + 6, p.y + 28, 6, { fill: p.d.color });
    s.text(x + PAD + 20, p.y + 33, p.d.name, { size: 16, weight: 600 });
    s.text(x + PW - PAD, p.y + 33, `${p.cards.length} tables`, { size: 12, fill: C.navy400, anchor: "end" });
    for (const c of p.cards) {
      const cx = x + c.x, cy = p.y + c.y;
      const [, pk, cols, pol] = TABLES[c.name];
      s.rect(cx, cy, c.w, c.h, { rx: 9, fill: C.panel, stroke: C.line });
      s.add(`<path d="M${cx} ${cy + 9}a9 9 0 0 1 9-9h${c.w - 18}a9 9 0 0 1 9 9V${cy + 24}H${cx}Z" fill="${p.d.color}" opacity="0.92"/>`);
      s.text(cx + 9, cy + 17, c.name, { size: 12, weight: 600, fill: C.navy950 });
      let y = cy + 40;
      for (const ln of wrapPk(pk)) { s.text(cx + 9, y, ln === wrapPk(pk)[0] ? "PK " + ln : "     " + ln, { size: 10.5, fill: C.amber, weight: 500 }); y += 15; }
      for (const f of FKS[c.name] ?? []) {
        const [col, ref] = f.split(">");
        s.circle(cx + 13, y - 3.5, 3.2, { fill: colorOf(ref) });
        s.text(cx + 22, y, `${col} → ${ref}`, { size: 10.5, fill: ref === "auth.users" ? C.navy300 : C.white });
        y += 15;
      }
      s.text(cx + 9, cy + c.h - 7, `${cols} columns · ${pol} ${pol === 1 ? "policy" : "policies"}`, { size: 9.5, fill: C.navy400 });
    }
  }
}

function mermaidAll() {
  const out = ["%% Thanawia detailed ERD: all 59 public tables (keys only). Source: hosted development schema, 9 Dec 2026.", "erDiagram", "  auth_users {", "    uuid id PK", "  }"];
  for (const [name, [, pk]] of Object.entries(TABLES)) {
    out.push(`  ${name} {`);
    const pks = pk.split(" + ");
    const fkCols = new Map((FKS[name] ?? []).map((f) => [f.split(">")[0], f.split(">")[1]]));
    for (const c of pks) out.push(`    text ${c} PK${fkCols.has(c) ? ", FK" : ""}`);
    for (const c of fkCols.keys()) if (!pks.includes(c)) out.push(`    text ${c} FK`);
    out.push("  }");
  }
  for (const [name, list] of Object.entries(FKS))
    for (const f of list) {
      const [col, ref] = f.split(">");
      const pkCols = TABLES[name][1].split(" + ");
      const one = pkCols.length === 1 && pkCols[0] === col; // FK is the whole key: one-to-one
      out.push(`  ${ref.replace(".", "_")} ||--${one ? "o|" : "o{"} ${name} : "${col}"`);
    }
  return out.join("\n") + "\n";
}

export default [
  {
    id: "database_erd_detailed", out: "02_engineering_presentation/database_erd_detailed",
    w: PW * 3 + PGAP * 2 + MARGIN * 2, h: L.height, pngWidth: 4800, build,
    files: () => ({ "02_engineering_presentation/database_erd_detailed.mmd": mermaidAll() }),
  },
];
