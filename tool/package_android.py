#!/usr/bin/env python3
"""Package an already-built Android release as a Hugging Face download page."""
import hashlib
import html
import json
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
apk = ROOT / 'build/app/outputs/flutter-apk/app-release.apk'
if not apk.is_file():
    raise SystemExit('Run flutter build apk --release first.')
version = re.search(r'^version:\s*(\S+)', (ROOT / 'pubspec.yaml').read_text(), re.M).group(1)
name, code = version.split('+')
output = ROOT / 'build/android-download'
output.mkdir(parents=True, exist_ok=True)
(output / 'downloads').mkdir(exist_ok=True)
shutil.copy2(apk, output / 'downloads/bim-sign.apk')
for path in (ROOT / 'distribution/android').iterdir():
    if path.is_file():
        shutil.copy2(path, output / path.name)
shutil.copy2(ROOT / 'web/icons/Icon-192.png', output / 'bimo.png')
sha = hashlib.sha256(apk.read_bytes()).hexdigest()
size = apk.stat().st_size / (1024 * 1024)
url = 'https://huggingface.co/spaces/izzah114/bim-sign/resolve/main/downloads/bim-sign.apk?download=true'
(output / 'downloads/bim-sign.apk.sha256').write_text(f'{sha}  bim-sign.apk\n')
(output / 'release.json').write_text(json.dumps(dict(version=name, build=int(code), sha256=sha, bytes=apk.stat().st_size, url=url), indent=2)+'\n')
page = '''<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#0f766e">
<meta name="description" content="Download BIM Sign for Android. Learn Malaysian Sign Language with camera recognition, lessons and Bimo.">
<title>Download BIM Sign for Android</title><link rel="icon" href="bimo.png">
<style>
*{box-sizing:border-box}body{margin:0;background:#f0fdfa;color:#173d38;font:17px/1.65 system-ui,sans-serif}
main{max-width:640px;margin:auto;padding:40px 22px 48px}header{text-align:center}img{width:108px;height:108px;border-radius:26px}
.tag{font-size:13px;text-transform:uppercase;letter-spacing:.15em;font-weight:750;color:#0f766e}h1{font-size:clamp(30px,8vw,44px);line-height:1.15;margin:14px 0}
p{margin:14px 0}.download{display:block;background:#0f766e;color:white;text-decoration:none;border-radius:16px;padding:17px 18px;margin:24px 0 10px;font-weight:750;font-size:19px}
a:focus-visible{outline:3px solid #f59e0b;outline-offset:4px}.meta{font-size:14px;color:#496a64}
section{background:white;border:1px solid #cde5de;border-radius:22px;padding:22px;margin-top:28px}h2{font-size:21px;margin:0 0 12px}ol{padding-left:24px}li{padding:5px 0}
.note{font-size:14px}code{overflow-wrap:anywhere;font-size:12px}details{margin-top:24px}summary{cursor:pointer}footer{text-align:center;font-size:13px;margin-top:30px;color:#496a64}
</style></head><body><main>
<header><img src="bimo.png" alt="Bimo mascot"><p class="tag">BIM Sign · Android app</p>
<h1>Learn signs.<br>Bring Bimo along.</h1>
<p>Practise Malaysian Sign Language with camera recognition, explore lessons and personalise your Bimo.</p>
<a class="download" href="__URL__" target="_blank" rel="noopener">Download Android APK ↓</a>
<p class="meta">Version __VERSION__ · __SIZE__ MB · Android 7.0 or newer</p>
<p class="note">For Android phones and tablets. This APK cannot be installed on iPhone.</p></header>
<section><h2>Install in three steps</h2><ol>
<li>Tap <strong>Download Android APK</strong> and wait for the download to finish.</li>
<li>Open <strong>bim-sign.apk</strong> from your browser's downloads or the Files app.</li>
<li>If Android asks, allow this browser or Files app to <strong>install unknown apps</strong>, then tap <strong>Install</strong>.</li>
</ol><p class="note">Once installed, open BIM Sign from your app drawer. Allow camera access when you want to practise signs.</p></section>
<section><h2>Getting updates</h2><p>Return to this link for new releases. Download and install the newer APK over your existing app to keep your progress.</p>
<p class="note">Already have a development build? Its signature differs from this public release. Sync your account before removing a development build. Don't uninstall this public version for routine updates.</p></section>
<details><summary>Download details</summary><p>Build __BUILD__ · SHA-256</p><code>__SHA__</code></details>
<footer>BIM Sign · Malaysian Sign Language</footer>
</main>
<script>
// Retire the old web-app worker for returning visitors. It only clears the
// old static caches; account storage and learning progress are left untouched.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(regs => {
    for (const reg of regs) {
      if (reg.scope === new URL('./', location.href).href) reg.update().catch(() => {});
    }
  });
}
</script></body></html>
'''
for token, value in {'__URL__': url, '__VERSION__': name, '__SIZE__': f'{size:.1f}', '__BUILD__': code, '__SHA__': sha}.items():
    page = page.replace(token, html.escape(value))
(output / 'index.html').write_text(page)
print(f'Android download package: {output}')
print(f'Version {version}, {size:.1f} MB, SHA-256 {sha}')
