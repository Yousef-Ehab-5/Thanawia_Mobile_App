// ERD drawing helpers: table cards, FK links with crow's-foot marks, Mermaid export.
import { C } from "./kit.mjs";

const ROW = 19, HEAD = 30, PADB = 8;

export const DOMAIN_COLOR = {
  people: C.peri, academic: C.royal300, supply: C.nile300, classes: "#9FB0FF",
  registration: C.nile300, booking: C.peri, trust: C.amber, ext: C.navy400,
};

/** rows: [{ n:"id", t:"uuid", k:"pk"|"fk"|"pkfk"|"" , note }] */
export function table(s, x, y, w, def) {
  const h = HEAD + def.rows.length * ROW + PADB;
  const accent = def.color ?? C.peri;
  s.rect(x, y, w, h, { rx: 9, fill: def.ext ? C.navy950 : C.panel, stroke: def.ext ? C.navy500 : C.line, sw: 1, dash: def.ext ? "4 3" : undefined });
  s.add(`<path d="M${x} ${y + 9}a9 9 0 0 1 9-9h${w - 18}a9 9 0 0 1 9 9V${y + HEAD}H${x}Z" fill="${accent}" opacity="${def.ext ? 0.35 : 0.95}"/>`);
  s.text(x + 10, y + 20, def.name, { size: 12.5, weight: 600, fill: def.ext ? C.white : C.navy950 });
  if (def.tag) s.text(x + w - 10, y + 20, def.tag, { size: 10, weight: 500, fill: def.ext ? C.navy200 : C.navy900, anchor: "end", op: 0.85 });
  def.rows.forEach((r, i) => {
    const ry = y + HEAD + i * ROW + 14;
    const flag = r.k === "pkfk" ? "PK·FK" : r.k === "pk" ? "PK" : r.k === "fk" ? "FK" : "";
    if (flag) s.text(x + 8, ry, flag, { size: 9, weight: 600, fill: r.k === "fk" ? C.nile300 : C.amber });
    s.text(x + 38, ry, r.n, { size: 11.5, weight: r.k && r.k.includes("pk") ? 600 : 400, fill: r.k ? C.white : C.navy200 });
    if (r.t) s.text(x + w - 8, ry, r.t, { size: 10, fill: C.navy400, anchor: "end" });
  });
  const g = { x, y, w, h, def, rowY: (name) => { const i = def.rows.findIndex((r) => r.n === name); return y + HEAD + (i < 0 ? 0 : i) * ROW + ROW / 2 + 2; } };
  return g;
}

function mark(s, x, y, dx, dy, kind, color) {
  // (dx,dy) unit vector pointing away from the table into the line
  const px = -dy, py = dx; // perpendicular
  if (kind === "n") {
    // crow's foot: three prongs meeting 12px out
    const bx = x + dx * 12, by = y + dy * 12;
    s.line(bx, by, x + px * 6, y + py * 6, { stroke: color, sw: 1.5 });
    s.line(bx, by, x, y, { stroke: color, sw: 1.5 });
    s.line(bx, by, x - px * 6, y - py * 6, { stroke: color, sw: 1.5 });
  } else if (kind === "1") {
    for (const d of [7, 12]) s.line(x + dx * d + px * 5, y + dy * d + py * 5, x + dx * d - px * 5, y + dy * d - py * 5, { stroke: color, sw: 1.5 });
  } else if (kind === "01") {
    s.line(x + dx * 7 + px * 5, y + dy * 7 + py * 5, x + dx * 7 - px * 5, y + dy * 7 - py * 5, { stroke: color, sw: 1.5 });
    s.circle(x + dx * 15, y + dy * 15, 3.6, { fill: C.navy950, stroke: color, sw: 1.5 });
  }
}

const SIDE = { l: [-1, 0], r: [1, 0], t: [0, -1], b: [0, 1] };
function anchor(g, side, row, frac = 0.5) {
  if (side === "l") return [g.x, row ? g.rowY(row) : g.y + g.h * frac];
  if (side === "r") return [g.x + g.w, row ? g.rowY(row) : g.y + g.h * frac];
  if (side === "t") return [g.x + g.w * frac, g.y];
  return [g.x + g.w * frac, g.y + g.h];
}

/**
 * Link two tables. `many` is the table holding the FK (crow's foot end).
 * a = { g, side, row, frac }, b likewise. kindA/kindB = "n" | "1" | "01".
 * mid: x (for l/r links) or y (for t/b links) of the run between the stubs.
 * pts: optional extra waypoints (absolute), inserted between the two stubs.
 */
export function link(s, a, b, kindA, kindB, o = {}) {
  const color = o.color ?? C.peri;
  const pa = anchor(a.g, a.side, a.row, a.frac), pb = anchor(b.g, b.side, b.row, b.frac);
  const da = SIDE[a.side], db = SIDE[b.side];
  const st = o.stub ?? 18;
  const sa = [pa[0] + da[0] * st, pa[1] + da[1] * st], sb = [pb[0] + db[0] * st, pb[1] + db[1] * st];
  let mids = [];
  if (o.pts) mids = o.pts;
  else if (da[0] !== 0 && db[0] !== 0) {
    const mx = o.mid ?? (sa[0] + sb[0]) / 2;
    mids = [[mx, sa[1]], [mx, sb[1]]];
  } else if (da[1] !== 0 && db[1] !== 0) {
    const my = o.mid ?? (sa[1] + sb[1]) / 2;
    mids = [[sa[0], my], [sb[0], my]];
  } else if (da[0] !== 0) mids = [[sb[0], sa[1]]];
  else mids = [[sa[0], sb[1]]];
  s.poly([pa, sa, ...mids, sb, pb], { stroke: color, sw: o.sw ?? 1.4, r: 8, dash: o.dash, op: o.op ?? 0.9 });
  mark(s, pa[0], pa[1], da[0], da[1], kindA, color);
  mark(s, pb[0], pb[1], db[0], db[1], kindB, color);
  if (o.label) s.text(o.lx ?? (sa[0] + sb[0]) / 2, o.ly ?? (sa[1] + sb[1]) / 2 - 6, o.label, { size: 10.5, fill: C.navy300, anchor: "middle" });
}

/** Mermaid erDiagram text from the same data. */
export function mermaid(tables, rels) {
  const out = ["erDiagram"];
  for (const t of tables) {
    out.push(`  ${t.name.replace(/\./g, "_")} {`);
    for (const r of t.rows) {
      const k = r.k === "pkfk" ? "PK, FK" : r.k === "pk" ? "PK" : r.k === "fk" ? "FK" : "";
      out.push(`    ${(r.t || "text").replace(/[^a-z0-9_]/gi, "")} ${r.n}${k ? " " + k : ""}`);
    }
    out.push("  }");
  }
  const card = { "1": "||", n: "}o", "01": "|o" };
  for (const r of rels) {
    // parent (one side) on the left: "parent ||--o{ child"
    const [parent, child, label, parentKind = "1", childKind = "n"] = r;
    const left = parentKind === "01" ? "|o" : "||";
    const right = childKind === "01" ? "o|" : childKind === "1" ? "||" : "o{";
    out.push(`  ${parent.replace(/\./g, "_")} ${left}--${right} ${child.replace(/\./g, "_")} : "${label}"`);
  }
  return out.join("\n") + "\n";
}
