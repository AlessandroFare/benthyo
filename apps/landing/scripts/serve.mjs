// Local preview with the same rewrites as _redirects, so the catalogue routes
// can be opened in a browser before deploying. Not part of dist/.
//
//   node scripts/serve.mjs [port]      default 8788
//
// Cloudflare does directory -> index.html and the _redirects rewrites; python's
// http.server does neither, which is why this exists.
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
const root = path.join(here, '..', 'dist');
const port = Number(process.argv[2] || 8788);

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg', '.png': 'image/png',
  '.txt': 'text/plain; charset=utf-8', '.ico': 'image/x-icon', '.woff2': 'font/woff2',
};

// path -> file, mirroring _redirects (order matters, first match wins).
const REWRITES = [
  [/^\/explore/, 'explore.html'],
  [/^\/dive-sites/, 'dive-sites.html'],
  [/^\/centres/, 'centres.html'],
  [/^\/pages/, 'centres.html'],
  [/^\/species/, 'species.html'],
];

function resolve(urlPath) {
  const clean = decodeURIComponent(urlPath.split('?')[0]);
  let file = path.join(root, clean);
  if (fs.existsSync(file) && fs.statSync(file).isDirectory()) file = path.join(file, 'index.html');
  if (fs.existsSync(file) && fs.statSync(file).isFile()) return file;
  // Cloudflare Pages serves /support from support.html; mirror that.
  if (fs.existsSync(file + '.html')) return file + '.html';
  for (const [re, target] of REWRITES) {
    if (re.test(clean)) return path.join(root, target);
  }
  return null;
}

http.createServer((req, res) => {
  const file = resolve(req.url);
  if (!file || !fs.existsSync(file)) {
    res.writeHead(404, { 'content-type': 'text/plain' });
    res.end('404 ' + req.url);
    return;
  }
  res.writeHead(200, {
    'content-type': TYPES[path.extname(file)] || 'application/octet-stream',
    'cache-control': 'no-store',
  });
  fs.createReadStream(file).pipe(res);
}).listen(port, () => console.log(`preview on http://localhost:${port}`));
