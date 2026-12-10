// Shared drawing kit for the Thanawia presentation package.
// Pure Node, no dependencies. Every visual is an SVG string; render.mjs turns
// it into PNG with the locally installed Microsoft Edge (headless).
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const PKG = path.resolve(HERE, "..", ".."); // presentation_assets
export const REPO = path.resolve(PKG, "..");
const BRAND_SVG = path.join(REPO, "packages", "thanawia_brand", "assets", "svg");

// ---- palette -------------------------------------------------------------
// App tokens (brand/design-tokens/thanawia_tokens.json) plus presentation-only
// surfaces, marked "P". The application theme is not changed by any of this.
export const C = {
  deep: "#0C1B44", royal: "#2453E8", peri: "#7B93FF", nile: "#00B3A4",
  paper: "#F5F7FD", white: "#FFFFFF",
  navy950: "#070F26", navy900: "#0C1B44", navy800: "#1B2A55", navy700: "#36405D",
  navy600: "#4C5674", navy500: "#646F8C", navy400: "#8590AB", navy300: "#AEB6CC",
  navy200: "#CDD3E3", navy100: "#E3E7F1", navy50: "#EEF1F8",
  royal200: "#B9C9FB", royal300: "#8FA8F6", royal400: "#5B80F0", royal100: "#DCE4FD", royal50: "#EEF2FE",
  nile300: "#4FD1C5", nile100: "#C2EEEA", nile50: "#E6F7F6", nile700: "#007A70",
  // P: presentation-only
  panel: "#10224F", panel2: "#142A5E", line: "#2A3C70", amber: "#E8A33D", rose: "#E26D7A",
};
export const FONT = "Lexend, 'Segoe UI', Arial, sans-serif";

export const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
const n = (v) => (Math.round(v * 100) / 100).toString();

// ---- icon + brand data ---------------------------------------------------
const ICONS = JSON.parse(fs.readFileSync(path.join(PKG, "06_editable_sources", "icons", "icons.json"), "utf8"));
function brandFile(rel) {
  const t = fs.readFileSync(path.join(BRAND_SVG, rel), "utf8");
  const vb = /viewBox="([^"]+)"/.exec(t)[1].split(/\s+/).map(Number);
  const inner = t.replace(/^[\s\S]*?<svg[^>]*>/, "").replace(/<\/svg>\s*$/, "").replace(/<title>[\s\S]*?<\/title>/, "");
  return { vb, inner };
}

