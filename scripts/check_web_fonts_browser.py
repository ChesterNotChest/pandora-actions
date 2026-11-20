"""Real CanvasKit cold/lazy/warm-cache acceptance; requires playwright + Chrome.

Builds a separate release probe with the same theme and generated font assets.
Also captures the actual product login. Does not claim final-image acceptance.
"""
from __future__ import annotations

import argparse
from functools import partial
import hashlib
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import subprocess
import threading

from fontTools.ttLib import TTFont
from playwright.sync_api import sync_playwright

import prepare_web_fonts as fonts


class Handler(SimpleHTTPRequestHandler):
    transfers = []

    def log_message(self, *_):
        pass

    def do_GET(self):
        path = Path(self.translate_path(self.path))
        if path.is_file():
            body = path.read_bytes()
            etag = '"' + hashlib.sha256(body).hexdigest() + '"'
            unchanged = self.headers.get('If-None-Match') == etag
            self.send_response(304 if unchanged else 200)
            self.send_header('Cache-Control', 'public, max-age=31536000, immutable'
                             if '/fonts/web-' in self.path else 'no-cache')
            self.send_header('ETag', etag)
            self.send_header('Content-Type', self.guess_type(str(path)))
            self.send_header('Content-Length', str(0 if unchanged else len(body)))
            self.end_headers()
            self.transfers.append((self.path, 0 if unchanged else len(body)))
            if not unchanged:
                self.wfile.write(body)
        else:
            super().do_GET()


class ProductHandler(Handler):
    def translate_path(self, path):
        if path.startswith('/admins/'):
            path = '/' + path.removeprefix('/admins/')
        return super().translate_path(path)


