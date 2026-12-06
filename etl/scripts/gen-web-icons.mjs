// Regenerate the web app's icon files from the one brand asset, so the PWA
// icons stop showing the Flutter template logo.
//
//   node etl/scripts/gen-web-icons.mjs   (from the repo root, sharp lives here)
//
// The source of truth is apps/mobile/assets/brand/icon-1024.png, the same file
// flutter_launcher_icons uses for the native apps and that login/app bar show.

import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const root = 'C:/Users/alefare/scuba/oceanlog';
const source = path.join(root, 'apps/mobile/assets/brand/icon-1024.png');
const web = path.join(root, 'apps/mobile/web');

const targets = [
  [path.join(web, 'favicon.png'), 48],
  [path.join(web, 'icons/Icon-192.png'), 192],
  [path.join(web, 'icons/Icon-512.png'), 512],
  [path.join(web, 'icons/Icon-maskable-192.png'), 192],
  [path.join(web, 'icons/Icon-maskable-512.png'), 512],
];

for (const [file, size] of targets) {
  await sharp(source).resize(size, size, { fit: 'cover' }).png({ compressionLevel: 9 }).toFile(file);
  console.log(`wrote ${path.relative(root, file)} (${size}x${size})`);
}

fs.statSync(source);
