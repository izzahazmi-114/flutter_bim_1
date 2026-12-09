#!/usr/bin/env python3
"""Build a versioned PWA for a Hugging Face Static Space or GitHub Pages.

  python3 tool/build_pwa.py                          # build/huggingface (served at /)
  python3 tool/build_pwa.py --target github-pages    # build/github-pages (served at /flutter_bim_1/)
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--skip-build', action='store_true', help='Package an existing fresh build/web.')
    parser.add_argument('--target', choices=('huggingface', 'github-pages'), default='huggingface',
                        help='Where the build will be hosted (default: huggingface).')
    parser.add_argument('--base-href', help='Path the app is served from. Defaults to / for '
                        'huggingface and /<repo name>/ for github-pages.')
    args = parser.parse_args()
    pages = args.target == 'github-pages'
    base_href = args.base_href or (f'/{ROOT.name}/' if pages else '/')
    if not (base_href.startswith('/') and base_href.endswith('/')):
        parser.error('--base-href must start and end with /')
    if not args.skip_build:
        subprocess.run(['flutter', 'build', 'web', '--release', '--no-web-resources-cdn',
                        '--base-href', base_href], cwd=ROOT, check=True)
    source = ROOT / 'build/web'
    if not (source / 'main.dart.js').is_file():
        parser.error('No web release found. Run without --skip-build first.')
    output = ROOT / 'build' / args.target
    if output.exists():
        shutil.rmtree(output)
    shutil.copytree(source, output)
    # A custom bootstrap owns registration; Flutter's legacy worker is unused.
    for name in ('flutter_service_worker.js', 'bimo-sw.js'):
        (output / name).unlink(missing_ok=True)
    for path in list(output.rglob('*.map')) + list(output.rglob('*.symbols')):
        path.unlink()
    files = sorted(p for p in output.rglob('*') if p.is_file())
    digest = hashlib.sha256()
    digest.update(Path(__file__).read_bytes())
    digest.update((ROOT / 'tool/pwa_service_worker.js').read_bytes())
    for path in files:
        digest.update(path.relative_to(output).as_posix().encode())
        digest.update(path.read_bytes())
    release = digest.hexdigest()[:20]
    script = output / 'pwa.js'
    script.write_text(script.read_text().replace('__BIMO_RELEASE__', release))
    resources = [p.relative_to(output).as_posix() for p in files]
    # Precache the app code, fonts and local rendering engine. Dictionary
    # images/audio are cached when used; native ML models aren't needed on web.
    def shell(path):
        return ('/' not in path or path.endswith(('.ttf', '.otf', '.woff', '.woff2')) or path.startswith(('icons/', 'canvaskit/',
                'assets/fonts/', 'assets/packages/cupertino_icons/')) or
                path in ('assets/AssetManifest.bin', 'assets/AssetManifest.bin.json',
                         'assets/AssetManifest.json', 'assets/FontManifest.json'))
    worker = (ROOT / 'tool/pwa_service_worker.js').read_text()
    worker = worker.replace('__BIMO_RELEASE__', release)
    worker = worker.replace('__BIMO_RESOURCES__', json.dumps(resources))
    worker = worker.replace('__BIMO_SHELL__', json.dumps([p for p in resources if shell(p)]))
    (output / 'bimo-sw.js').write_text(worker)
    if pages:
        # Serve files as-is (no Jekyll processing of folders/underscored names).
        (output / '.nojekyll').write_text('')
        print(f'PWA release {release} (base href {base_href}): {output}')
        print('Deploy this folder to GitHub Pages (the workflow does this on push to main).')
        return
    (output / 'README.md').write_text('''---
title: BIM Sign
emoji: 🤟
colorFrom: green
colorTo: blue
sdk: static
app_file: index.html
pinned: false
---

# BIM Sign
Learn Malaysian Sign Language with Bimo.

Open this Space's direct **hf.space** URL to install it on your home screen.
Camera recognition requires the Android/iOS app. Accounts and cloud features
need an internet connection.
''')
    print(f'PWA release {release}: {output}')
    print('Upload the CONTENTS of this folder to a Hugging Face Static Space.')


if __name__ == '__main__':
    main()