class ReferenceHandler(Handler):
    reference_font = None

    def translate_path(self, path):
        if path.startswith('/reference-fonts/') and path.endswith('.woff2'):
            return str(self.reference_font)
        return super().translate_path(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--web-dir', type=Path, required=True)
    parser.add_argument('--chrome', type=Path)
    parser.add_argument('--skip-build', action='store_true', help='Use a freshly built, unprocessed build/font-probe')
    args = parser.parse_args()
    flutter = Path(shutil.which('flutter')).resolve()
    sdk = flutter.parent.parent
    product = args.web_dir.resolve()
    fonts.verify(product, sdk)
    client = fonts.ROOT / 'pandora_actions'
    probe = client / 'build/font-probe'
    out = fonts.ROOT / '.cache/web-font-acceptance'
    out.mkdir(parents=True, exist_ok=True)
    if not args.skip_build:
        subprocess.run([str(flutter), 'build', 'web', '--release', '--no-pub', '--no-wasm-dry-run',
                        '--no-web-resources-cdn', '--base-href=/', '-t', 'tool/font_loading_probe.dart',
                        '--output', str(probe)], cwd=client, check=True, timeout=300)
    if not (probe / fonts.PRIMARY).is_file() or fonts.digest((probe / fonts.PRIMARY).read_bytes()) != fonts.digest(fonts.SOURCE.read_bytes()):
        raise ValueError('Probe must be freshly built with the full source font for pixel comparison')
    with TTFont(fonts.SOURCE) as source, TTFont(product / json.loads((product / fonts.MANIFEST).read_text())['primaryPath']) as primary:
        missing = sorted(set(source.getBestCmap()) - set(primary.getBestCmap()))
    # Scatter samples across the remaining CJK coverage, including rare names.
    text = 'Pandora ' + ''.join(chr(missing[i]) for i in [0, len(missing)//4, len(missing)//2, -1])
    manifest = fonts.prepare(probe, sdk)
    reference = fonts.ROOT / '.cache/web-font-reference' / (manifest['sourceSha256'] + '.woff2')
    reference.parent.mkdir(parents=True, exist_ok=True)
    if not reference.is_file():
        with TTFont(fonts.SOURCE, recalcTimestamp=False) as font:
            font.flavor = 'woff2'
            font.save(reference)
    with TTFont(reference) as font, TTFont(fonts.SOURCE) as original:
        assert font.getBestCmap() == original.getBestCmap() and fonts.axes(font) == fonts.axes(original)
    ReferenceHandler.reference_font = reference
    server = ThreadingHTTPServer(('127.0.0.1', 0), partial(ReferenceHandler, directory=str(probe)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f'http://127.0.0.1:{server.server_port}/'
    executable = args.chrome
    if executable is None and os.name == 'nt':
        executable = Path('C:/Program Files/Google/Chrome/Application/chrome.exe')
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=str(executable) if executable else None, headless=True)
        bootstrap_path = probe / 'flutter_bootstrap.js'
        optimized_bootstrap = bootstrap_path.read_text(encoding='utf-8')
        bootstrap_path.write_text(optimized_bootstrap.replace(
            f'fontFallbackBaseUrl: "{manifest["fallbackBaseUrl"]}"',
            'fontFallbackBaseUrl: "reference-fonts/"'), encoding='utf-8')
        baseline_context = browser.new_context(viewport={'width': 1100, 'height': 600}, locale='zh-CN', device_scale_factor=1)
        page = baseline_context.new_page()
        reference_external = []
        page.on('request', lambda request: reference_external.append(request.url)
                if not request.url.startswith(url) and not request.url.startswith(('data:', 'blob:')) else None)
        page.goto(url)
        page.wait_for_function('window.fontProbeReady === true')
        before = page.screenshot()
        page.evaluate('(text) => window.setFontProbeText(text)', text)
        page.wait_for_timeout(4000)
        baseline = page.screenshot(path=str(out / 'full-font-baseline.png'))
        assert baseline != before and not reference_external, reference_external
        weight_crops = [page.screenshot(clip={'x': 474, 'y': 100 + index * 72, 'width': 176, 'height': 72})
                        for index in range(4)]
        assert len(set(weight_crops)) == 4, 'Reference dynamic glyphs must distinguish all four weights'
        baseline_context.close()
        bootstrap_path.write_text(optimized_bootstrap, encoding='utf-8')
        results = []
        for locale in ['zh-CN', 'en-US']:
            context = browser.new_context(viewport={'width': 1100, 'height': 600}, locale=locale, device_scale_factor=1)
            page = context.new_page()
            errors, external, requests = [], [], []
            page.on('pageerror', lambda error: errors.append(str(error)))
            page.on('request', lambda request: (requests.append(request.url), external.append(request.url)
                    if not request.url.startswith(url) and not request.url.startswith(('data:', 'blob:')) else None))
            page.goto(url)
            page.wait_for_function('window.fontProbeReady === true')
            page.wait_for_timeout(1000)
            initial = [r for r in requests if r.endswith('.woff2')]
            assert len(initial) == 1 and initial[0].endswith('/' + fonts.PRIMARY_NAME), initial
            page.evaluate('(text) => window.setFontProbeText(text)', text)
            page.wait_for_timeout(4000)
            lazy = [r for r in requests if r.endswith('.woff2') and not r.endswith('/' + fonts.PRIMARY_NAME)]
            assert lazy and len(lazy) < len(manifest['shards']) - 1, lazy
            optimized = page.screenshot(path=str(out / f'lazy-font-{locale}.png'))
            assert not errors and not external, (errors, external)
            assert not any(request.endswith('NotoSansSC-VF.ttf') for request in requests), 'Full source font was requested'
            pixels_match = optimized == baseline
            count = len(requests)
            page.wait_for_timeout(4000)
            assert len(requests) == count, 'Idle page fetched additional resources'
            assert not errors and not external, (errors, external)
            transfer_start = len(Handler.transfers)
            page.reload()
            page.wait_for_function('window.fontProbeReady === true')
            page.evaluate('(text) => window.setFontProbeText(text)', text)
            page.wait_for_timeout(3000)
            repeated = [(path, size) for path, size in Handler.transfers[transfer_start:]
                        if '/fonts/web-' in path and size]
            assert not repeated, f'Warm cache retransmitted font bodies: {repeated}'
            assert not errors and not external, (errors, external)
            results.append({'locale': locale, 'primaryBytes': manifest['primaryBytes'],
                            'lazyRequests': lazy, 'warmFontBodyBytes': 0, 'pixelsMatchFullFont': pixels_match})
            context.close()
        product_server = ThreadingHTTPServer(('127.0.0.1', 0), partial(ProductHandler, directory=str(product)))
        threading.Thread(target=product_server.serve_forever, daemon=True).start()
        context = browser.new_context(viewport={'width': 1440, 'height': 900}, locale='zh-CN')
        page = context.new_page()
        page.goto(f'http://127.0.0.1:{product_server.server_port}/admins/')
        page.wait_for_function('window.__pandoraEntryReady === true')
        page.wait_for_timeout(1000)
        page.screenshot(path=str(out / 'admin-login.png'))
        context.close()
        product_server.shutdown()
        browser.close()
    server.shutdown()
    (out / 'results.json').write_text(json.dumps({'sample': text, 'results': results}, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(results, ensure_ascii=False, indent=2))
    assert all(result['pixelsMatchFullFont'] for result in results), 'Full-font and lazy-font pixels differ; inspect acceptance screenshots'


if __name__ == '__main__':
    main()
