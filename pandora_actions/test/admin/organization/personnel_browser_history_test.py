"""Native browser acceptance for personnel navigation (requires Playwright).

Build personnel_browser_history_app.dart with flutter build web --no-pub
--no-wasm-dry-run --no-web-resources-cdn --no-tree-shake-icons
--output=.dart_tool/personnel-browser-web -t test/admin/organization/personnel_browser_history_app.dart
Then run this file from pandora_actions; production entrypoints never import it.
"""
import argparse
import json
import re
import shutil
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from playwright.sync_api import sync_playwright


def native_history_returns(build_dir: Path, chrome: str | None):
    class Assets(SimpleHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def do_GET(self):
            if self.path == '/flutter_bootstrap.js':
                # Serve raw Flutter output with the existing deferred loader's
                # allowlist; release packaging normally supplies hashed URLs.
                source = (build_dir / 'flutter_bootstrap.js').read_text(encoding='utf8')
                parts = {p.name: p.name for p in build_dir.glob('main.dart.js_*.part.js')}
                source = source.replace('const pandoraDeferredParts = {};',
                                        'const pandoraDeferredParts = ' + json.dumps(parts) + ';')
                source = source.replace('entrypointBaseUrl: "code/"', 'entrypointBaseUrl: "./"')
                data = source.encode('utf8')
                self.send_response(200)
                self.send_header('Content-Type', 'text/javascript')
                self.send_header('Content-Length', str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return
            super().do_GET()

    server = ThreadingHTTPServer(('127.0.0.1', 0), partial(Assets, directory=str(build_dir)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(executable_path=chrome, headless=True)
            try:
                for return_path in ['explicit', 'sidebar', 'history']:
                    page = browser.new_page(viewport={'width': 1600, 'height': 1100})
                    page.set_default_timeout(10000)
                    errors = []
                    page.on('pageerror', lambda error: errors.append(str(error)))
                    page.goto(f'http://127.0.0.1:{server.server_port}/')
                    page.wait_for_function('typeof window.personnelHistorySnapshot === "function"')

                    def wait(condition):
                        page.wait_for_function(
                            '(condition) => { const s = JSON.parse(window.personnelHistorySnapshot()); '
                            'return Function("s", "return " + condition)(s); }', arg=condition)

                    def snapshot():
                        return json.loads(page.evaluate('window.personnelHistorySnapshot()'))

                    wait('s.selected === "u-1" && !s.organization')
                    page.get_by_role('textbox').click()
                    page.keyboard.insert_text('张')
                    page.keyboard.press('Enter')
                    # Activate the Flutter accessibility button; a tooltip can overlap its DOM hit box.
                    page.get_by_role('button', name='姓名 ↕', exact=True).dispatch_event('click')
                    wait('s.ascending && s.keyword === "张"')
                    reads = snapshot()['calls'].count('load(u-1)')
                    page.get_by_role('button', name=re.compile('^维护部门')).click()
                    wait('s.organization && s.selected === null')
                    if return_path == 'explicit':
                        page.get_by_role('button', name=re.compile('^返回人员详情')).click()
                    elif return_path == 'sidebar':
                        page.get_by_role('button', name='人员管理', exact=True).click()
                    else:
                        # Real browser history APIs; no handlePopRoute or fake URL strategy.
                        page.go_back()
                        wait('s.selected === "u-1" && !s.organization')
                        page.go_forward()
                        wait('s.organization && s.selected === null')
                        page.go_back()
                    wait(f's.selected === "u-1" && !s.organization && '
                         f's.calls.filter(c => c === "load(u-1)").length > {reads}')
                    restored = snapshot()
                    assert restored['keyword'] == '张' and restored['ascending'], restored
                    page.get_by_role('button', name=re.compile('张三')).click()
                    wait('s.selected === "u-1"')
                    page.get_by_role('textbox').click()
                    page.keyboard.press('ControlOrMeta+A')
                    page.keyboard.press('Backspace')
                    page.keyboard.press('Enter')
                    page.get_by_role('button', name=re.compile('李四')).click()
                    wait('s.selected === "u-2" && s.calls.includes("load(u-2)")')
                    assert not errors, errors
                    print(f'PASS {return_path}: refreshed, query retained, same/different selection')
                    page.close()
            finally:
                browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--build-dir', type=Path, default=Path('.dart_tool/personnel-browser-web'))
    parser.add_argument('--chrome', default=shutil.which('chromium') or shutil.which('google-chrome') or
                        (r'C:\Program Files\Google\Chrome\Application\chrome.exe'
                         if Path(r'C:\Program Files\Google\Chrome\Application\chrome.exe').exists() else None))
    args = parser.parse_args()
    native_history_returns(args.build_dir.resolve(), args.chrome)
