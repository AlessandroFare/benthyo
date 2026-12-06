// One brand icon for every Benthyo surface.
//
// Source of truth: apps/mobile/assets/brand/icon-1024.png — the same file the
// mobile app icon, splash, login and app bar use. This script derives every
// other size and copies it to the landing and the dashboard, so the platforms
// cannot drift apart again.
//
//   node etl/scripts/gen-brand-assets.mjs   (from the repo root; sharp lives in etl)

import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const root = 'C:/Users/alefare/scuba/oceanlog';
const source = path.join(root, 'apps/mobile/assets/brand/icon-1024.png');

/** [path relative to the repo, size in px] */
const targets = [
  // Flutter web: favicon and PWA icons (were the Flutter template logo).
  ['apps/mobile/web/favicon.png', 48],
  ['apps/mobile/web/icons/Icon-192.png', 192],
  ['apps/mobile/web/icons/Icon-512.png', 512],
  ['apps/mobile/web/icons/Icon-maskable-192.png', 192],
  ['apps/mobile/web/icons/Icon-maskable-512.png', 512],
  // Landing: the mark in the nav/footer, the tab icon and the iOS tile.
  ['apps/landing/assets/icon.png', 512],
  ['apps/landing/assets/favicon.png', 48],
  ['apps/landing/assets/apple-touch-icon.png', 180],
  // Dashboard: the login/embed mark and the browser/PWA icons.
  ['apps/dashboard/public/icon.png', 512],
  ['apps/dashboard/public/favicon-16.png', 16],
  ['apps/dashboard/public/favicon-32.png', 32],
  ['apps/dashboard/public/apple-touch-icon.png', 180],
  ['apps/dashboard/public/icon-512.png', 512],
];

for (const [rel, size] of targets) {
  const file = path.join(root, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  await sharp(source)
    .resize(size, size, { fit: 'cover' })
    .png({ compressionLevel: 9 })
    .toFile(file);
  console.log(`wrote ${rel} (${size}x${size})`);
}

fs.statSync(source);