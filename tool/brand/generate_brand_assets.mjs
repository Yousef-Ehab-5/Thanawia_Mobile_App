// Regenerates every Thanawia brand asset from the approved identity manual,
// app_identity/Thanawia brand identity.html (Brand Identity V1.0).
//
//   node tool/brand/generate_brand_assets.mjs
//
// The manual holds the vector sources (the `A` dictionary) and the color tokens
// (`TK`). SVG sources are written byte for byte; raster files are drawn from
// those same sources by a local headless Microsoft Edge (or Chrome, set
// BROWSER=path). No packages and no network access. Never edit the outputs by
// hand: change the manual (with the owner's approval) and run this again.
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { crc32, deflateSync } from "node:zlib";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const manualPath = "app_identity/Thanawia brand identity.html";
const manual = readFileSync(join(root, manualPath), "utf8");

/** The JSON object literal that follows `marker` in the manual. */
function literal(marker) {
  const start = manual.indexOf("{", manual.indexOf(marker));
  let depth = 0;
  let inString = false;
  for (let i = start; i < manual.length; i++) {
    const c = manual[i];
    if (inString) {
      if (c === "\\") i++;
      else if (c === '"') inString = false;
    } else if (c === '"') inString = true;
    else if (c === "{") depth++;
    else if (c === "}" && --depth === 0) return JSON.parse(manual.slice(start, i + 1));
  }
  throw new Error(`No object after ${marker}`);
}

const A = literal("const A=");
const TK = literal("TK=");

const written = new Map();
function write(path, data) {
  const target = join(root, path);
  mkdirSync(dirname(target), { recursive: true });
  const bytes = Buffer.isBuffer(data) ? data : Buffer.from(data, "utf8");
  writeFileSync(target, bytes);
  written.set(path, createHash("sha256").update(bytes).digest("hex"));
}

function source(key) {
  if (!A[key]) throw new Error(`The manual has no asset ${key}`);
  return A[key];
}

// ---------------------------------------------------------------- vectors

const bundle = "packages/thanawia_brand/assets"; // shipped inside the apps
const exportsDir = "brand"; // hand-off files, not bundled

for (const key of Object.keys(A)) {
  const bundled = key.match(/^assets\/brand\/svg\/(.+)$/);
  if (bundled) write(`${bundle}/svg/${bundled[1]}`, A[key]);
  else write(`${exportsDir}/svg/${key.replace(/^assets\/brand\//, "")}`, A[key]);
}

// ---------------------------------------------------------------- raster

const browser =
  process.env.BROWSER ??
  [
    "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Google/Chrome/Application/chrome.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  ].find(existsSync);
if (!browser) throw new Error("No browser found; set BROWSER to Edge or Chrome.");

const profile = mkdtempSync(join(tmpdir(), "thanawia-brand-"));
const child = spawn(browser, [
  "--headless=new",
  "--disable-gpu",
  "--no-first-run",
  "--remote-debugging-port=0",
  `--user-data-dir=${profile}`,
  "about:blank",
]);
const port = await new Promise((ok, fail) => {
  let log = "";
  child.stderr.on("data", (d) => {
    log += d;
    const m = log.match(/DevTools listening on ws:\/\/127\.0\.0\.1:(\d+)/);
    if (m) ok(m[1]);
  });
  child.on("exit", () => fail(new Error(`The browser stopped early:\n${log}`)));
});
const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
await new Promise((ok, fail) => {
  ws.onopen = ok;
  ws.onerror = fail;
});
let nextId = 0;
const pending = new Map();
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  pending.get(d.id)?.(d);
  pending.delete(d.id);
};
const send = (method, params) =>
  new Promise((ok, fail) => {
    const id = ++nextId;
    pending.set(id, (d) => (d.error ? fail(new Error(d.error.message)) : ok(d.result)));
    ws.send(JSON.stringify({ id, method, params }));
  });

const viewBox = (svg) => svg.match(/viewBox="([^"]+)"/)[1].split(/\s+/).map(Number);

/** Height that keeps the source's proportions at [width]. */
function heightFor(key, width) {
  const [, , w, h] = viewBox(source(key));
  return Math.round((width * h) / w);
}

