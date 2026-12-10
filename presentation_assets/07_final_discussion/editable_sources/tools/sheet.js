// usage: node sheet.js <dir> <outprefix> -> 2x2 contact sheets (for review only)
const sharp = require('sharp'); const fs = require('fs'); const path = require('path');
(async () => {
  const dir = process.argv[2], out = process.argv[3];
  const files = fs.readdirSync(dir).filter(f => f.endsWith('.png')).sort();
  for (let i = 0; i < files.length; i += 4) {
    const parts = await Promise.all(files.slice(i, i + 4).map(async (f, k) => ({ input: await sharp(path.join(dir, f)).resize(960, 540).toBuffer(), left: (k % 2) * 960, top: Math.floor(k / 2) * 540 })));
    await sharp({ create: { width: 1920, height: 1080, channels: 3, background: '#888' } }).composite(parts).png().toFile(`${out}_${String(i / 4 + 1).padStart(2, '0')}.png`);
  }
})();
