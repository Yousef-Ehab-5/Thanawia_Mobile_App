// Shared design system for the Thanawia DEPI presentations (presentation theme only:
// it is NOT the application's theme; the logo and screenshots are the real ones).
const path = require('path');
const fs = require('fs');
const sharp = require('sharp');
const PptxGenJS = require('pptxgenjs');

const ROOT = path.resolve(__dirname, '..');          // .../07_final_discussion
const REPO = path.resolve(ROOT, '..', '..');         // repository root
const GEN = path.join(__dirname, 'generated');       // generated PNGs (icons, rounded shots)
fs.mkdirSync(GEN, { recursive: true });

const C = {
  midnight: '061B3C', deep: '142B4A', peri: '818CF8', teal: '14B8A6', cyan: '06B6D4',
  off: 'F8FAFC', white: 'FFFFFF', slate: '64748B',
  panel: '0D2750',        // panel on dark slides
  panelLine: '24406E',    // hairline on dark
  mutedDark: 'B4C0D8',    // secondary text on dark
  line: 'E2E8F0',         // hairline on light
  ink: '0B1B3A',          // body text on light
  tealDeep: '0E8F82',     // teal text on light (contrast)
  periDeep: '4F5BD5',     // periwinkle text on light
  amber: 'B45309',
};
const F = { reg: 'Segoe UI', semi: 'Segoe UI Semibold', light: 'Segoe UI Light', mono: 'Consolas' };

const W = 13.333, H = 7.5;

function newDeck(title) {
  const p = new PptxGenJS();
  p.layout = 'LAYOUT_WIDE';
  p.author = 'Yousef Ehab Disoki';
  p.company = 'Thanawia';
  p.title = title;
  p.subject = 'DEPI final project: Thanawia';
  return p;
}

// ---------------------------------------------------------------- text helpers
function T(slide, text, o = {}) {
  slide.addText(text, {
    x: o.x, y: o.y, w: o.w, h: o.h,
    fontFace: o.font || F.reg, fontSize: o.size || 14, color: o.color || C.ink,
    bold: !!o.bold, italic: !!o.italic, align: o.align || 'left', valign: o.valign || 'top',
    margin: o.margin === undefined ? 0 : o.margin, charSpacing: o.spacing, lineSpacingMultiple: o.line,
    fit: 'none', wrap: o.wrap === undefined ? true : o.wrap, paraSpaceAfter: o.after,
    breakLine: o.breakLine,
  });
}
// Rich runs: array of {text, options}
function TR(slide, runs, o = {}) {
  slide.addText(runs, {
    x: o.x, y: o.y, w: o.w, h: o.h, fontFace: o.font || F.reg, fontSize: o.size || 14,
    color: o.color || C.ink, align: o.align || 'left', valign: o.valign || 'top', margin: 0,
    lineSpacingMultiple: o.line, fit: 'none', paraSpaceAfter: o.after,
  });
}
function bg(slide, dark) { slide.background = { color: dark ? C.midnight : C.off }; }

function rect(slide, x, y, w, h, fill, o = {}) {
  slide.addShape(o.round ? 'roundRect' : 'rect', {
    x, y, w, h, fill: fill ? { color: fill, transparency: o.alpha || 0 } : { type: 'none' },
    line: o.line ? { color: o.line, width: o.lw || 0.75, dashType: o.dash } : { type: 'none' },
    rectRadius: o.round ? o.round : undefined,
  });
}
function hline(slide, x, y, w, color, lw = 0.75, dash) {
  slide.addShape('line', { x, y, w, h: 0, line: { color, width: lw, dashType: dash } });
}
function vline(slide, x, y, h, color, lw = 0.75, dash) {
  slide.addShape('line', { x, y, w: 0, h, line: { color, width: lw, dashType: dash } });
}
function arrow(slide, x1, y1, x2, y2, color, lw = 1.5, dash) {
  const x = Math.min(x1, x2), y = Math.min(y1, y2);
  slide.addShape('line', {
    x, y, w: Math.abs(x2 - x1), h: Math.abs(y2 - y1),
    flipH: x2 < x1, flipV: y2 < y1,
    line: { color, width: lw, endArrowType: 'triangle', dashType: dash },
  });
}
function dot(slide, cx, cy, r, fill, line) {
  slide.addShape('ellipse', { x: cx - r, y: cy - r, w: 2 * r, h: 2 * r, fill: { color: fill }, line: line ? { color: line, width: 1 } : { type: 'none' } });
}
function pill(slide, text, x, y, w, h, o = {}) {
  rect(slide, x, y, w, h, o.fill || null, { round: h / 2 / 1, line: o.line, lw: o.lw, alpha: o.alpha });
  T(slide, text, { x, y, w, h, size: o.size || 11, color: o.color || C.ink, font: o.font || F.semi, align: 'center', valign: 'middle', spacing: o.spacing });
}