/**
 * RGBA pixels of a `width` x `height` canvas with the source drawn into `box`
 * (default: the whole canvas). Only the size attributes of a throwaway copy are
 * set; the geometry is the manual's.
 */
async function pixels(key, width, height, box = [0, 0, width, height]) {
  const [x, y, w, h] = box;
  const sized = source(key).replace(/<svg\b[^>]*>/, (tag) =>
    tag
      .replace(/\s(width|height)="[^"]*"/g, "")
      .replace("<svg", `<svg width="${w}" height="${h}"`),
  );
  const expression = `(async () => {
    const image = new Image();
    image.src = "data:image/svg+xml;base64,${Buffer.from(sized).toString("base64")}";
    await image.decode();
    const canvas = document.createElement("canvas");
    canvas.width = ${width};
    canvas.height = ${height};
    const g = canvas.getContext("2d", { willReadFrequently: true });
    g.drawImage(image, ${x}, ${y}, ${w}, ${h});
    const data = g.getImageData(0, 0, ${width}, ${height}).data;
    let binary = "";
    for (let i = 0; i < data.length; i += 32768) {
      binary += String.fromCharCode.apply(null, data.subarray(i, i + 32768));
    }
    return btoa(binary);
  })()`;
  const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) throw new Error(`${key}: ${r.exceptionDetails.text}`);
  return Buffer.from(r.result.value, "base64");
}

function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]);
  const out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length, 0);
  body.copy(out, 4);
  out.writeUInt32BE(crc32(body), body.length + 4);
  return out;
}

