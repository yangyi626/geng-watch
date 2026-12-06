#!/usr/bin/env python3
"""Package Godot 4.7 exports, exact corresponding source and accessible notices."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil
import subprocess
import zipfile
from source_snapshot import git_source, source_path

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    with path.open('rb') as handle:
        return hashlib.file_digest(handle, 'sha256').hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT.parent / 'deliverables/geng-watch-godot47')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    commit, generated = git_source(ROOT)
    info = json.loads((ROOT / 'data/build_info.json').read_text())
    if info['commit'] != commit or not info['godot'].startswith('4.7.stable.'):
        raise RuntimeError('Export this exact commit with Godot 4.7 before packaging')
    if info.get('generated_import_files') != generated:
        raise RuntimeError('Godot import metadata changed after export; export this exact source again')
    license_manifest = json.loads((ROOT / 'data/asset_licenses.json').read_text())
    common = [ROOT / name for name in ['README.md', 'START_HERE.txt', 'LICENSE', 'NOTICE.md',
              'ASSET_LICENSE.md', 'AUDIO_CREDITS.md', 'MEDIA_CREDITS.md', 'docs/BUILD_GODOT47.md']]
    common += sorted((ROOT / 'LICENSES').glob('*.txt'))
    common += sorted((ROOT / 'data').glob('*.json'))
    common += [ROOT / entry['file'] for entry in license_manifest['assets']
               if entry['file'].endswith('.ogg') and entry['attribution'] != '望秦社 / Geng contributors']
    packages = []
    for platform, executable in [('linux', 'Geng-Watch.x86_64'), ('windows', 'Geng-Watch.exe'),
                                 ('web', 'index.html')]:
        build = ROOT / 'builds' / platform
        if not (build / executable).is_file():
            raise FileNotFoundError(build / executable)
        destination = out / ('更_Godot4.7_' + platform + '.zip')
        prefix = 'Geng-Godot47-' + platform
        entries = {p.relative_to(build).as_posix(): p for p in build.rglob('*') if p.is_file()}
        entries.update({p.relative_to(ROOT).as_posix(): p for p in common})
        with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as package:
            for relative, source in sorted(entries.items()):
                package.write(source, prefix + '/' + relative)
            package.writestr(prefix + '/SOURCE_VERSION.json', json.dumps(info, indent=2) + '\n')
        packages.append(destination)
    source = out / '更_Godot4.7_对应源码.zip'
    subprocess.run(['git', 'archive', '--format=zip', '--prefix=Geng-Godot47-source/',
                    '-o', str(source), commit], cwd=ROOT, check=True)
    with zipfile.ZipFile(source, 'a', zipfile.ZIP_DEFLATED) as package:
        for relative, expected in generated.items():
            path = source_path(ROOT, relative)
            if digest(path) != expected:
                raise RuntimeError('Godot import metadata changed while packaging: ' + relative)
            package.write(path, 'Geng-Godot47-source/' + relative)
        snapshot = {name.removeprefix('Geng-Godot47-source/'):
                    hashlib.sha256(package.read(name)).hexdigest()
                    for name in package.namelist() if not name.endswith('/')}
        package.writestr('Geng-Godot47-source/SOURCE_VERSION.json', json.dumps(info, indent=2) + '\n')
        package.writestr('Geng-Godot47-source/SOURCE_FILES.json', json.dumps(snapshot, indent=2) + '\n')
    packages.append(source)
    for package_path in packages:
        with zipfile.ZipFile(package_path) as package:
            if package.testzip():
                raise RuntimeError('Corrupt archive: ' + package_path.name)
            if any('/.env' in n or '/.local/' in n or '/node_modules/' in n for n in package.namelist()):
                raise RuntimeError('Private or dependency cache included in package')
    result = dict(info, packages=[{'file': p.name, 'bytes': p.stat().st_size, 'sha256': digest(p)}
                                  for p in packages])
    (out / 'SHA256SUMS.txt').write_text(''.join(p['sha256'] + '  ' + p['file'] + '\n'
                                             for p in result['packages']))
    (out / 'release.json').write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
