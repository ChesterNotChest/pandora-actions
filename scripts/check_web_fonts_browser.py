"""Real release/CanvasKit font probes: full preparation, glyphs, first dialog.

The probe entrypoint is generated into ignored `.dart_tool` so no research
script is committed. It uses the product `AdminWebFontRegistry`, loads the
small primary font from FontManifest, then registers every canonical shard
under its distinct family. A same-origin full WOFF2 is used only as a pixel
reference for the probe; the product build never contains it.

Requires playwright and Chrome. Does not claim final-image acceptance.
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
import sys
import threading
import time

from fontTools.ttLib import TTFont
from playwright.sync_api import sync_playwright

import prepare_web_fonts as fonts

OUT = fonts.ROOT / '.cache/web-font-acceptance'
PROBE_DIR = fonts.ROOT / 'pandora_actions/.dart_tool/web_font_probe'
PROBE_MAIN = PROBE_DIR / 'main.dart'
PROBE_BUILD = PROBE_DIR / 'build'
REFERENCE = fonts.ROOT / '.cache/web-font-reference'

PROBE_SOURCE = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';

@JS('window.fontProbeReady')
external set _probeReady(JSBoolean value);
@JS('window.fontPreparationStarted')
external set _preparationStarted(JSBoolean value);
@JS('window.fontPreparationDone')
external set _preparationDone(JSBoolean value);
@JS('window.fontProbeState')
external set _probeState(JSString value);
@JS('window.setFontProbeText')
external set _setProbeText(JSFunction value);
@JS('window.setFontProbeField')
external set _setProbeField(JSFunction value);
@JS('window.startFontPreparation')
external set _startPreparation(JSFunction value);
@JS('window.showFontProbeDialog')
external set _showProbeDialog(JSFunction value);

const fullFamily = 'ProbeFull';

void main() => runApp(const FontProbeApp());

class FontProbeApp extends StatefulWidget {
  const FontProbeApp({super.key});

  @override
  State<FontProbeApp> createState() => _FontProbeAppState();
}

class _FontProbeAppState extends State<FontProbeApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final TextEditingController _field = TextEditingController(text: 'Pandora 登录');
  final FocusNode _fieldFocus = FocusNode();
  final List<String> _fetched = <String>[];
  final List<String> _registered = <String>[];
  AdminWebFontManifest? _manifest;
  AdminWebFontRegistry? _registry;
  bool _referenceLoaded = false;
  bool _preparing = false;
  bool _done = false;
  String _text = 'Pandora 登录';
  String? _error;

  @override
  void initState() {
    super.initState();
    _setProbeText = ((JSString value) {
      setState(() => _text = value.toDart);
      _publish();
    }).toJS;
    _setProbeField = ((JSString value, JSNumber base, JSNumber extent) {
      final selection = TextSelection(
        baseOffset: base.toDartInt,
        extentOffset: extent.toDartInt,
      );
      _fieldFocus.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _field.value = TextEditingValue(
          text: value.toDart,
          selection: selection,
        );
        _publish();
      });
      setState(() {});
      _publish();
    }).toJS;
    _startPreparation = (() {
      _runPreparation();
    }).toJS;
    _showProbeDialog = (() {
      final context = _navigatorKey.currentContext;
      final manifest = _manifest;
      if (context == null || manifest == null) return;
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            _text,
            style: manifest.applyTo(const TextStyle(fontSize: 28)),
          ),
        ),
      );
    }).toJS;
    _bootstrap();
  }

  Future<void> _runPreparation() async {
    final registry = _registry;
    if (registry == null || _preparing || _done) return;
    setState(() => _preparing = true);
    _preparationStarted = true.toJS;
    try {
      await registry.prepare();
      _done = registry.isReady;
    } catch (error) {
      _error = '$error';
    } finally {
      if (mounted) setState(() => _preparing = false);
      _preparationDone = true.toJS;
      _publish();
    }
  }

  Future<void> _bootstrap() async {
    try {
      final reference = await http.get(
        Uri.base.resolve('reference-fonts/full.woff2'),
      );
      if (reference.statusCode != 200) {
        throw StateError('reference font returned ${reference.statusCode}');
      }
      await ui.loadFontFromList(reference.bodyBytes, fontFamily: fullFamily);
      _referenceLoaded = true;
      final manifest = await loadAdminWebFontManifest();
      _manifest = manifest;
      final registry = AdminWebFontRegistry(
        manifest: manifest,
        fetch: _fetchShard,
        register: _registerShard,
        batchSize: 2,
      )..addListener(_publish);
      _registry = registry;
      if (!mounted) return;
      setState(() {});
      _publish();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _probeReady = true.toJS;
      });
    } catch (error, stackTrace) {
      _error = '$error\n$stackTrace';
      _publish();
      _probeReady = true.toJS;
    }
  }

  Future<Uint8List> _fetchShard(Uri uri) async {
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw StateError('${uri.path} returned ${response.statusCode}');
    }
    _fetched.add(uri.path);
    _publish();
    return response.bodyBytes;
  }

  Future<void> _registerShard(Uint8List bytes, String family) async {
    await ui.loadFontFromList(bytes, fontFamily: family);
    _registered.add(family);
    _publish();
  }

  void _publish() {
    final manifest = _manifest;
    _probeState = jsonEncode({
      'ready': manifest != null,
      'referenceLoaded': _referenceLoaded,
      'preparing': _preparing,
      'done': _done,
      'error': _error,
      'text': _text,
      'fieldText': _field.text,
      'selection': [_field.selection.baseOffset, _field.selection.extentOffset],
      'focus': _fieldFocus.hasFocus,
      'primaryFamily': manifest?.primaryFamily,
      'families': manifest?.fallbackFamilies,
      'fetched': _fetched,
      'registered': _registered,
    }).toJS;
  }

  @override
  void dispose() {
    _registry?.removeListener(_publish);
    _field.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final manifest = _manifest;
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: manifest == null
            ? Center(child: Text(_error ?? 'loading'))
            : Stack(
                children: [
                  Positioned(
                    left: 40,
                    top: 20,
                    width: 880,
                    height: 64,
                    child: TextField(
                      controller: _field,
                      focusNode: _fieldFocus,
                      style: manifest.applyTo(const TextStyle(fontSize: 20)),
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                    ),
                  ),
                  for (var index = 0; index < 4; index++) ...[
                    Positioned(
                      left: 40,
                      top: 100 + index * 110,
                      width: 440,
                      height: 100,
                      child: Text(
                        _text,
                        maxLines: 1,
                        style: manifest.applyTo(TextStyle(
                          fontSize: 64,
                          fontWeight: [FontWeight.w100, FontWeight.w400,
                            FontWeight.w700, FontWeight.w900][index],
                        )),
                      ),
                    ),
                    Positioned(
                      left: 520,
                      top: 100 + index * 110,
                      width: 440,
                      height: 100,
                      child: Text(
                        _text,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: fullFamily,
                          fontSize: 64,
                          fontWeight: [FontWeight.w100, FontWeight.w400,
                            FontWeight.w700, FontWeight.w900][index],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
'''


class Handler(SimpleHTTPRequestHandler):
    transfers = []
    reference_font: Path | None = None

    def log_message(self, *_):
        pass

    def translate_path(self, path):
        if path.startswith('/reference-fonts/full.woff2') and self.reference_font:
            return str(self.reference_font)
        return super().translate_path(path)

    def do_GET(self):
        path = Path(self.translate_path(self.path))
        if path.is_file():
            body = path.read_bytes()
            etag = '"' + hashlib.sha256(body).hexdigest() + '"'
            unchanged = self.headers.get('If-None-Match') == etag
            self.send_response(304 if unchanged else 200)
            self.send_header(
                'Cache-Control',
                'public, max-age=31536000, immutable'
                if '/fonts/web-' in self.path or '/reference-fonts/' in self.path
                else 'no-cache')
            self.send_header('ETag', etag)
            self.send_header('Content-Type', self.guess_type(str(path)))
            self.send_header('Content-Length', str(0 if unchanged else len(body)))
            self.end_headers()
            Handler.transfers.append((self.path, 0 if unchanged else len(body)))
            if not unchanged:
                self.wfile.write(body)
        else:
            super().do_GET()


def _write_probe():
    PROBE_DIR.mkdir(parents=True, exist_ok=True)
    PROBE_MAIN.write_text(PROBE_SOURCE.strip() + '\n', encoding='utf-8')


def _reference_font(source: Path) -> Path:
    REFERENCE.mkdir(parents=True, exist_ok=True)
    target = REFERENCE / (fonts.digest(source.read_bytes()) + '.woff2')
    if not target.is_file():
        with TTFont(source, recalcTimestamp=False) as font:
            font.flavor = 'woff2'
            font.save(target)
    with TTFont(target) as reference, TTFont(source) as original:
        if reference.getBestCmap() != original.getBestCmap():
            raise ValueError('Reference font cmap differs')
        if fonts.axes(reference) != fonts.axes(original):
            raise ValueError('Reference font axes differ')
    return target


def _sample_text(manifest, source):
    with TTFont(source) as font:
        cmap = set(font.getBestCmap())
    names = [name for name in manifest['shards'] if name != fonts.PRIMARY_NAME]
    picks = []

    def visible(cp):
        return (cp in cmap and cp not in fonts.HINTING_REFERENCES
                and not chr(cp).isspace() and chr(cp).isprintable()
                and (0x3400 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF
                     or 0x20000 <= cp <= 0x2FA1F or 0x4E00 <= cp <= 0x9FFF))

    for name in names:
        chosen = None
        for start, end in manifest['shardRanges'][name]:
            for cp in range(start, end + 1):
                if visible(cp):
                    chosen = cp
                    break
            if chosen is not None:
                break
        if chosen is not None and chosen not in picks:
            picks.append(chosen)
        if len(picks) == 3:
            break
    if len(picks) < 3:
        # Some shards may be Latin-only; accept any visible non-space glyph.
        for name in names:
            for start, end in manifest['shardRanges'][name]:
                for cp in range(start, end + 1):
                    if cp in cmap and not chr(cp).isspace() and chr(cp).isprintable() \
                            and cp not in fonts.HINTING_REFERENCES and cp not in picks:
                        picks.append(cp)
                        break
                if len(picks) == 3:
                    break
            if len(picks) == 3:
                break
    if len(picks) < 3:
        raise ValueError('Could not select glyphs from three distinct shards')
    if 0x3400 in cmap and 0x3400 not in picks:
        picks[-1] = 0x3400
    prefix = '中' if 0x4E2D in cmap and 0x4E2D not in picks else ''
    return prefix + ''.join(chr(cp) for cp in picks)


def _state(page):
    return json.loads(page.evaluate('window.fontProbeState'))


def _wait_ready(page):
    page.wait_for_function('window.fontProbeReady === true', timeout=90000)


def _prepare(page):
    page.evaluate('window.startFontPreparation()')
    page.wait_for_function('window.fontPreparationDone === true', timeout=120000)
    page.wait_for_timeout(500)


def _font_requests(requests):
    return [url for url in requests if url.endswith('.woff2')]


def font_full_preparation(page, manifest, sample):
    requests, errors, bad = [], [], []
    page.on('request', lambda request: requests.append(request.url)
            if request.url.endswith('.woff2') else None)
    page.on('pageerror', lambda error: errors.append(str(error)))
    page.on('response', lambda response: bad.append((response.status, response.url))
            if response.status >= 400 else None)
    page.goto(_URL[0])
    _wait_ready(page)
    initial = [url for url in _font_requests(requests)
               if '/fonts/web-' in url and '/reference-fonts/' not in url]
    primary = manifest['primaryPath'].removeprefix('assets/')
    if len(initial) != 1 or not initial[0].endswith('/' + primary):
        raise AssertionError(f'initial font requests: {initial}')
    if any('/shards/' in url for url in initial):
        raise AssertionError('full shards loaded before login preparation')
    before = _state(page)
    if before['done'] or before['registered']:
        raise AssertionError('font preparation started before request')
    _prepare(page)
    after = _state(page)
    if not after['done'] or after['preparing']:
        raise AssertionError(f'preparation did not finish: {after}')
    expected_families = list(manifest['shardFamilies'].values())
    if after['registered'] != expected_families:
        raise AssertionError(f'registered families: {after["registered"]}')
    shard_urls = [url for url in _font_requests(requests) if '/shards/' in url]
    expected_shards = {name for name in manifest['shards'] if name != fonts.PRIMARY_NAME}
    actual_shards = {url.split('/shards/')[-1] for url in shard_urls}
    if actual_shards != {name.removeprefix('shards/') for name in expected_shards}:
        raise AssertionError(f'shard requests: {sorted(actual_shards)}')
    if len(shard_urls) != len(expected_shards):
        raise AssertionError(f'duplicate shard requests: {shard_urls}')
    if any('/assets/fonts/notosans' in url for url in _font_requests(requests)):
        raise AssertionError('SDK candidate URL was downloaded instead of canonical shards')
    if any('NotoSansSC-VF.ttf' in url for url in requests):
        raise AssertionError('full source TTF was requested')
    if errors or bad:
        raise AssertionError(f'page errors: {errors}; HTTP failures: {bad}')
    page.evaluate('(text) => window.setFontProbeText(text)', sample)
    page.wait_for_timeout(500)
    return {'initial': initial, 'shards': len(shard_urls), 'registered': after['registered']}


def font_glyph_coverage_and_weights(page, manifest, sample):
    page.goto(_URL[0])
    _wait_ready(page)
    _prepare(page)
    page.evaluate('(text) => window.setFontProbeText(text)', sample)
    page.wait_for_timeout(500)
    rows = []
    for index in range(4):
        y = 100 + index * 110
        left = page.screenshot(clip={'x': 40, 'y': y, 'width': 440, 'height': 100})
        right = page.screenshot(clip={'x': 520, 'y': y, 'width': 440, 'height': 100})
        rows.append({
            'weight': [100, 400, 700, 900][index],
            'pixelsMatchFull': left == right,
            'leftBytes': len(left),
            'rightBytes': len(right),
        })
    if not all(row['pixelsMatchFull'] for row in rows):
        raise AssertionError(f'glyph/weight pixels differ: {rows}')
    for index in range(4):
        page.screenshot(path=str(OUT / f'font-{index}.png'),
                        clip={'x': 40, 'y': 100 + index * 110, 'width': 440, 'height': 100})
    if len({(OUT / f'font-{index}.png').read_bytes() for index in range(4)}) != 4:
        raise AssertionError('four weights must rasterize differently')
    return {'sample': sample, 'rows': rows}


def font_first_dialog_and_repaint(page, manifest, sample):
    requests = []
    page.on('request', lambda request: requests.append(request.url)
            if request.url.endswith('.woff2') else None)
    page.goto(_URL[0])
    _wait_ready(page)
    page.evaluate('([text, base, extent]) => window.setFontProbeField(text, base, extent)',
                  [sample, 1, 3])
    page.wait_for_timeout(300)
    before = _state(page)
    before_pixels = page.screenshot()
    _prepare(page)
    after = _state(page)
    after_pixels = page.screenshot()
    if after['fieldText'] != sample:
        raise AssertionError('open field text changed during font registration')
    if after['selection'] != [1, 3] or not after['focus']:
        raise AssertionError(f'selection/focus changed: {after}')
    if before_pixels == after_pixels:
        raise AssertionError('font registration did not repaint open text')
    if not after['done']:
        raise AssertionError('font preparation is not ready')
    page.evaluate('(text) => window.setFontProbeText(text)', sample)
    page.evaluate('(text) => window.setFontProbeField(text, 1, 3)', sample)
    page.wait_for_timeout(200)
    registered_before = len(after['registered'])
    fetched_before = len(after['fetched'])
    request_count_before_dialog = len(requests)
    page.evaluate('window.showFontProbeDialog()')
    page.wait_for_timeout(800)
    page.screenshot(path=str(OUT / 'first-dialog.png'))
    dialog = _state(page)
    if len(dialog['registered']) != registered_before or len(dialog['fetched']) != fetched_before:
        raise AssertionError('first dialog triggered another font fetch/register')
    if dialog['fieldText'] != sample or dialog['selection'] != [1, 3]:
        raise AssertionError('dialog changed the open field')
    if any('notosans' in url for url in requests[request_count_before_dialog:]):
        raise AssertionError('first dialog requested an SDK candidate')
    return {'fieldText': dialog['fieldText'], 'selection': dialog['selection'],
            'focus': dialog['focus'], 'registered': registered_before}


_URL = ['']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--web-dir', type=Path, required=True)
    parser.add_argument('--chrome', type=Path)
    parser.add_argument('--skip-build', action='store_true')
    parser.add_argument('--case', choices=['all', 'font_full_preparation',
                                           'fontGlyphCoverageAndWeights',
                                           'font_first_dialog_and_repaint'],
                        default='all')
    args = parser.parse_args()
    flutter = Path(shutil.which('flutter')).resolve()
    sdk = flutter.parent.parent
    product = args.web_dir.resolve()
    fonts.verify(product, sdk)
    client = fonts.ROOT / 'pandora_actions'
    OUT.mkdir(parents=True, exist_ok=True)
    _write_probe()
    if not args.skip_build:
        subprocess.run(
            [str(flutter), 'build', 'web', '--release', '--no-pub',
             '--no-wasm-dry-run', '--no-web-resources-cdn', '--base-href=/',
             '-t', '.dart_tool/web_font_probe/main.dart',
             '--output', '.dart_tool/web_font_probe/build'],
            cwd=client, check=True, timeout=900)
    manifest = fonts.prepare(PROBE_BUILD, sdk)
    reference = _reference_font(fonts.SOURCE)
    sample = _sample_text(manifest, fonts.SOURCE)
    Handler.reference_font = reference
    server = ThreadingHTTPServer(('127.0.0.1', 0), partial(Handler, directory=str(PROBE_BUILD)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    _URL[0] = f'http://127.0.0.1:{server.server_port}/'
    executable = args.chrome
    if executable is None and os.name == 'nt':
        executable = Path('C:/Program Files/Google/Chrome/Application/chrome.exe')
    results = {}
    started = time.time()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                executable_path=str(executable) if executable else None,
                headless=True)
            try:
                selected = args.case
                contexts = []
                if selected in ('all', 'font_full_preparation'):
                    context = browser.new_context(viewport={'width': 1000, 'height': 600},
                                                  locale='zh-CN', device_scale_factor=1)
                    page = context.new_page()
                    results['font_full_preparation'] = font_full_preparation(
                        page, manifest, sample)
                    context.close()
                if selected in ('all', 'fontGlyphCoverageAndWeights'):
                    for locale in ('zh-CN', 'en-US'):
                        context = browser.new_context(viewport={'width': 1000, 'height': 600},
                                                      locale=locale, device_scale_factor=1)
                        page = context.new_page()
                        results[f'fontGlyphCoverageAndWeights-{locale}'] = (
                            font_glyph_coverage_and_weights(page, manifest, sample))
                        page.screenshot(path=str(OUT / f'font-glyphs-{locale}.png'))
                        context.close()
                if selected in ('all', 'font_first_dialog_and_repaint'):
                    context = browser.new_context(viewport={'width': 1000, 'height': 600},
                                                  locale='zh-CN', device_scale_factor=1)
                    page = context.new_page()
                    results['font_first_dialog_and_repaint'] = font_first_dialog_and_repaint(
                        page, manifest, sample)
                    context.close()
            finally:
                browser.close()
    finally:
        server.shutdown()
    payload = {'elapsedSeconds': round(time.time() - started, 2),
               'sample': sample, 'results': results,
               'transfers': Handler.transfers}
    (OUT / 'results.json').write_text(
        json.dumps(payload, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(payload, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
