/** Static release checks; no browser or network required. */
import { readFile, readdir, stat } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import vm from 'node:vm';
const root = fileURLToPath(new URL('../', import.meta.url));
const files = async (dir) => {
  const result = [];
  for (const item of await readdir(path.join(root, dir), { withFileTypes: true })) {
    const rel = path.join(dir, item.name);
    if (item.isDirectory()) result.push(...await files(rel)); else result.push(rel);
  }
  return result;
};
let checked = 0;
for (const file of [...await files('src'), ...await files('scripts'), ...await files('tests')].filter(p => /\.m?js$/.test(p))) {
  const result = spawnSync(process.execPath, ['--check', path.join(root, file)], { encoding: 'utf8' });
  if (result.status) throw new Error(`${file}: ${result.stderr}`);
  checked++;
}
for (const file of ['Play.html', 'dist/index.html', 'package.json', 'package-lock.json', 'README.md', 'LICENSE', 'vendor/three.module.js', 'vendor/three.core.js', 'vendor/THREE-LICENSE.txt', 'docs/ORIGINAL_DESIGN.md', 'docs/IMPLEMENTATION.md', 'docs/ASSETS.md', 'docs/AI_USAGE.md', 'docs/TEST_REPORT.md', 'start-game.bat', 'start-server.bat', 'start-server.sh']) {
  if (!(await stat(path.join(root, file))).isFile()) throw new Error(`Missing release file: ${file}`);
}
const release = await readFile(path.join(root, 'Play.html'), 'utf8');
const dist = await readFile(path.join(root, 'dist/index.html'), 'utf8');
if (release !== dist) throw new Error('Offline edition and dist output differ. Run npm run build.');
if (/<script[^>]*\bsrc\s*=|<link[^>]*rel=["']stylesheet["']/i.test(release)) throw new Error('Offline edition must inline all runtime code and CSS.');
if (/\b(?:src|href)=["']https?:\/\//i.test(release.replace(/<a\b[^>]*>/gi, ''))) throw new Error('Unexpected external runtime asset.');
const scripts = [...release.matchAll(/<script>([\s\S]*?)<\/script>/gi)];
if (scripts.length !== 1) throw new Error('Expected exactly one compiled offline runtime.');
new vm.Script(scripts[0][1], { filename: 'Play.html:inline.js' });
const vendor = JSON.parse(await readFile(path.join(root, 'vendor/version.json'), 'utf8'));
const pkg = JSON.parse(await readFile(path.join(root, 'package.json'), 'utf8'));
if (vendor.version !== pkg.devDependencies.three) throw new Error('Vendored Three.js and locked manifest disagree.');
console.log(`Syntax checked ${checked} application/script/test files.`);
console.log(`Offline HTML verified: ${(Buffer.byteLength(release) / 1024).toFixed(0)} KiB, inline JS/CSS, no remote runtime assets.`);
console.log(`Three.js ${vendor.version}; required source, licenses and documents present.`);
console.log(`Play.html SHA-256: ${createHash('sha256').update(release).digest('hex')}`);