// ---------------------------------------------------------------- chrome
function chrome(slide, n, dark, label) {
  const c = dark ? C.mutedDark : C.slate;
  T(slide, String(n).padStart(2, '0'), { x: W - 1.0, y: H - 0.5, w: 0.6, h: 0.25, size: 10, color: c, align: 'right', font: F.reg, spacing: 1 });
  T(slide, label || 'Thanawia  ·  DEPI final project', { x: 0.6, y: H - 0.5, w: 6, h: 0.25, size: 10, color: c, font: F.reg, spacing: 0.5 });
}
function eyebrow(slide, text, x, y, dark) {
  T(slide, text.toUpperCase(), { x, y, w: 8, h: 0.3, size: 11, color: dark ? C.teal : C.tealDeep, font: F.semi, spacing: 3 });
}
function title(slide, text, x, y, w, dark, size = 34) {
  T(slide, text, { x, y, w, h: size / 72 * 1.25 * (text.split('\n').length), size, color: dark ? C.white : C.midnight, font: F.semi, line: 0.95 });
}

// ---------------------------------------------------------------- images
const LOGO = {
  // official brand exports from /brand/png/logo (never redrawn)
  hWhite: path.join(REPO, 'brand/png/logo/thanawia_logo_horizontal_en_white_2048.png'),
  hDark: path.join(REPO, 'brand/png/logo/thanawia_logo_horizontal_en_dark_2048.png'),
  symWhite: path.join(REPO, 'brand/png/symbol/thanawia_symbol_white_1024.png'),
  symDark: path.join(REPO, 'brand/png/symbol/thanawia_symbol_dark_1024.png'),
  symLight: path.join(REPO, 'brand/png/symbol/thanawia_symbol_light_1024.png'),
};
async function imgSize(p) { const m = await sharp(p).metadata(); return { w: m.width, h: m.height }; }

// Rounded-corner copy of a screenshot (for the device frame).
async function roundedShot(src, name, radiusPct = 0.075) {
  const out = path.join(GEN, `${name}.png`);
  const meta = await sharp(src).metadata();
  const r = Math.round(meta.width * radiusPct);
  const mask = Buffer.from(`<svg width="${meta.width}" height="${meta.height}"><rect width="${meta.width}" height="${meta.height}" rx="${r}" ry="${r}"/></svg>`);
  await sharp(src).composite([{ input: mask, blend: 'dest-in' }]).png().toFile(out);
  return { file: out, ratio: meta.width / meta.height };
}

// A phone: dark frame (native rounded rectangle) + the real screenshot inside.
function phone(slide, shot, x, y, h, o = {}) {
  const ratio = shot.ratio;               // screenshot w/h
  const bez = 0.075 * (h / 6);            // bezel scales with the phone
  const ih = h - 2 * bez, iw = ih * ratio, w = iw + 2 * bez;
  if (o.shadow !== false) {
    slide.addShape('roundRect', { x: x + 0.04, y: y + 0.12, w, h, rectRadius: 0.32 * (h / 6), fill: { color: '000000', transparency: o.dark ? 55 : 82 }, line: { type: 'none' } });
  }
  slide.addShape('roundRect', { x, y, w, h, rectRadius: 0.32 * (h / 6), fill: { color: '0A1226' }, line: { color: '2B3A59', width: 1 } });
  slide.addImage({ path: shot.file, x: x + bez, y: y + bez, w: iw, h: ih });
  return { w, h };
}
function phoneWidth(shot, h) { const bez = 0.075 * (h / 6); return (h - 2 * bez) * shot.ratio + 2 * bez; }

