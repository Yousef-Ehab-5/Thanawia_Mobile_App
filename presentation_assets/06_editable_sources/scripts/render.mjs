// Builds every visual in scripts/visuals/*.mjs and renders PNGs with headless Edge.
//
//   node render.mjs                 -> everything
//   node render.mjs arch erd        -> only visuals whose id contains one of the words
//
// Needs: Node 18+, Microsoft Edge (or set BROWSER=path to a Chromium browser).
// Output SVGs are written next to the PNGs; the HTML wrappers used for the
// render are kept in ../html so every PNG can be reproduced and edited.
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { pathToFileURL, fileURLToPath } from "node:url";
import { Svg, PKG } from "./kit.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const BROWSER = process.env.BROWSER || "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const PROFILE = path.join(os.tmpdir(), "thanawia-presentation-edge");
const HTML_DIR = path.join(PKG, "06_editable_sources", "html");
fs.mkdirSync(HTML_DIR, { recursive: true });

const FONTS = `
@font-face{font-family:Lexend;font-weight:400;src:url('../fonts/Lexend-Regular.ttf')}
@font-face{font-family:Lexend;font-weight:500;src:url('../fonts/Lexend-Medium.ttf')}
@font-face{font-family:Lexend;font-weight:600;src:url('../fonts/Lexend-SemiBold.ttf')}
@font-face{font-family:'Readex Pro';font-weight:400;src:url('../fonts/ReadexPro-Regular.ttf')}
@font-face{font-family:'Readex Pro';font-weight:600;src:url('../fonts/ReadexPro-SemiBold.ttf')}`;

const filters = process.argv.slice(2);
const dir = path.join(HERE, "visuals");
const entries = [];
for (const f of fs.readdirSync(dir).filter((x) => x.endsWith(".mjs")).sort()) {
  const mod = await import(pathToFileURL(path.join(dir, f)).href);
  for (const e of mod.default) entries.push(e);
}

let ok = 0, failed = [];
for (const e of entries) {
  if (filters.length && !filters.some((w) => e.id.includes(w))) continue;
  const s = new Svg(e.w, e.h);
  e.build(s);
  const outBase = path.join(PKG, e.out); // without extension
  fs.mkdirSync(path.dirname(outBase), { recursive: true });
  const rootRel = path.relative(path.dirname(outBase), PKG).split(path.sep).join("/") || ".";
  if (e.files) for (const [rel, content] of Object.entries(e.files())) fs.writeFileSync(path.join(PKG, rel), content);
  if (e.svg !== false) fs.writeFileSync(outBase + ".svg", `<?xml version="1.0" encoding="UTF-8"?>\n` + s.toString(rootRel));
  const html = `<!doctype html><html><head><meta charset="utf-8"><title>${e.id}</title><style>${FONTS}
html,body{margin:0;padding:0;background:${e.transparent ? "transparent" : "#000"};overflow:hidden}
svg{display:block}</style></head><body>${s.toString("../..")}</body></html>`;
  const htmlPath = path.join(HTML_DIR, e.id + ".html");
  fs.writeFileSync(htmlPath, html);
  const dsf = (e.pngWidth ?? e.w * 2) / e.w;
  const pngPath = outBase + ".png";
  const args = ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
    `--user-data-dir=${PROFILE}`, `--force-device-scale-factor=${dsf}`,
    `--window-size=${e.w},${e.h}`, "--run-all-compositor-stages-before-draw", "--virtual-time-budget=4000",
    ...(e.transparent ? ["--default-background-color=00000000"] : []),
    `--screenshot=${pngPath}`, pathToFileURL(htmlPath).href];
  const r = spawnSync(BROWSER, args, { encoding: "utf8", timeout: 60000 });
  if (!fs.existsSync(pngPath)) { failed.push(e.id); console.log("FAILED", e.id, r.stderr?.slice(0, 200)); continue; }
  const buf = fs.readFileSync(pngPath);
  const pw = buf.readUInt32BE(16), ph = buf.readUInt32BE(20);
  console.log(`ok ${e.id}  ${pw}x${ph}  ${path.relative(PKG, pngPath)}`);
  ok++;
}
console.log(`rendered ${ok}, failed ${failed.length}${failed.length ? ": " + failed.join(", ") : ""}`);
