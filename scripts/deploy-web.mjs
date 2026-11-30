#!/usr/bin/env node
// Build the Flutter web bundle for production and deploy it to Cloudflare Pages.
//
// The Flutter tool copies the engine's own `flutter.js.map` into build/web on
// every build; `--no-source-maps` only stops the Dart-to-JS map, not that one.
// Publishing it hands the engine source to anyone who asks for
// /flutter.js.map, so this script strips every .map after the build, refuses to
// deploy if one survives, then uploads. It exists so the strip cannot be
// forgotten by deploying by hand.
import { readFileSync, existsSync, rmSync, readdirSync, statSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const mobile = join(root, 'apps', 'mobile');

function fromEnv(names) {
  const vars = {};
  const file = join(root, '.env');
  if (existsSync(file)) {
    for (const line of readFileSync(file, 'utf8').split(/\r?\n/)) {
      if (!line.includes('=') || line.trimStart().startsWith('#')) continue;
      const i = line.indexOf('=');
      vars[line.slice(0, i).trim()] = line.slice(i + 1).trim().replace(/^["']|["']$/g, '');
    }
  }
  for (const name of names) {
    const value = process.env[name] ?? vars[name];
    if (value) return value;
  }
  return undefined;
}

const url = fromEnv(['SUPABASE_URL']);
const key = fromEnv(['SUPABASE_PUBLISHABLE_KEY', 'SUPABASE_ANON_KEY']);
if (!url || !key) {
  console.error('deploy-web: SUPABASE_URL and SUPABASE_ANON_KEY must be set in the environment or .env');
  process.exit(1);
}

function run(command) {
  const result = spawnSync(command, { stdio: 'inherit', shell: true, cwd: mobile });
  if (result.status !== 0) process.exit(result.status ?? 1);
}

// FLUTTER lets a machine that does not put the SDK on PATH still deploy.
const flutter = process.env.FLUTTER ?? 'flutter';
run(
  `"${flutter}" build web --release --no-wasm-dry-run --no-source-maps ` +
    `--dart-define=SUPABASE_URL=${url} --dart-define=SUPABASE_PUBLISHABLE_KEY=${key}`,
);

const web = join(mobile, 'build', 'web');
function findMaps(dir) {
  if (!existsSync(dir)) return [];
  const found = [];
  for (const entry of readdirSync(dir)) {
    const path = join(dir, entry);
    if (statSync(path).isDirectory()) found.push(...findMaps(path));
    else if (path.endsWith('.map')) found.push(path);
  }
  return found;
}

const maps = findMaps(web);
for (const map of maps) rmSync(map);
const remaining = findMaps(web);
if (remaining.length) {
  console.error(`deploy-web: refusing to deploy, source maps remain: ${remaining.join(', ')}`);
  process.exit(1);
}
console.log(`deploy-web: build clean (stripped ${maps.length} source map${maps.length === 1 ? '' : 's'})`);

run('npx wrangler pages deploy build/web --project-name=benthyo-app --branch=main');