// ---------------------------------------------------------------- icons (outline, 24 grid)
const ICON_PATHS = {
  user: '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4.4 3.6-7 8-7s8 2.6 8 7"/>',
  users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c0-3.8 2.9-6 6.5-6s6.5 2.2 6.5 6"/><circle cx="17.5" cy="9" r="2.8"/><path d="M17 14.2c2.8.2 4.5 2 4.5 5.3"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
  building: '<rect x="4" y="3" width="16" height="18" rx="1.5"/><path d="M9 7.5h2M13 7.5h2M9 11.5h2M13 11.5h2M10 21v-4h4v4"/>',
  calendar: '<rect x="3.5" y="5" width="17" height="15.5" rx="2"/><path d="M3.5 10h17M8 3v4M16 3v4"/>',
  lock: '<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8 10.5V8a4 4 0 018 0v2.5"/>',
  shield: '<path d="M12 3l7.5 3v5.5c0 4.6-3.1 8.2-7.5 9.5-4.4-1.3-7.5-4.9-7.5-9.5V6z"/><path d="M8.7 12l2.3 2.3 4.3-4.6"/>',
  database: '<ellipse cx="12" cy="6" rx="7.5" ry="3"/><path d="M4.5 6v6c0 1.7 3.4 3 7.5 3s7.5-1.3 7.5-3V6M4.5 12v6c0 1.7 3.4 3 7.5 3s7.5-1.3 7.5-3v-6"/>',
  cloud: '<path d="M7 18.5a4.5 4.5 0 01-.6-8.96A6 6 0 0117.9 8.6 4.9 4.9 0 0117 18.5z"/>',
  phone: '<rect x="6.5" y="2.5" width="11" height="19" rx="2.5"/><path d="M10.5 18.5h3"/>',
  layers: '<path d="M12 3l9 5-9 5-9-5z"/><path d="M3 12.5l9 5 9-5M3 16.5l9 5 9-5"/>',
  code: '<path d="M8.5 7L3.5 12l5 5M15.5 7l5 5-5 5M13.5 5l-3 14"/>',
  check: '<circle cx="12" cy="12" r="9"/><path d="M8 12.3l2.8 2.8L16.3 9.5"/>',
  clipboard: '<rect x="5" y="4.5" width="14" height="17" rx="2"/><path d="M9 4.5V3h6v1.5M8.5 11h7M8.5 15h5"/>',
  ticket: '<path d="M3.5 8a2 2 0 002-2h13a2 2 0 002 2v2a2 2 0 000 4v2a2 2 0 00-2 2h-13a2 2 0 00-2-2v-2a2 2 0 000-4z" transform="translate(0 -1)"/><path d="M14 6v12" stroke-dasharray="1.5 2.2"/>',
  pin: '<path d="M12 21s-6.5-5.7-6.5-11a6.5 6.5 0 0113 0c0 5.3-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
  chat: '<path d="M4 5.5h16v11H9.5L5 20.5v-4H4z"/>',
  flag: '<path d="M5 21V4M5 4.5h11l-1.8 3.8L16 12H5"/>',
  bolt: '<path d="M13 2.5L5 13.5h6l-1 8 8-11h-6z"/>',
  rocket: '<path d="M14.5 4.5c3-1.3 5-1.2 5-1.2s.1 2-1.2 5l-5.3 5.3-3.8-3.8z"/><path d="M9.2 10.7l-3.5.8-1.7 3.2 3.7.2M13.3 14.8l-.8 3.5-3.2 1.7-.2-3.7M7.3 16.7l-2.8 2.8"/>',
  eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
  gear: '<circle cx="12" cy="12" r="3"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M18.7 5.3l-2.1 2.1M7.4 16.6l-2.1 2.1"/>',
  test: '<path d="M9 3h6M10 3v6.5L4.5 19a1.8 1.8 0 001.6 2.7h11.8a1.8 1.8 0 001.6-2.7L14 9.5V3"/><path d="M7.5 15h9"/>',
  key: '<circle cx="8" cy="15" r="4.5"/><path d="M11.3 11.7L20 3M16 7l3 3"/>',
  wifi: '<path d="M2.5 9.5a14 14 0 0119 0M5.5 13a9.5 9.5 0 0113 0M8.7 16.4a5 5 0 016.6 0"/><circle cx="12" cy="19.5" r="1" />',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5.3l3.5 2"/>',
  arrowright: '<path d="M4 12h16M14 6l6 6-6 6"/>',
  book: '<path d="M4 5.5C4 4.7 4.7 4 5.5 4H11v16H5.5C4.7 20 4 19.3 4 18.5zM20 5.5c0-.8-.7-1.5-1.5-1.5H13v16h5.5c.8 0 1.5-.7 1.5-1.5z"/>',
  bell: '<path d="M6 17V11a6 6 0 0112 0v6l1.5 2h-15zM10 21h4"/>',
};
const iconCache = {};
async function icon(name, color, px = 192) {
  const key = `${name}_${color}`;
  if (iconCache[key]) return iconCache[key];
  const out = path.join(GEN, `icon_${name}_${color}.png`);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="0 0 24 24" fill="none" stroke="#${color}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${ICON_PATHS[name]}</svg>`;
  await sharp(Buffer.from(svg), { density: 300 }).resize(px, px).png().toFile(out);
  iconCache[key] = out;
  return out;
}
async function addIcon(slide, name, x, y, s, color) {
  slide.addImage({ path: await icon(name, color), x, y, w: s, h: s });
}

module.exports = {
  PptxGenJS, C, F, W, H, ROOT, REPO, GEN, LOGO, newDeck, T, TR, bg, rect, hline, vline, arrow, dot, pill,
  chrome, eyebrow, title, roundedShot, phone, phoneWidth, icon, addIcon, imgSize, sharp, path, fs,
};
