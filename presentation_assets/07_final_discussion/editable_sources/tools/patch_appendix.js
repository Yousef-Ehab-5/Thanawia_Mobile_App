// One-off readability patch applied to build_appendix.js (kept for traceability).
const fs = require('fs');
const file = require('path').join(__dirname, '..', 'build_appendix.js');
let s = fs.readFileSync(file, 'utf8');
const NL = '\\n'; // the two characters backslash + n, as they appear in the source
function rep(a, b) { if (!s.includes(a)) throw new Error('missing: ' + a.slice(0, 70)); s = s.replace(a, b); }
rep("x: 8.8 + col * 2.3, y: 1.6 + row * 0.55, w: 2.3,", "x: 8.5 + col * 2.4, y: 1.6 + row * 0.55, w: 2.4,");
rep("'├─ apps/                 center_dashboard · teacher_dashboard · admin_dashboard (Flutter Web)',", "'├─ apps/                 center · teacher · admin dashboards (Flutter Web)',");
rep("'├─ supabase/             migrations (55 files) · tests (36 SQL) · local-postgres',", "'├─ supabase/             55 migrations · 36 SQL test files · local-postgres',");
rep("'│                        checks · seed · dev · production · proposed',", "'│                        checks · seed · dev · production',");
rep("'├─ test/                 131 test files (core data display features journeys …)',", "'├─ test/                 131 test files at the root (core, data, features …)',");
rep("].join('" + NL + "'), 0.7, 1.8, 7.4, 4.6, 10);", "].join('" + NL + "'), 0.7, 1.8, 7.4, 4.6, 11);");
rep("].join('" + NL + "'), 0.7, 1.85, 6.3, 4.4, 10);", "].join('" + NL + "'), 0.7, 1.85, 6.3, 4.4, 11);");
rep("const hs = [0.85, 0.85, 0.85, 0.85, 1.05];", "const ys = [0, 0.93, 1.86, 3.0, 3.93];");
rep("y = 1.8 + [0, 0.95, 1.9, 2.85, 3.8][row];", "y = 1.8 + ys[row];");
rep("row === 2 && col === 0 ? 0.85 : 0.85,", "row === 2 && col === 0 ? 1.05 : 0.85,");
rep("T(s, 'return_registration_for_correction: stays pending with a message; the student edits (new version)', { x: 0.7, y: 3.95, w: 3.0, h: 0.8, size: 9.5, color: C.periDeep, line: 1.0 });",
    "T(s, 'Correction loop: return_registration_for_correction keeps it pending with a message; the student edits (new version).', { x: 0.7, y: 2.15, w: 2.2, h: 1.0, size: 9.5, color: C.periDeep, line: 1.0 });");
rep("].join('" + NL + "'), 8.2, 1.85, 4.6, 2.5, 8.5);", "].join('" + NL + "'), 8.2, 1.85, 4.6, 2.5, 9);");
rep("].join('" + NL + "'), 0.7, 1.85, 6.6, 4.5, 9.5);", "].join('" + NL + "'), 0.7, 1.85, 6.6, 4.5, 11);");
rep("].join('" + NL + "'), 0.7, 1.85, 5.8, 3.4, 10);", "].join('" + NL + "'), 0.7, 1.85, 5.8, 3.4, 11.5);");
rep("size: j === 0 ? 12 : 10.5,", "size: j === 0 ? 13 : 11.5,");
s = s.replace(/\{ bs: 10\.5 \}\);\n    box\(s, 4\.8, 1\.85/, "{ bs: 12 });\n    box(s, 4.8, 1.85");
rep("a git-ignored key.properties.', { bs: 10 });", "a git-ignored key.properties.', { bs: 12 });");
rep("refuses every development switch.', { bs: 10 });", "refuses every development switch.', { bs: 12 });");
rep("55 is local only.', { bs: 10 });", "55 is local only.', { bs: 12 });");
rep("prune signals daily.', { bs: 10.5 });", "prune signals daily.', { bs: 12 });");
rep("platform flag that has no setter.', { bs: 10, line: C.amber });", "platform flag that has no setter.', { bs: 12, line: C.amber });");
rep("bullets(s, g[1], x, 2.3, 3.8, 11, 0.5);", "bullets(s, g[1], x, 2.35, 3.8, 13, 0.62);");
fs.writeFileSync(file, s);
console.log('patched');