/** A PNG; with `opaque` it has no alpha channel (App Store and Play icons). */
function png(rgba, width, height, opaque = false) {
  const channels = opaque ? 3 : 4;
  const rows = Buffer.alloc(height * (1 + width * channels));
  for (let y = 0; y < height; y++) {
    const row = y * (1 + width * channels) + 1;
    for (let x = 0; x < width; x++) {
      const from = (y * width + x) * 4;
      if (opaque && rgba[from + 3] !== 255) throw new Error("Transparent pixel in an opaque icon");
      rgba.copy(rows, row + x * channels, from, from + channels);
    }
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header.set([8, opaque ? 2 : 6, 0, 0, 0], 8);
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header),
    chunk("IDAT", deflateSync(rows, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

async function raster(path, key, width, { height, opaque, box } = {}) {
  const h = height ?? heightFor(key, width);
  write(path, png(await pixels(key, width, h, box), width, h, opaque));
}

const svgKey = (group, name) => `assets/brand/svg/${group}/${name}.svg`;
const modes = ["light", "dark", "black", "white"];

// Logo exports (the manual's technical export table).
for (const mode of modes) {
  for (const size of [512, 1024, 2048]) {
    const name = `thanawia_symbol_${mode}`;
    await raster(`${exportsDir}/png/symbol/${name}_${size}.png`, svgKey("symbol", name), size);
  }
  for (const size of [48, 96]) {
    const name = `thanawia_symbol_small_${mode}`;
    await raster(`${exportsDir}/png/symbol/${name}_${size}.png`, svgKey("symbol", name), size);
  }
  for (const lang of ["en", "ar"]) {
    for (const layout of ["horizontal", "vertical"]) {
      const name = `thanawia_logo_${layout}_${lang}_${mode}`;
      await raster(`${exportsDir}/png/logo/${name}_2048.png`, svgKey("logo", name), 2048);
    }
    const name = `thanawia_wordmark_${lang}_${mode}`;
    await raster(`${exportsDir}/png/wordmark/${name}_2048.png`, svgKey("wordmark", name), 2048);
  }
}

const launcher = (n) => `assets/brand/launcher/${n}.svg`;
const splash = (n) => `assets/brand/splash/${n}.svg`;
const square = (n) => ({ height: n });

await raster(`${exportsDir}/png/launcher/ios_app_icon_1024.png`, launcher("ios_app_icon_1024"), 1024, { height: 1024, opaque: true });
await raster(`${exportsDir}/png/launcher/play_store_icon_512.png`, launcher("play_store_icon_512"), 512, { height: 512, opaque: true });
await raster(`${exportsDir}/png/launcher/android_adaptive_foreground_432.png`, launcher("android_adaptive_foreground"), 432, square(432));
await raster(`${exportsDir}/png/launcher/android_adaptive_background_432.png`, launcher("android_adaptive_background"), 432, square(432));
await raster(`${exportsDir}/png/launcher/android_monochrome_432.png`, launcher("android_monochrome"), 432, square(432));
await raster(`${exportsDir}/png/splash/splash_logo_480w.png`, splash("splash_logo"), 480);
await raster(`${exportsDir}/png/splash/android12_splash_icon_1152.png`, splash("android12_splash_icon"), 1152, square(1152));
await raster(`${exportsDir}/png/splash/splash_branding_wordmark_800w.png`, splash("splash_branding_wordmark"), 800);

// ---------------------------------------------------------------- Android

const res = "android/app/src/main/res";
const densities = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
for (const [density, scale] of Object.entries(densities)) {
  const dp = (n) => Math.round(n * scale);
  await raster(`${res}/mipmap-${density}/ic_launcher.png`, launcher("android_legacy_icon_512"), dp(48), square(dp(48)));
  await raster(`${res}/drawable-${density}/ic_launcher_foreground.png`, launcher("android_adaptive_foreground"), dp(108), square(dp(108)));
  await raster(`${res}/drawable-${density}/ic_launcher_monochrome.png`, launcher("android_monochrome"), dp(108), square(dp(108)));
  // Splash: the logo 120 dp wide, the wordmark 200 dp wide.
  await raster(`${res}/drawable-${density}/splash_logo.png`, splash("splash_logo"), dp(120));
  await raster(`${res}/drawable-${density}/splash_wordmark.png`, splash("splash_branding_wordmark"), dp(200));
  // Android 12+: a 288 dp icon, and a 200 x 80 dp branding image (the system
  // stretches other proportions, so the wordmark sits in a padded canvas).
  await raster(`${res}/drawable-${density}/splash_icon_v31.png`, splash("android12_splash_icon"), dp(288), square(dp(288)));
  const mark = heightFor(splash("splash_branding_wordmark"), dp(160));
  await raster(`${res}/drawable-${density}/splash_branding_v31.png`, splash("splash_branding_wordmark"), dp(200), {
    height: dp(80),
    box: [dp(20), Math.round((dp(80) - mark) / 2), dp(160), mark],
  });
}

// ---------------------------------------------------------------- iOS

const ios = "ios/Runner/Assets.xcassets";
const iconSet = JSON.parse(readFileSync(join(root, `${ios}/AppIcon.appiconset/Contents.json`), "utf8"));
for (const image of iconSet.images) {
  const size = Math.round(parseFloat(image.size) * parseInt(image.scale, 10));
  await raster(`${ios}/AppIcon.appiconset/${image.filename}`, launcher("ios_app_icon_1024"), size, { height: size, opaque: true });
}
for (const [suffix, scale] of [["", 1], ["@2x", 2], ["@3x", 3]]) {
  await raster(`${ios}/LaunchImage.imageset/LaunchImage${suffix}.png`, splash("splash_logo"), 120 * scale);
  await raster(`${ios}/LaunchBranding.imageset/LaunchBranding${suffix}.png`, splash("splash_branding_wordmark"), 160 * scale);
}
write(
  `${ios}/LaunchBranding.imageset/Contents.json`,
  JSON.stringify(
    {
      images: ["", "@2x", "@3x"].map((s, i) => ({ idiom: "universal", filename: `LaunchBranding${s}.png`, scale: `${i + 1}x` })),
      info: { version: 1, author: "xcode" },
    },
    null,
    2,
  ) + "\n",
);

// ---------------------------------------------------------------- web

/** An .ico holding PNG images (supported by every current browser). */
async function ico(sizes) {
  const images = [];
  for (const size of sizes) images.push(png(await pixels("web/favicon.svg", size, size), size, size));
  const header = Buffer.alloc(6 + 16 * sizes.length);
  header.writeUInt16LE(1, 2);
  header.writeUInt16LE(sizes.length, 4);
  let offset = header.length;
  sizes.forEach((size, i) => {
    const at = 6 + 16 * i;
    header.set([size, size, 0, 0], at);
    header.writeUInt16LE(1, at + 4);
    header.writeUInt16LE(32, at + 6);
    header.writeUInt32LE(images[i].length, at + 8);
    header.writeUInt32LE(offset, at + 12);
    offset += images[i].length;
  });
  return Buffer.concat([header, ...images]);
}

const favicon = await ico([16, 32, 48]);
for (const target of [`${exportsDir}/web`, ...["center", "teacher", "admin"].map((a) => `apps/${a}_dashboard/web`)]) {
  write(`${target}/favicon.svg`, source("web/favicon.svg"));
  write(`${target}/favicon.ico`, favicon);
  await raster(`${target}/favicon.png`, "web/favicon.svg", 48, square(48));
  await raster(`${target}/icons/apple-touch-icon.png`, launcher("ios_app_icon_1024"), 180, { height: 180, opaque: true });
  for (const size of [192, 512]) {
    await raster(`${target}/icons/Icon-${size}.png`, "web/icons/icon_512.svg", size, square(size));
    await raster(`${target}/icons/Icon-maskable-${size}.png`, "web/icons/maskable_icon_512.svg", size, square(size));
  }
}

ws.close();
child.kill();
await new Promise((ok) => child.once("exit", ok));
try {
  rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 });
} catch {
  // The browser may still hold a lock; the folder is in the temp directory.
}

// ---------------------------------------------------------------- tokens

const typeScale = {
  display: [32, 40, 600],
  headline: [24, 32, 600],
  title: [18, 26, 600],
  body: [16, 24, 400],
  bodySmall: [14, 20, 400],
  label: [13, 18, 500],
  caption: [12, 16, 400],
};

write(
  `${exportsDir}/design-tokens/thanawia_tokens.json`,
  JSON.stringify(
    {
      version: "1.0",
      source: manualPath,
      ...TK,
      type: {
        latin: "Lexend",
        arabic: "Readex Pro",
        scale: Object.fromEntries(Object.entries(typeScale).map(([k, [size, line, weight]]) => [k, { size, line, weight }])),
      },
    },
    null,
    2,
  ) + "\n",
);

const dartColor = (hex) => `Color(0xFF${hex.slice(1).toUpperCase()})`;
const camel = (name) => name.replace(/\.(\w)/g, (_, c) => c.toUpperCase());
const names = TK.semantic.map((t) => camel(t.name));
const roles = (mode) => TK.semantic.map((t) => `    ${camel(t.name)}: ${dartColor(t[mode])},`).join("\n");

write(
  "packages/thanawia_brand/lib/src/thanawia_colors.dart",
  `// GENERATED by tool/brand/generate_brand_assets.mjs from the approved identity
// manual (Brand Identity V1.0). Do not edit.
import 'dart:ui';

/// The six brand colors.
abstract final class ThanawiaPalette {
${Object.entries(TK.palette).map(([k, v]) => `  static const Color ${k} = ${dartColor(v)};`).join("\n")}
}

/// The tonal scales behind the semantic tokens.
abstract final class ThanawiaScales {
${Object.entries(TK.scales)
  .map(([scale, steps]) => Object.entries(steps).map(([step, v]) => `  static const Color ${scale}${step} = ${dartColor(v)};`).join("\n"))
  .join("\n")}
}

/// The semantic color tokens, one set per theme.
final class ThanawiaColors {
  const ThanawiaColors._({
${names.map((n) => `    required this.${n},`).join("\n")}
  });

  static const ThanawiaColors light = ThanawiaColors._(
${roles("light")}
  );

  static const ThanawiaColors dark = ThanawiaColors._(
${roles("dark")}
  );

${TK.semantic.map((t) => `  /// ${t.use}.\n  final Color ${camel(t.name)};`).join("\n\n")}

  /// Every token by its name in the manual.
  Map<String, Color> get byName => {
${TK.semantic.map((t) => `    '${t.name}': ${camel(t.name)},`).join("\n")}
  };
}
`,
);

write(
  `${exportsDir}/manifest.json`,
  JSON.stringify(
    {
      source: manualPath,
      sourceSha256: createHash("sha256").update(manual).digest("hex"),
      files: Object.fromEntries([...written].sort(([a], [b]) => (a < b ? -1 : 1))),
    },
    null,
    2,
  ) + "\n",
);
console.log(`${written.size} files written`);
