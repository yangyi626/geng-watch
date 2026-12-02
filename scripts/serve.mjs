/** Dependency-free local server. Works before npm install. */
import http from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root = fileURLToPath(new URL('../', import.meta.url));
const args = process.argv.slice(2);
const option = (key, fallback) => { const i = args.indexOf(key); return i >= 0 && args[i + 1] ? args[i + 1] : fallback; };
const port = Number(option('--port', process.env.PORT || 5173));
const host = option('--host', process.env.HOST || '0.0.0.0');
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml', '.txt': 'text/plain; charset=utf-8', '.md': 'text/plain; charset=utf-8' };
const server = http.createServer(async (req, res) => {
  try {
    let route = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
    if (route === '/') route = '/index.html';
    const file = path.resolve(root, '.' + route);
    const rel = path.relative(root, file);
    if (rel.startsWith('..') || path.isAbsolute(rel) || /(^|\/)\./.test(route) || route.includes('node_modules')) {
      res.writeHead(403); res.end('Forbidden'); return;
    }
    const info = await stat(file);
    if (!info.isFile()) { res.writeHead(404); res.end('Not found'); return; }
    res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
    res.end(await readFile(file));
  } catch { res.writeHead(404); res.end('Not found'); }
});
server.on('error', (error) => { console.error(`Cannot start: ${error.message}`); process.exitCode = 1; });
server.listen(port, host, () => console.log(`更 / The Night Watch — http://localhost:${port}`));