export class Svg {
  constructor(w, h, opts = {}) {
    this.w = w; this.h = h; this.parts = []; this.defs = []; this.ids = 0; this.markers = new Set();
    this.opts = opts;
  }
  uid(p = "i") { return `${p}${++this.ids}`; }
  add(s) { this.parts.push(s); return this; }
  def(s) { this.defs.push(s); return this; }
  attrs(o) {
    let a = "";
    if (o.fill !== undefined) a += ` fill="${o.fill}"`;
    if (o.stroke) a += ` stroke="${o.stroke}" stroke-width="${o.sw ?? 1}"`;
    if (o.dash) a += ` stroke-dasharray="${o.dash}"`;
    if (o.op !== undefined) a += ` opacity="${o.op}"`;
    if (o.filter) a += ` filter="url(#${o.filter})"`;
    if (o.cap) a += ` stroke-linecap="${o.cap}" stroke-linejoin="round"`;
    return a;
  }
  rect(x, y, w, h, o = {}) {
    const rx = o.rx !== undefined ? ` rx="${o.rx}"` : "";
    return this.add(`<rect x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}"${rx}${this.attrs({ fill: "none", ...o })}/>`);
  }
  circle(cx, cy, r, o = {}) {
    return this.add(`<circle cx="${n(cx)}" cy="${n(cy)}" r="${n(r)}"${this.attrs({ fill: "none", ...o })}/>`);
  }
  path(d, o = {}) { return this.add(`<path d="${d}"${this.attrs({ fill: "none", ...o })}/>`); }
  line(x1, y1, x2, y2, o = {}) {
    const m = o.arrow ? ` marker-end="url(#${this.marker(o.stroke ?? C.peri)})"` : "";
    return this.add(`<line x1="${n(x1)}" y1="${n(y1)}" x2="${n(x2)}" y2="${n(y2)}"${m}${this.attrs({ stroke: C.peri, ...o })}/>`);
  }
  marker(color) {
    const id = "ah" + color.replace("#", "");
    if (!this.markers.has(id)) {
      this.markers.add(id);
      this.def(`<marker id="${id}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M1 1.5L8.5 5L1 8.5Z" fill="${color}"/></marker>`);
    }
    return id;
  }
  /** Polyline with rounded corners. pts = [[x,y],...] */
  poly(pts0, o = {}) {
    const r = o.r ?? 10;
    // drop consecutive duplicate points (zero-length segments break the corner rounding)
    const pts = pts0.filter((p, i) => i === 0 || Math.hypot(p[0] - pts0[i - 1][0], p[1] - pts0[i - 1][1]) > 0.01);
    let d = `M${n(pts[0][0])} ${n(pts[0][1])}`;
    for (let i = 1; i < pts.length - 1; i++) {
      const [px, py] = pts[i - 1], [cx, cy] = pts[i], [nx, ny] = pts[i + 1];
      const l1 = Math.hypot(cx - px, cy - py), l2 = Math.hypot(nx - cx, ny - cy);
      const rr = Math.min(r, l1 / 2, l2 / 2);
      const ax = cx - ((cx - px) / l1) * rr, ay = cy - ((cy - py) / l1) * rr;
      const bx = cx + ((nx - cx) / l2) * rr, by = cy + ((ny - cy) / l2) * rr;
      d += `L${n(ax)} ${n(ay)}Q${n(cx)} ${n(cy)} ${n(bx)} ${n(by)}`;
    }
    const last = pts[pts.length - 1];
    d += `L${n(last[0])} ${n(last[1])}`;
    const m = o.arrow ? ` marker-end="url(#${this.marker(o.stroke ?? C.peri)})"` : "";
    const ms = o.arrowStart ? ` marker-start="url(#${this.marker(o.stroke ?? C.peri)})"` : "";
    return this.add(`<path d="${d}"${m}${ms}${this.attrs({ fill: "none", stroke: C.peri, sw: 1.6, ...o })}/>`);
  }
  /** Text. `s` may be a string with \n or an array of lines. size in px. */
  text(x, y, s, o = {}) {
    const lines = Array.isArray(s) ? s : String(s).split("\n");
    const size = o.size ?? 14, lh = o.lh ?? size * 1.32;
    const anchor = o.anchor ? ` text-anchor="${o.anchor}"` : "";
    const ls = o.ls ? ` letter-spacing="${o.ls}"` : "";
    const fam = o.family ?? FONT;
    const spans = lines.map((l, i) => `<tspan x="${n(x)}" dy="${i === 0 ? 0 : n(lh)}">${esc(l)}</tspan>`).join("");
    return this.add(`<text x="${n(x)}" y="${n(y)}" font-family="${fam}" font-size="${size}" font-weight="${o.weight ?? 400}" fill="${o.fill ?? C.white}"${anchor}${ls}${o.op !== undefined ? ` opacity="${o.op}"` : ""}>${spans}</text>`);
  }
  icon(name, x, y, size, fill = C.white, o = {}) {
    const ic = ICONS[name];
    if (!ic) { console.warn("missing icon", name); return this; }
    const [, , w, h] = ic.vb.split(" ").map(Number);
    const s = size / h;
    return this.add(`<g transform="translate(${n(x)} ${n(y)}) scale(${n(s)})"${o.op !== undefined ? ` opacity="${o.op}"` : ""}><path d="${ic.d}" fill="${fill}"/></g>`);
  }
  /** Centered icon inside box (cx, cy). */
  iconC(name, cx, cy, size, fill, o) { return this.icon(name, cx - size / 2, cy - size / 2, size, fill, o); }
  /** Official Thanawia symbol, drawn from the brand package. variant: dark|light|white|black */
  symbol(x, y, height, variant = "dark") {
    const b = brandFile(`symbol/thanawia_symbol_${variant}.svg`);
    const s = height / b.vb[3];
    return this.add(`<g transform="translate(${n(x)} ${n(y)}) scale(${n(s)}) translate(${-b.vb[0]} ${-b.vb[1]})">${b.inner}</g>`);
  }
  symbolWidth(height, variant = "dark") { const b = brandFile(`symbol/thanawia_symbol_${variant}.svg`); return (b.vb[2] / b.vb[3]) * height; }
  wordmark(x, y, height, variant = "white") {
    const b = brandFile(`wordmark/thanawia_wordmark_en_${variant}.svg`);
    const s = height / b.vb[3];
    return this.add(`<g transform="translate(${n(x)} ${n(y)}) scale(${n(s)}) translate(${-b.vb[0]} ${-b.vb[1]})">${b.inner}</g>`);
  }
  wordmarkWidth(height, variant = "white") { const b = brandFile(`wordmark/thanawia_wordmark_en_${variant}.svg`); return (b.vb[2] / b.vb[3]) * height; }
  logoH(x, y, height, variant = "dark") {
    const b = brandFile(`logo/thanawia_logo_horizontal_en_${variant}.svg`);
    const s = height / b.vb[3];
    this.add(`<g transform="translate(${n(x)} ${n(y)}) scale(${n(s)}) translate(${-b.vb[0]} ${-b.vb[1]})">${b.inner}</g>`);
    return (b.vb[2] / b.vb[3]) * height;
  }
  /** Raster image; `href` is relative to presentation_assets (root token resolved at write time). */
  image(href, x, y, w, h, o = {}) {
    const clip = o.clipRx ? (() => { const id = this.uid("c"); this.def(`<clipPath id="${id}"><rect x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}" rx="${o.clipRx}"/></clipPath>`); return ` clip-path="url(#${id})"`; })() : "";
    return this.add(`<image href="{{ROOT}}/${href}" x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}" preserveAspectRatio="${o.par ?? "xMidYMid slice"}"${clip}/>`);
  }
  group(open) { return this.add(open); }
  end() { return this.add("</g>"); }
  shadow(id = "sh", dy = 18, blur = 28, op = 0.45, color = "#000") {
    return this.def(`<filter id="${id}" x="-30%" y="-20%" width="160%" height="150%"><feDropShadow dx="0" dy="${dy}" stdDeviation="${blur / 2}" flood-color="${color}" flood-opacity="${op}"/></filter>`);
  }
  toString(rootRel = "..") {
    const defs = this.defs.length ? `<defs>${this.defs.join("")}</defs>` : "";
    const body = this.parts.join("\n").replaceAll("{{ROOT}}", rootRel);
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${this.w} ${this.h}" width="${this.w}" height="${this.h}" font-family="${FONT}">${defs}\n${body}\n</svg>`;
  }
}

