/** Copy the exact locked Three.js runtime. Runtime / development never use a CDN. */
import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
const root = fileURLToPath(new URL('../', import.meta.url));
await mkdir(path.join(root, 'vendor'), { recursive: true });
for (const name of ['three.module.js', 'three.core.js']) {
  await copyFile(path.join(root, 'node_modules/three/build', name), path.join(root, 'vendor', name));
}
await copyFile(path.join(root, 'node_modules/three/LICENSE'), path.join(root, 'vendor/THREE-LICENSE.txt'));
const pkg = JSON.parse(await readFile(path.join(root, 'node_modules/three/package.json'), 'utf8'));
await writeFile(path.join(root, 'vendor/version.json'), JSON.stringify({ name: 'three', version: pkg.version, license: 'MIT', source: 'https://github.com/mrdoob/three.js' }, null, 2) + '\n');
console.log(`Vendored Three.js ${pkg.version}.`);
