// Shared slide frames: header (symbol, title, subtitle) and evidence footer.
import { C, darkBg, card } from "./kit.mjs";

/** Dark engineering slide frame. Returns the y where content may start. */
export function engFrame(s, { kicker, title, subtitle, evidence, glow = true }) {
  darkBg(s, { glow });
  const x = 56;
  s.symbol(x, 38, 34, "dark");
  s.text(x + 62, 48, kicker, { size: 12.5, weight: 500, fill: C.nile300, ls: 1.6 });
  s.text(x + 62, 82, title, { size: 28, weight: 600, fill: C.white });
  if (subtitle) s.text(x + 62, 107, subtitle, { size: 14, fill: C.navy300 });
  // evidence footer
  s.line(56, s.h - 44, s.w - 56, s.h - 44, { stroke: C.line, sw: 1 });
  s.text(56, s.h - 22, evidence, { size: 12, fill: C.navy400 });
  s.wordmark(s.w - 56 - s.wordmarkWidth(16), s.h - 36, 16, "white");
  return 124;
}

/** Light slide frame (product visuals that print well). */
export function lightFrame(s, { kicker, title, subtitle, evidence }) {
  s.rect(0, 0, s.w, s.h, { fill: C.paper });
  s.symbol(56, 38, 34, "light");
  s.text(118, 48, kicker, { size: 12.5, weight: 500, fill: C.nile700, ls: 1.6 });
  s.text(118, 82, title, { size: 28, weight: 600, fill: C.deep });
  if (subtitle) s.text(118, 107, subtitle, { size: 14, fill: C.navy600 });
  s.line(56, s.h - 44, s.w - 56, s.h - 44, { stroke: C.navy200, sw: 1 });
  s.text(56, s.h - 22, evidence, { size: 12, fill: C.navy500 });
  return 124;
}

/** A layer row: icon, title, one-line detail. */
export function layerRow(s, x, y, w, h, { icon, title, detail, accent = C.peri, fill = C.panel, titleSize = 15 }) {
  card(s, x, y, w, h, { fill, rx: 12 });
  s.rect(x, y + 10, 3, h - 20, { fill: accent, rx: 1.5 });
  s.iconC(icon, x + 34, y + h / 2, 24, accent);
  s.text(x + 62, y + h / 2 - (detail ? 3 : -5), title, { size: titleSize, weight: 600 });
  if (detail) s.text(x + 62, y + h / 2 + 17, detail, { size: 12, fill: C.navy300 });
}

/** Tile with centered icon, title and optional lines. */
export function tile(s, x, y, w, h, { icon, title, lines = [], accent = C.peri, fill = C.panel, stroke }) {
  card(s, x, y, w, h, { fill, stroke, rx: 12 });
  s.iconC(icon, x + w / 2, y + 28, 26, accent);
  s.text(x + w / 2, y + 62, title, { size: 14, weight: 600, anchor: "middle" });
  lines.forEach((l, i) => s.text(x + w / 2, y + 82 + i * 16, l, { size: 11.5, fill: C.navy300, anchor: "middle" }));
}