// ---- common compositions -------------------------------------------------
/** Dark presentation background with a very restrained glow. */
export function darkBg(s, { glow = true } = {}) {
  s.def(`<linearGradient id="bgG" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${C.navy950}"/><stop offset="1" stop-color="${C.deep}"/></linearGradient>`);
  s.def(`<radialGradient id="glowR" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.royal}" stop-opacity="0.28"/><stop offset="1" stop-color="${C.royal}" stop-opacity="0"/></radialGradient>`);
  s.def(`<radialGradient id="glowN" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${C.nile}" stop-opacity="0.16"/><stop offset="1" stop-color="${C.nile}" stop-opacity="0"/></radialGradient>`);
  s.rect(0, 0, s.w, s.h, { fill: "url(#bgG)" });
  if (glow) {
    s.circle(s.w * 0.82, s.h * 0.12, s.h * 0.62, { fill: "url(#glowR)" });
    s.circle(s.w * 0.08, s.h * 0.98, s.h * 0.5, { fill: "url(#glowN)" });
  }
}
export function lightBg(s) { s.rect(0, 0, s.w, s.h, { fill: C.paper }); }

/** Footer strip used on the engineering and product visuals. */
export function footer(s, text, { y, x = 64, fill = C.navy400 } = {}) {
  s.text(x, y ?? s.h - 28, text, { size: 12.5, fill });
}

