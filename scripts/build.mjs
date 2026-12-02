/** Build an entirely offline, double-clickable edition with no network requests. */
import { build, transform } from 'esbuild';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
const root = fileURLToPath(new URL('../', import.meta.url));
const result = await build({
  absWorkingDir: root, entryPoints: ['src/main.js'], bundle: true,
  write: false, format: 'iife', target: ['es2020'], minify: true,
  legalComments: 'inline', charset: 'utf8'
});
const source = await readFile(path.join(root, 'index.html'), 'utf8');
const css = (await transform(await readFile(path.join(root, 'src/style.css'), 'utf8'), { loader: 'css', minify: true })).code;
const js = result.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');
const licenses = `PROJECT LICENSE\n${await readFile(path.join(root, 'LICENSE'), 'utf8')}\nTHREE.JS LICENSE\n${await readFile(path.join(root, 'vendor/THREE-LICENSE.txt'), 'utf8')}`.replace(/-->/g, '-- >');
const html = source
  // Function replacements preserve literal $&, $` and $' in minified JavaScript.
  .replace('<head>', () => `<head>\n<!--\n${licenses}\n-->`)
  .replace('<link rel="stylesheet" href="./src/style.css">', () => `<style>${css}</style>`)
  .replace('<script type="module" src="./src/main.js"></script>', () => `<script>${js}</script>`);
await mkdir(path.join(root, 'dist'), { recursive: true });
await writeFile(path.join(root, 'dist/index.html'), html);
await writeFile(path.join(root, 'Play.html'), html);
console.log(`Built dist/index.html and Play.html (${(Buffer.byteLength(html) / 1024).toFixed(0)} KiB each). Offline ready.`);
