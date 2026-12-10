import { C, FONT, card } from "../kit.mjs";

const TOK = [
  ["Deep", "#0C1B44", "Primary dark surface, text on light", "#FFFFFF"],
  ["Royal", "#2453E8", "Primary actions, links", "#FFFFFF"],
  ["Periwinkle", "#7B93FF", "Accents, symbol on dark", "#0C1B44"],
  ["Nile", "#00B3A4", "Sparingly: never a button or body text", "#0C1B44"],
  ["Paper", "#F5F7FD", "App canvas (light)", "#0C1B44"],
  ["White", "#FFFFFF", "Cards and surfaces", "#0C1B44"],
];
const SCALES = {
  Royal: ["#EEF2FE", "#DCE4FD", "#B9C9FB", "#8FA8F6", "#5B80F0", "#2453E8", "#1C43C9", "#1736A3", "#142D80", "#0F2160"],
  Navy: ["#FFFFFF", "#F5F7FD", "#EEF1F8", "#E3E7F1", "#CDD3E3", "#AEB6CC", "#8590AB", "#646F8C", "#4C5674", "#36405D", "#1B2A55", "#0C1B44", "#070F26"],
  Nile: ["#E6F7F6", "#C2EEEA", "#4FD1C5", "#00B3A4", "#00978A", "#007A70", "#005E57"],
};

function palette(s) {
  s.rect(0, 0, s.w, s.h, { fill: C.paper });
  s.symbol(56, 40, 34, "light");
  s.text(118, 48, "BRAND IDENTITY V1.0 · COLOR", { size: 12.5, weight: 500, fill: C.nile700, ls: 1.6 });
  s.text(118, 82, "Application colors", { size: 28, weight: 600, fill: C.deep });
  s.text(118, 107, "Values from brand/design-tokens/thanawia_tokens.json. These are the app's real tokens.", { size: 14, fill: C.navy600 });
  TOK.forEach((t, i) => {
    const x = 56 + i * 247, y = 150;
    s.rect(x, y, 227, 230, { rx: 16, fill: t[1], stroke: C.navy200, sw: 1 });
    s.text(x + 18, y + 40, t[0], { size: 19, weight: 600, fill: t[3] });
    s.text(x + 18, y + 64, t[1], { size: 14, fill: t[3], op: 0.9 });
    const words = t[2].split(" "); let line = "", ly = y + 170;
    for (const w of words) { if ((line + " " + w).length > 26) { s.text(x + 18, ly, line, { size: 11.5, fill: t[3], op: 0.85 }); ly += 15; line = w; } else line = line ? line + " " + w : w; }
    s.text(x + 18, ly, line, { size: 11.5, fill: t[3], op: 0.85 });
  });
  let y = 420;
  for (const [name, arr] of Object.entries(SCALES)) {
    s.text(56, y + 14, name.toUpperCase() + " SCALE", { size: 12, weight: 600, fill: C.navy600, ls: 1.4 });
    const w = (1488 - (arr.length - 1) * 6) / arr.length;
    arr.forEach((c, i) => {
      const x = 56 + i * (w + 6);
      s.rect(x, y + 26, w, 62, { rx: 8, fill: c, stroke: C.navy200, sw: 1 });
      s.text(x + w / 2, y + 108, c, { size: 10.5, fill: C.navy600, anchor: "middle" });
    });
    y += 138;
  }
  s.text(56, 850, "Presentation-only surfaces used in the dark slides (not in the app theme): panel #10224F, panel 2 #142A5E, line #2A3C70, amber #E8A33D, rose #E26D7A.", { size: 12, fill: C.navy500 });
}

function typography(s) {
  s.rect(0, 0, s.w, s.h, { fill: C.paper });
  s.symbol(56, 40, 34, "light");
  s.text(118, 48, "BRAND IDENTITY V1.0 · TYPE", { size: 12.5, weight: 500, fill: C.nile700, ls: 1.6 });
  s.text(118, 82, "Typography", { size: 28, weight: 600, fill: C.deep });
  s.text(118, 107, "Lexend for English, Readex Pro for Arabic. Weights 400, 500, 600. Bundled with the app, never downloaded.", { size: 14, fill: C.navy600 });
  card(s, 56, 150, 700, 330, { fill: C.white, stroke: C.navy200, rx: 16 });
  s.text(80, 190, "Lexend", { size: 44, weight: 600, fill: C.deep });
  s.text(80, 232, "Find. Compare. Book. Learn.", { size: 24, weight: 500, fill: C.royal });
  s.text(80, 272, "Aa Bb Cc Dd Ee Ff Gg Hh 0123456789", { size: 22, fill: C.navy700 });
  [["Regular 400", 400], ["Medium 500", 500], ["SemiBold 600", 600]].forEach(([t, w], i) => s.text(80, 322 + i * 40, `${t}: Thanawia helps students find teachers`, { size: 20, weight: w, fill: C.deep }));
  card(s, 780, 150, 764, 330, { fill: C.white, stroke: C.navy200, rx: 16 });
  s.text(804, 190, "Readex Pro", { size: 44, weight: 600, fill: C.deep });
  s.text(1520, 232, "ثانوية", { size: 40, weight: 600, fill: C.royal, anchor: "end", family: "'Readex Pro', Lexend, sans-serif" });
  s.text(804, 232, "Arabic wordmark name (from the brand logo)", { size: 15, fill: C.navy600 });
  s.text(804, 290, "Regular 400 · Medium 500 · SemiBold 600", { size: 18, fill: C.navy700 });
  s.text(804, 330, "Arabic UI is out of scope in V1; the font is bundled for later.", { size: 15, fill: C.navy500 });
  const sc = [["Display", "32 / 40", 32], ["Title", "24 / 32", 24], ["Heading", "18 / 26", 18], ["Body", "16 / 24", 16], ["Body small", "14 / 20", 14], ["Caption", "13 / 18", 13], ["Label", "12 / 16", 12]];
  card(s, 56, 504, 1488, 316, { fill: C.white, stroke: C.navy200, rx: 16 });
  s.text(80, 536, "TYPE SCALE (SIZE / LINE HEIGHT)", { size: 12, weight: 600, fill: C.navy600, ls: 1.4 });
  sc.forEach(([n, d, sz], i) => {
    const y = 574 + i * 34;
    s.text(80, y, n, { size: 13, fill: C.navy500 });
    s.text(210, y, d, { size: 13, fill: C.navy500 });
    s.text(320, y + 2, "Teachers, centers, schedules and prices in one place", { size: sz, weight: sz >= 18 ? 600 : 400, fill: C.deep });
  });
}

function logoLight(s) {
  s.rect(0, 0, s.w, s.h, { fill: C.white });
  s.image("04_brand_assets/thanawia_logo_transparent.png", 100, 60, 1000, 400, { par: "xMidYMid meet" });
}
export default [
  { id: "color_palette", out: "04_brand_assets/color_palette", w: 1600, h: 900, build: palette },
  { id: "typography_reference", out: "04_brand_assets/typography_reference", w: 1600, h: 900, build: typography },
  { id: "thanawia_logo", out: "04_brand_assets/thanawia_logo", w: 1200, h: 520, pngWidth: 2400, build: logoLight },
];