/** Android phone frame (Pixel-like). x,y = top-left, w = outer width. Screen ratio 9:20. */
export function phone(s, x, y, w, href, o = {}) {
  const bez = w * 0.032, sw = w - 2 * bez, sh = sw * (2424 / 1080), h = sh + 2 * bez;
  const R = w * 0.14, r = R - bez;
  const id = s.uid("p");
  s.def(`<clipPath id="${id}"><rect x="${n(x + bez)}" y="${n(y + bez)}" width="${n(sw)}" height="${n(sh)}" rx="${n(r)}"/></clipPath>`);
  const tf = o.rotate ? ` transform="rotate(${o.rotate} ${n(x + w / 2)} ${n(y + h / 2)})"` : "";
  s.add(`<g${tf}>`);
  if (!o.flat) s.rect(x, y, w, h, { rx: R, fill: "#000", filter: o.filter ?? "phSh", op: 1 });
  // side buttons
  s.rect(x + w - 1, y + h * 0.2, 4, h * 0.07, { rx: 2, fill: "#1a1f2e" });
  s.rect(x + w - 1, y + h * 0.3, 4, h * 0.13, { rx: 2, fill: "#1a1f2e" });
  s.rect(x, y, w, h, { rx: R, fill: "#0b0e17", stroke: "#2b3350", sw: 1.5 });
  s.add(`<image href="{{ROOT}}/${href}" x="${n(x + bez)}" y="${n(y + bez)}" width="${n(sw)}" height="${n(sh)}" preserveAspectRatio="xMidYMid slice" clip-path="url(#${id})"/>`);
  // punch-hole camera (drawn over the screenshot's own status bar area, very small)
  s.circle(x + w / 2, y + bez + sw * 0.045, sw * 0.017, { fill: "#05070d" });
  s.end();
  return { w, h };
}
export function phoneFilters(s) {
  s.shadow("phSh", 24, 40, 0.55);
}
export const phoneHeight = (w) => (w - 2 * w * 0.032) * (2424 / 1080) + 2 * w * 0.032;

/** Rounded card. */
export function card(s, x, y, w, h, o = {}) {
  s.rect(x, y, w, h, { rx: o.rx ?? 14, fill: o.fill ?? C.panel, stroke: o.stroke ?? C.line, sw: o.sw ?? 1, filter: o.filter, dash: o.dash });
}
/** Small pill label. */
export function pill(s, x, y, label, o = {}) {
  const size = o.size ?? 12, padX = o.padX ?? 12, w = label.length * size * 0.6 + padX * 2, h = size + 12;
  s.rect(x, y, w, h, { rx: h / 2, fill: o.fill ?? "none", stroke: o.stroke ?? C.line, sw: 1, dash: o.dash });
  s.text(x + w / 2, y + h / 2 + size * 0.36, label, { size, fill: o.color ?? C.navy300, anchor: "middle", weight: o.weight ?? 500 });
  return w;
}
/** Section number badge + heading. */
export function badge(s, x, y, num, label, o = {}) {
  s.circle(x + 16, y + 16, 16, { fill: o.fill ?? C.nile });
  s.text(x + 16, y + 21.5, num, { size: 13, weight: 600, fill: C.navy950, anchor: "middle" });
  s.text(x + 42, y + 22, label, { size: o.size ?? 19, weight: 600, fill: o.color ?? C.white });
}
